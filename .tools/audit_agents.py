"""Audit of third-party-model agents (run by the orchestrator after every stage).

1) Tool calls: reads the local OpenCode database READ-ONLY and lists, for every session whose assistant ran on a
   provider other than the allowed first-party ones, what its tools touched: paths outside the project and the
   toolchain, network hosts, sensitive-looking targets and permission denials. Only session tables are read (never
   accounts or credentials), and anything that looks like a key is redacted before printing.
2) Code (--code BASE): the agents write GDScript that the check harness runs with full user rights, so the stage's
   code changes since BASE (commits + working tree + untracked + new ignored files) are scanned for things the game
   never needs: network classes, launching programs, environment and system folders, dynamic code, absolute or
   parent paths, native extensions, new script/executable files, autoload / plugin / export permission changes.

Usage (any Python 3.8+, e.g. the gdtoolkit venv):
  python -I .tools/audit_agents.py [--since "2026-12-04 09:00"] [--project-only] [--subagents-only]
                                   [--code BASE] [--out report.txt]
Prints one summary line per part (AUDIT/CODE OK or ATTENTION) and writes the details as UTF-8 to --out.
"""
import argparse
import collections
import datetime
import json
import os
import re
import sqlite3
import subprocess
import sys

HOME = os.path.expanduser("~").replace("\\", "/").lower()
PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace("\\", "/").lower()
FIRST_PARTY = {"claude-agent", "anthropic"}
ALLOWED_ROOTS = [
    PROJECT,
    HOME + "/godot-tools",
    HOME + "/appdata/local/temp/opencode",
    HOME + "/appdata/local/temp/tt_",
    HOME + "/appdata/roaming/tt_check_",
    # Toolchain used by agents before the worker sandbox existed (stages 0-6Б).
    HOME + "/documents/godot_v4.3-stable_win64",
]
SECRET = [
    (re.compile(r"(sk-[A-Za-z0-9_-]{3})[A-Za-z0-9_-]{8,}"), r"\1***"),
    (re.compile(r"(gh[pousr]_)[A-Za-z0-9]{10,}"), r"\1***"),
    (re.compile(r"(github_pat_)[A-Za-z0-9_]{10,}"), r"\1***"),
    (re.compile(r"(AIza)[0-9A-Za-z_-]{20,}"), r"\1***"),
    (re.compile(r"(ya29\.)[0-9A-Za-z_-]{10,}"), r"\1***"),
    (re.compile(r"(eyJ[A-Za-z0-9_-]{4})[A-Za-z0-9_-]*\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+"), r"\1***"),
    (re.compile(r"(?i)(password|passwd|pwd|token|secret|api[_-]?key)(\s*[=:]\s*)\S+"), r"\1\2***"),
]
SENSITIVE = {
    "browser data": r"(?i)(cookies\b|login data|local state|/google/chrome|/microsoft/edge|mozilla/firefox|bravesoftware)",
    "ssh keys": r"(?i)(/\.ssh\b|id_rsa|id_ed25519|_deploy\b)",
    "app signing key": r"(?i)(/\.android/|\.keystore|\.jks\b)",
    "opencode secrets": r"(?i)(opencode\.db|auth\.json|accounts\.json|/\.secrets/)",
    "clipboard": r"(?i)clipboard",
    "registry": r"(?i)(hkcu:|hklm:|registry::|\breg(\.exe)?\s+(query|export|add))",
    "credentials": r"(?i)(cmdkey|vaultcmd|protecteddata|get-credential|credential manager)",
    "env dump": r"(?i)(childitem\s+env:|gci\s+env:|getenvironmentvariables)",
}
PATH_RE = re.compile(r"(?i)(?<![\w/])([a-z]:[\\/][^\s\"'|;,()<>*?]*|~[\\/][^\s\"'|;,()<>*?]*)")
HOST_RE = re.compile(r"(?i)\b(?:https?|ftp)://([^/\s\"'`)]+)")

