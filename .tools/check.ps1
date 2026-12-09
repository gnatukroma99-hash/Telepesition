# Isolated Godot check for the project.
# Copies the project to a temp dir (parallel runs never share a .godot cache), then runs:
#   1) headless --import (parse errors), 2) optional headless run for N frames,
#   3) optional smoke scenes from .tools/smoke (copied to res://__smoke/), 4) optional gdlint.
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File .tools\check.ps1 [-Frames 600] [-Smoke] [-Lint]
# Lint only (-Lint with nothing else) skips the copy and the import; -LintPaths lints just the given
# project-relative files or folders (comma list), e.g. -Lint -LintPaths scripts/home_life.gd,ui/home
param(
    [string]$Project = (Split-Path -Parent $PSScriptRoot),
    [int]$Frames = 0,
    [int]$WinFrames = 0,
    [switch]$Smoke,
    [string[]]$Scenes = @(),
    [switch]$Lint,
    [string[]]$LintPaths = @(),
    [switch]$Shots,
    [string]$ShotFilter = 'shot_*',
    [switch]$Tests,
    [int]$TimeoutSec = 600,
    [string]$Godot = 'C:\Users\HomePC\Documents\Godot_v4.3-stable_win64_console.exe',
    [string]$Gdlint = 'C:\Users\HomePC\godot-tools\gdtoolkit-venv\Scripts\gdlint.exe',
    [switch]$Keep
)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$ErrorActionPreference = 'Stop'
$onlyLint = $Lint -and -not ($Frames -gt 0 -or $WinFrames -gt 0 -or $Smoke -or $Tests -or $Shots)
$tmp = ''
$userDir = ''
if (-not $onlyLint) {
    $runId = 'tt_check_' + [guid]::NewGuid().ToString('N').Substring(0, 8)
    $tmp = Join-Path $env:TEMP $runId
    robocopy $Project $tmp /E /XD .git .godot .tools /NFL /NDL /NJH /NJS /NP | Out-Null
    $smokeDir = Join-Path $PSScriptRoot 'smoke'
    if (Test-Path $smokeDir) { Copy-Item $smokeDir (Join-Path $tmp '__smoke') -Recurse }
    # Own user:// per check run (shared by all steps of this run) so the real save is never touched.
    $userDir = Join-Path $env:APPDATA $runId
    $pg = Join-Path $tmp 'project.godot'
    $pgText = [IO.File]::ReadAllText($pg) -replace '(?m)^\[application\]\s*$', "[application]`n`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name=""$runId"""
    [IO.File]::WriteAllText($pg, $pgText, [Text.UTF8Encoding]::new($false))
    # Windowed runs (winrun, shots) start as a 1x1 no-focus window that Godot clamps into the bottom-right
    # corner; their first autoload (__smoke/offscreen_window.gd) gives it the project size and parks it
    # off-screen, so shots never cover the desktop, take the user's focus or catch the cursor.
    $pgWin = $pgText -replace '(?m)^\[autoload\]\s*$', "[autoload]`n`nOffscreenWindow=""*res://__smoke/offscreen_window.gd"""
    $pgWin = $pgWin -replace '(?m)^\[display\]\s*$', "[display]`n`nwindow/size/no_focus=true`nwindow/size/initial_position_type=0`nwindow/size/initial_position=Vector2i(100000, 100000)"
}
function Set-ProjectText([string]$text) { [IO.File]::WriteAllText($pg, $text, [Text.UTF8Encoding]::new($false)) }
$bad = 'SCRIPT ERROR|SHADER ERROR|Parse Error|TEST FAIL|TESTS FAILED|USER ERROR|^ERROR:|\bERROR:|TIMEOUT|SMOKE FAIL|Failed to load|Invalid call|Invalid get|Invalid set|Invalid access|Cannot call|Nonexistent function|null instance'
$warn = 'WARNING:|USER WARNING'
$script:failed = $false