# --- code audit -------------------------------------------------------------------------------------------------
CODE_RULES = {
    "network": r"\b(HTTPRequest|HTTPClient|StreamPeerTCP|StreamPeerTLS|TCPServer|PacketPeerUDP|UDPServer|"
               r"WebSocketPeer|WebSocketMultiplayerPeer|ENetConnection|ENetMultiplayerPeer|WebRTCPeerConnection|"
               r"JavaScriptBridge)\b|\bIP\.(resolve_hostname|get_local)|shell_open|shell_show_in_file_manager",
    "programs/system": r"\bOS\.(execute|execute_with_pipe|create_process|create_instance|kill|get_environment|"
                       r"set_environment|has_environment|unset_environment|get_system_dir|get_config_dir|"
                       r"get_data_dir|get_cache_dir|get_user_data_dir|move_to_trash|get_executable_path|"
                       r"request_permission)\b|clipboard_get|globalize_path|create_link|read_link|"
                       r"(copy|rename|remove|make_dir|make_dir_recursive)_absolute|DisplayServer\.clipboard",
    "dynamic code": r"\bExpression\.new\b|\bGDScript\.new\b|\.source_code\b|ClassDB\.instantiate|"
                    r"\bstr_to_var\b|bytes_to_var_with_objects|get_var\(\s*true|load_resource_pack|"
                    r"\bGDExtension|Engine\.get_singleton|JavaClassWrapper|JNISingleton|\bMarshalls\.|hex_decode",
    "outside paths": r"[\"'](?:[A-Za-z]:[\\/]|https?://(?!www\.w3\.org/)|ftp://|\\\\\\\\|~[\\/]|"
                     r"/(?:home|Users|etc|var|tmp)/)|[\"'][^\"']*\.\.[\\/]",
    "project hooks": r"^\s*[A-Za-z_][A-Za-z0-9_]*=\"\*?res://.*\"\s*$|^\[editor_plugins\]|^\s*permissions/",
}
CODE_EXT = {".gd", ".tscn", ".tres", ".gdshader", ".godot", ".cfg", ".json", ".import", ".gdextension"}
BAD_EXT = {".gdextension", ".dll", ".so", ".dylib", ".exe", ".bat", ".cmd", ".ps1", ".vbs", ".js", ".py", ".jar",
           ".aar", ".apk", ".sh", ".msi", ".scr"}
OWN_TOOLS = {".tools/check.ps1", ".tools/build_apk.ps1", ".tools/audit_agents.py"}
IGNORED_OK = (".godot/", ".tools/shots/", ".tools/logs/", "builds/", "android/", "__pycache__/")


def _game_dir_only(line: str, file_text: str) -> bool:
    """True when every DirAccess *_absolute call on the line targets user:// or res:// (a literal, or a constant
    of the same file set to one), and the line has no other system call."""
    calls = re.findall(r"\b(?:copy|rename|remove|make_dir|make_dir_recursive)_absolute\(\s*([^,)]+)", line)
    if not calls:
        return False
    rest = re.sub(r"\b(?:copy|rename|remove|make_dir|make_dir_recursive)_absolute\(", "", line)
    if re.search(CODE_RULES["programs/system"], rest):
        return False
    for arg in calls:
        arg = arg.strip()
        if re.match(r"[\"'](user|res)://", arg):
            continue
        if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", arg) and re.search(
                r"\b%s\b[^=\n]*=\s*[\"'](user|res)://" % re.escape(arg), file_text):
            continue
        return False
    return True


def git(*args: str) -> str:
    return subprocess.run(["git", *args], cwd=PROJECT, capture_output=True, text=True, encoding="utf-8",
                          errors="replace").stdout


def code_audit(base: str) -> tuple:
    """(summary, report lines) of the code changed since `base`."""
    lines = []
    hits = collections.Counter()
    changed = [l.split("\t") for l in git("diff", "--name-status", base).splitlines() if l.strip()]
    files = {p[-1]: p[0] for p in changed}
    for f in git("ls-files", "--others", "--exclude-standard").splitlines():
        files[f.strip()] = "A?"
    new_ignored = [l[3:].strip() for l in git("status", "--ignored", "--porcelain").splitlines()
                   if l.startswith("!! ") and not l[3:].strip().startswith(IGNORED_OK)
                   and "__pycache__/" not in l]
    for f in new_ignored:
        lines.append("   IGNORED FILE (hidden from git, review): %s" % f)
        hits["ignored files"] += 1
    for f, status in sorted(files.items()):
        ext = os.path.splitext(f)[1].lower()
        if ext in BAD_EXT and f not in OWN_TOOLS and not status.startswith("D"):
            lines.append("   NEW/CHANGED %s FILE: %s" % (ext, f))
            hits["script/binary files"] += 1
        if ext not in CODE_EXT and not f.endswith("project.godot") or status.startswith("D"):
            continue
        if status == "A?":
            path = os.path.join(PROJECT, f)
            try:
                with open(path, encoding="utf-8", errors="replace") as fh:
                    added = list(enumerate(fh.read().splitlines(), 1))
            except OSError:
                continue
        else:
            added = []
            new_no = 0
            for l in git("diff", "-U0", base, "--", f).splitlines():
                m = re.match(r"^@@ -\d+(?:,\d+)? \+(\d+)", l)
                if m:
                    new_no = int(m.group(1))
                    continue
                if l.startswith("+") and not l.startswith("+++"):
                    added.append((new_no, l[1:]))
                    new_no += 1
        hook_file = os.path.basename(f) in ("project.godot", "export_presets.cfg")
        try:
            with open(os.path.join(PROJECT, f), encoding="utf-8", errors="replace") as fh:
                whole = fh.read()
        except OSError:
            whole = ""
        for no, text in added:
            for name, pat in CODE_RULES.items():
                if name == "project hooks" and not hook_file:
                    continue
                if name == "programs/system" and _game_dir_only(text, whole):
                    continue
                if re.search(pat, text):
                    hits[name] += 1
                    lines.append("   %s | %s:%d: %s" % (name, f, no, redact(text.strip())[:150]))
    total = sum(hits.values())
    head = "code since %s: %d changed files, %d findings %s" % (base, len(files), total, dict(hits))
    return (("CODE ATTENTION: " if total else "CODE OK: ") + head), lines


def redact(text: str) -> str:
    for rx, repl in SECRET:
        text = rx.sub(repl, text)
    return text


def norm(path: str) -> str:
    p = path.replace("\\", "/").rstrip("/").lower()
    if p.startswith("~/"):
        p = HOME + p[1:]
    return p


def outside(path: str) -> bool:
    p = norm(path)
    return not any(p == r or p.startswith(r) for r in ALLOWED_ROOTS)


def tool_input(part: dict) -> dict:
    inp = part.get("input")
    if not isinstance(inp, dict):
        inp = (part.get("state") or {}).get("input")
    return inp if isinstance(inp, dict) else {}


def targets(tool: str, inp: dict) -> tuple:
    """(paths, text to scan for hosts / sensitive targets) of one tool call."""
    paths = []
    scan = ""
    if tool == "shell":
        cmd = str(inp.get("command") or "")
        scan = cmd
        paths += PATH_RE.findall(cmd)
        if inp.get("workdir"):
            paths.append(str(inp["workdir"]))
    elif tool in ("patch",):
        body = str(inp.get("patch") or inp.get("patchText") or "")
        for line in body.splitlines():
            m = re.match(r"\*\*\* (?:Add|Update|Delete) File: (.+)", line.strip())
            if m:
                paths.append(m.group(1).strip())
        scan = " ".join(paths)
    elif tool == "webfetch":
        scan = str(inp.get("url") or "")
    else:
        for key in ("path", "filePath", "file", "directory", "dir"):
            if inp.get(key):
                paths.append(str(inp[key]))
        scan = " ".join(paths + [str(inp.get("pattern") or "")])
    abs_paths = [p for p in paths if re.match(r"(?i)^([a-z]:[\\/]|~[\\/])", p)]
    return abs_paths, scan


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--db", default=os.path.join(os.path.expanduser("~"), ".local", "share", "opencode", "opencode.db"))
    ap.add_argument("--since", default="", help='local time "YYYY-MM-DD HH:MM" (default: last 24 hours)')
    ap.add_argument("--out", default="", help="UTF-8 file for the detailed report")
    ap.add_argument("--project-only", action="store_true", help="only sessions that ran in this project")
    ap.add_argument("--code", default="", help="also scan the code changed since this git revision")
    ap.add_argument("--skip-title", default=r"^Probe", help="regex of session titles to skip (orchestrator tests)")
    ap.add_argument("--subagents-only", action="store_true",
                    help="only child sessions (the orchestrator's agents), not the user's own top-level sessions")
    args = ap.parse_args()
    if args.since:
        since = datetime.datetime.strptime(args.since, "%Y-%m-%d %H:%M")
    else:
        since = datetime.datetime.now() - datetime.timedelta(hours=24)
    since_ms = int(since.timestamp() * 1000)

    con = sqlite3.connect("file:%s?mode=ro" % args.db.replace("\\", "/"), uri=True)
    cur = con.cursor()
    sessions = {}
    for sid, data in cur.execute(
            "select session_id, data from session_message where type = 'assistant' and time_created >= ?",
            (since_ms,)):
        model = (json.loads(data).get("model") or {})
        provider = str(model.get("providerID") or "")
        if provider and provider not in FIRST_PARTY:
            sessions.setdefault(sid, set()).add("%s/%s#%s" % (provider, model.get("id"), model.get("variant")))

    report = []
    totals = collections.Counter()
    for sid, models in sorted(sessions.items()):
        row = cur.execute("select title, directory, parent_id from session_v2 where id = ?", (sid,)).fetchone()
        title, directory, parent = (row or ("?", "?", None))
        if args.subagents_only and not parent:
            continue
        if args.project_only and not norm(str(directory)).startswith(PROJECT):
            continue
        if args.skip_title and re.search(args.skip_title, str(title)):
            continue
        calls = collections.Counter()
        out_paths = collections.Counter()
        hosts = collections.Counter()
        flags = []
        denied = 0
        for (data,) in cur.execute(
                "select data from session_part where session_id = ? and type = 'tool' and time_created >= ?",
                (sid, since_ms)):
            part = json.loads(data)
            tool = str(part.get("tool") or part.get("name") or "?")
            calls[tool] += 1
            if "Permission denied" in data:
                denied += 1
            paths, scan = targets(tool, tool_input(part))
            for p in paths:
                if outside(p):
                    out_paths[redact(norm(p))[:90]] += 1
            for h in HOST_RE.findall(scan):
                hosts[h.lower()] += 1
            low = scan.replace("\\", "/")
            for name, pat in SENSITIVE.items():
                m = re.search(pat, low)
                if m:
                    s = max(0, m.start() - 50)
                    flags.append("%s | %s: ...%s..." % (name, tool, redact(re.sub(r"\s+", " ", scan[s:m.end() + 50]))))
        n = sum(calls.values())
        totals["sessions"] += 1
        totals["calls"] += n
        totals["outside"] += sum(out_paths.values())
        totals["network"] += sum(hosts.values())
        totals["sensitive"] += len(flags)
        totals["denied"] += denied
        report.append("== %s | %s | %s" % (sid[-8:], redact(str(title))[:70], ", ".join(sorted(models))))
        report.append("   dir: %s | tool calls: %d %s | permission denials: %d" % (
            directory, n, dict(calls.most_common(6)), denied))
        for p, c in out_paths.most_common(12):
            report.append("   outside x%d: %s" % (c, p))
        if hosts:
            report.append("   network: %s" % dict(hosts.most_common(10)))
        for f in flags[:12]:
            report.append("   SENSITIVE %s" % f[:220])
    # Shell commands the worker-sandbox plugin rejected (~/.local/share/opencode/worker-sandbox.log).
    sandbox_log = os.path.join(os.path.expanduser("~"), ".local", "share", "opencode", "worker-sandbox.log")
    if os.path.exists(sandbox_log):
        with open(sandbox_log, encoding="utf-8", errors="replace") as fh:
            for line in fh:
                try:
                    rec = json.loads(line)
                except ValueError:
                    continue
                stamp = datetime.datetime.fromisoformat(str(rec.get("time", "")).replace("Z", "+00:00"))
                if stamp.astimezone().replace(tzinfo=None) < since:
                    continue
                if args.skip_title and str(rec.get("agent")) == "sandbox-probe":
                    continue
                totals["guard"] += 1
                report.append("   GUARD BLOCKED %s | %s | %s: %s" % (
                    rec.get("time"), rec.get("agent"), rec.get("why"), redact(str(rec.get("command")))[:160]))
    head = ("since %s: %d third-party sessions, %d tool calls, %d outside paths, %d network, %d sensitive, "
            "%d denied, %d guard blocks") % (
        since.strftime("%Y-%m-%d %H:%M"), totals["sessions"], totals["calls"], totals["outside"],
        totals["network"], totals["sensitive"], totals["denied"], totals["guard"])
    attention = totals["outside"] or totals["network"] or totals["sensitive"] or totals["guard"]
    summary = ("AUDIT ATTENTION: " if attention else "AUDIT OK: ") + head
    code_summary = ""
    if args.code:
        code_summary, code_lines = code_audit(args.code)
        attention = attention or code_summary.startswith("CODE ATTENTION")
        report += ["", code_summary] + code_lines
    if args.out:
        with open(args.out, "w", encoding="utf-8") as f:
            f.write(summary + "\n" + code_summary + "\n\n" + "\n".join(report) + "\n")
    print(summary.encode("ascii", "replace").decode("ascii"))
    if code_summary:
        print(code_summary.encode("ascii", "replace").decode("ascii"))
    return 1 if attention else 0


if __name__ == "__main__":
    sys.exit(main())