function Invoke-Godot([string]$name, [string[]]$godotArgs) {
    $log = Join-Path $tmp "_$name.out.log"
    $err = Join-Path $tmp "_$name.err.log"
    $p = Start-Process -FilePath $Godot -ArgumentList $godotArgs -PassThru -NoNewWindow `
        -RedirectStandardOutput $log -RedirectStandardError $err
    $null = $p.Handle
    $timedOut = -not $p.WaitForExit($TimeoutSec * 1000)
    if ($timedOut) { try { $p.Kill() } catch {} }
    $lines = @()
    foreach ($f in @($log, $err)) { if (Test-Path $f) { $lines += Get-Content $f -Encoding UTF8 } }
    if ($timedOut) { $lines += 'TIMEOUT' }
    # Exit-time leak reports are warnings (orphan nodes), not failures.
    $benign = 'leaked at exit|still in use at exit|were leaked'
    $lines = @($lines | ForEach-Object { if ($_ -match $benign) { "WARNING(leak): $_" } else { $_ } })
    $errs = $lines | Where-Object { $_ -match $bad -and $_ -notmatch '^WARNING\(leak\)' } | Select-Object -Unique
    $warns = $lines | Where-Object { $_ -match $warn -or $_ -match '^WARNING\(leak\)' } | Select-Object -Unique
    $smokeLines = $lines | Where-Object { $_ -match '^SMOKE|^TEST (FAIL|info)|^TESTS' }
    $script:lastExit = $p.ExitCode
    "=== $name (exit=$($p.ExitCode)) errors=$(@($errs).Count) warnings=$(@($warns).Count)"
    # Print each error with the line after it (Godot puts "at: file:line" on the next line).
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match $bad -and $lines[$i] -notmatch '^WARNING\(leak\)') {
            '  ' + $lines[$i]
            if ($i + 1 -lt $lines.Count -and $lines[$i + 1] -match '^\s+at:') { '  ' + $lines[$i + 1] }
        }
    }
    $warns | Select-Object -First 40 | ForEach-Object { '  ' + $_ }
    $smokeLines | ForEach-Object { '  ' + $_ }
    if (@($errs).Count -gt 0) { $script:failed = $true }
    if ($name -like 'smoke*' -and -not ($smokeLines -match '^SMOKE OK')) {
        '  (no SMOKE OK line)'; $script:failed = $true
    }
    if ($name -eq 'tests' -and -not ($smokeLines -match '^TESTS OK')) {
        '  (no TESTS OK line)'; $script:failed = $true
    }
}

if (-not $onlyLint) {
    Invoke-Godot 'import' @('--headless', '--path', $tmp, '--import')
    if ($script:lastExit -ne 0) {
        # Godot 4.3 --import can crash silently (0xC0000005) under parallel load and leave .godot/imported
        # half-written; later scenes then spam "Unable to open file ...ctex". Retry once, fail if it crashes again.
        "  import exited with $($script:lastExit), retrying once"
        Invoke-Godot 'import_retry' @('--headless', '--path', $tmp, '--import')
        if ($script:lastExit -ne 0) { $script:failed = $true }
    }
}
if ($Frames -gt 0) { Invoke-Godot 'run' @('--headless', '--path', $tmp, '--quit-after', "$Frames") }
# Windowed run with the real GL Compatibility renderer: the only way to see SHADER ERROR lines.
if ($WinFrames -gt 0) {
    Set-ProjectText $pgWin
    Invoke-Godot 'winrun' @('--path', $tmp, '--windowed', '--resolution', '1x1', '--quit-after', "$WinFrames")
    Set-ProjectText $pgText
}
if ($Smoke) {
    # Via -File a list arrives as one string "a.tscn,b.tscn": split it; ".tscn" is optional.
    $Scenes = @($Scenes | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ } |
        ForEach-Object { if ($_ -like '*.tscn') { $_ } else { "$_.tscn" } })
    if ($Scenes.Count -eq 0) {
        # Numeric order (smoke_2_restart checks the save smoke_1_main left; smoke_10+ must run after smoke_9).
        $Scenes = Get-ChildItem (Join-Path $tmp '__smoke') -Filter 'smoke_*.tscn' |
            Sort-Object { [int]([regex]::Match($_.Name, '^smoke_(\d+)').Groups[1].Value) }, Name | ForEach-Object { $_.Name }
    }
    foreach ($s in $Scenes) {
        Invoke-Godot ([IO.Path]::GetFileNameWithoutExtension($s)) @('--headless', '--path', $tmp, "res://__smoke/$s")
    }
}
if ($Tests) { Invoke-Godot 'tests' @('--headless', '--path', $tmp, 'res://tests/test_runner.tscn') }
if ($Shots) {
    # Windowed (real rendering) runs of shot_*.tscn; they save PNGs into .tools/shots via "--shots=<dir>".
    $shotDir = Join-Path $PSScriptRoot 'shots'
    New-Item -ItemType Directory -Force $shotDir | Out-Null
    # -ShotFilter takes one wildcard or a comma list ("shot_legends,shot_ui").
    $filters = @($ShotFilter -split ',' | ForEach-Object { $_.Trim() -replace '\.tscn$', '' } | Where-Object { $_ })
    Set-ProjectText $pgWin
    $filters | ForEach-Object { Get-ChildItem (Join-Path $tmp '__smoke') -Filter "$_.tscn" } |
        Sort-Object Name -Unique | ForEach-Object {
        Invoke-Godot $_.BaseName @('--path', $tmp, '--windowed', '--resolution', '1x1', "res://__smoke/$($_.Name)", '--', "--shots=$shotDir")
    }
    Set-ProjectText $pgText
}
if ($Lint) {
    $dirs = @(@('scripts', 'tests', 'ui', 'screens') | Where-Object { Test-Path (Join-Path $Project $_) })
    # -LintPaths: project-relative files or folders only (no rooted paths, no "..").
    $want = @($LintPaths | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if ($want.Count -gt 0) {
        $dirs = @()
        foreach ($p in $want) {
            if ([IO.Path]::IsPathRooted($p) -or $p -match '\.\.' -or $p -match ':') {
                "  -LintPaths: skipped '$p' (project-relative paths only)"; $script:failed = $true; continue
            }
            if (Test-Path (Join-Path $Project $p)) { $dirs += $p } else { "  -LintPaths: '$p' not found"; $script:failed = $true }
        }
    }
    Push-Location $Project
    $ErrorActionPreference = 'Continue'
    $out = @(& $Gdlint @dirs 2>&1 | ForEach-Object { "$_" })
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    Pop-Location
    "=== gdlint ($($dirs -join ', ')) exit=$code problems=$(@($out | Where-Object { $_ -match ':\d+: Error:' }).Count)"
    $out | Select-Object -First 60 | ForEach-Object { '  ' + $_ }
    if ($code -ne 0) { $script:failed = $true }
}
if ($Keep) { "kept: $tmp | user:// = $userDir" } elseif ($tmp) {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item $userDir -Recurse -Force -ErrorAction SilentlyContinue
}
if ($script:failed) { 'RESULT: FAIL'; exit 1 } else { 'RESULT: PASS'; exit 0 }
