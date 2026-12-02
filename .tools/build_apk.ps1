# Builds the Android APK from the "Android" preset in export_presets.cfg.
# Copies the project to a temp dir (like check.ps1: the working .godot cache is never touched), imports it,
# exports a release APK signed with the Telepuztopia key, then verifies signature, manifest and contents.
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File .tools\build_apk.ps1 [-Bump] [-DebugBuild] [-Out <file.apk>]
#   -Bump        version/code + 1 in export_presets.cfg before the build (every build after the first one).
#   -DebugBuild  debug template signed with Godot's debug key (keystores\debug.keystore) instead of release.
#   -Rev <commit> build a committed snapshot instead of the working tree.
# The release key lives OUTSIDE the project: %USERPROFILE%\.android\telepuztopia\release.txt holds the lines
# keystore=<path>, alias=<name>, password=<password> (override with -KeyFile or $env:TT_KEY_FILE).
# The JDK and Android SDK come from the Godot 4.3 editor settings (Editor Settings > Export > Android).
param(
    [string]$Project = (Split-Path -Parent $PSScriptRoot),
    [switch]$Bump,
    [switch]$DebugBuild,
    [string]$Out = '',
    [string]$Rev = '',
    [string]$KeyFile = $(if ($env:TT_KEY_FILE) { $env:TT_KEY_FILE } else { Join-Path $env:USERPROFILE '.android\telepuztopia\release.txt' }),
    [string]$Godot = 'C:\Users\HomePC\Documents\Godot_v4.3-stable_win64_console.exe',
    [int]$TimeoutSec = 900,
    [switch]$Keep
)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$ErrorActionPreference = 'Stop'
$utf8 = [Text.UTF8Encoding]::new($false)

function Get-EditorSetting([string]$key) {
    $es = Join-Path $env:APPDATA 'Godot\editor_settings-4.3.tres'
    if (-not (Test-Path $es)) { return '' }
    $m = Select-String -Path $es -Pattern ('^' + [regex]::Escape($key) + ' = "(.*)"$') | Select-Object -First 1
    if ($m) { return $m.Matches[0].Groups[1].Value.Replace('/', '\') }
    return ''
}
$jdk = Get-EditorSetting 'export/android/java_sdk_path'
$sdk = Get-EditorSetting 'export/android/android_sdk_path'
if (-not $jdk -or -not (Test-Path (Join-Path $jdk 'bin\java.exe'))) { throw "Java SDK path is not set in the Godot 4.3 editor settings ($jdk)" }
if (-not $sdk -or -not (Test-Path (Join-Path $sdk 'platform-tools\adb.exe'))) { throw "Android SDK path is not set in the Godot 4.3 editor settings ($sdk)" }
$bt = Get-ChildItem (Join-Path $sdk 'build-tools') -Directory | Sort-Object { [version]($_.Name -replace '[^0-9.].*$', '') } -Descending | Select-Object -First 1
if (-not $bt) { throw "no Android build-tools in $sdk" }

# Version from the preset (+1 with -Bump).
$presetPath = Join-Path $Project 'export_presets.cfg'
$preset = [IO.File]::ReadAllText($presetPath, $utf8)
$code = [int]([regex]::Match($preset, '(?m)^version/code=(\d+)').Groups[1].Value)
$vname = [regex]::Match($preset, '(?m)^version/name="([^"]*)"').Groups[1].Value
if ($Bump) {
    $code += 1
    $preset = [regex]::Replace($preset, '(?m)^version/code=\d+', "version/code=$code")
    [IO.File]::WriteAllText($presetPath, $preset, $utf8)
}
$kind = if ($DebugBuild) { 'debug' } else { 'release' }
if (-not $Out) {
    $suffix = if ($DebugBuild) { '-debug' } else { '' }
    $Out = Join-Path $Project "builds\telepuztopia-$vname-$code$suffix.apk"
}
$Out = [IO.Path]::GetFullPath($Out)
$outDir = Split-Path -Parent $Out
New-Item -ItemType Directory -Force $outDir | Out-Null
# Godot must never scan the builds folder inside the project.
if ($outDir -eq (Join-Path $Project 'builds')) { $gi = Join-Path $outDir '.gdignore'; if (-not (Test-Path $gi)) { New-Item -ItemType File $gi | Out-Null } }
if (Test-Path $Out) { Remove-Item $Out -Force }
"version $vname (code $code), $kind -> $Out"

$runId = 'tt_apk_' + [guid]::NewGuid().ToString('N').Substring(0, 8)
$tmp = Join-Path $env:TEMP $runId
if ($Rev) {
    # A committed snapshot (agents may be editing the working tree); the preset's version comes from the tree.
    New-Item -ItemType Directory -Force $tmp | Out-Null
    $src = Join-Path $env:TEMP "$runId.zip"
    git -C $Project archive --format=zip -o $src $Rev -- . ':(exclude).tools'
    if ($LASTEXITCODE -ne 0) { throw "git archive $Rev failed" }
    tar.exe -xf $src -C $tmp
    Remove-Item $src -Force
    Copy-Item $presetPath (Join-Path $tmp 'export_presets.cfg') -Force
    "source: commit $(git -C $Project rev-parse --short $Rev)"
} else {
    robocopy $Project $tmp /E /XD .git .godot .tools builds /NFL /NDL /NJH /NJS /NP | Out-Null
    "source: working tree"
}

$env:JAVA_HOME = $jdk
$env:Path = (Join-Path $jdk 'bin') + ';' + $env:Path
if ($DebugBuild) {
    Remove-Item Env:\GODOT_ANDROID_KEYSTORE_RELEASE_PATH, Env:\GODOT_ANDROID_KEYSTORE_RELEASE_USER, Env:\GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD -ErrorAction SilentlyContinue
} else {
    if (-not (Test-Path $KeyFile)) { throw "release key file not found: $KeyFile (see .tools/build_apk.ps1 header)" }
    $kv = @{}
    Get-Content $KeyFile -Encoding UTF8 | Where-Object { $_ -match '^\s*([a-z]+)\s*=\s*(.+?)\s*$' } | ForEach-Object { $kv[$Matches[1]] = $Matches[2] }
    foreach ($k in @('keystore', 'alias', 'password')) { if (-not $kv[$k]) { throw "'$k=' missing in $KeyFile" } }
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $kv['keystore']
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = $kv['alias']
    $env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $kv['password']
}

$bad = 'SCRIPT ERROR|SHADER ERROR|Parse Error|^ERROR:|\bERROR:|Failed to load|Invalid call|null instance'
$script:failed = $false
function Invoke-Godot([string]$name, [string[]]$godotArgs) {
    $log = Join-Path $tmp "_$name.out.log"
    $err = Join-Path $tmp "_$name.err.log"
    $p = Start-Process -FilePath $Godot -ArgumentList $godotArgs -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError $err
    $null = $p.Handle
    $timedOut = -not $p.WaitForExit($TimeoutSec * 1000)
    if ($timedOut) { try { $p.Kill() } catch {} }
    $lines = @()
    foreach ($f in @($log, $err)) { if (Test-Path $f) { $lines += Get-Content $f -Encoding UTF8 } }
    if ($timedOut) { $lines += 'ERROR: TIMEOUT' }
    $errs = @($lines | Where-Object { $_ -match $bad } | Select-Object -Unique)
    $script:lastExit = $p.ExitCode
    "=== $name (exit=$($p.ExitCode)) errors=$($errs.Count)"
    $errs | Select-Object -First 20 | ForEach-Object { '  ' + $_ }
    if ($errs.Count -gt 0) { $script:failed = $true }
}

Invoke-Godot 'import' @('--headless', '--path', $tmp, '--import')
if ($script:lastExit -ne 0) {
    "  import exited with $($script:lastExit), retrying once"
    $script:failed = $false
    Invoke-Godot 'import_retry' @('--headless', '--path', $tmp, '--import')
}
$exportFlag = if ($DebugBuild) { '--export-debug' } else { '--export-release' }
$exportStart = Get-Date
Invoke-Godot 'export' @('--headless', '--path', $tmp, $exportFlag, 'Android', $Out)
if (-not (Test-Path $Out)) {
    # Windows Defender can hold Godot's fresh temporary APK (%LOCALAPPDATA%\Godot\tmpexport-*.apk) while it
    # scans it: "Could not unzip temporary unaligned APK". Drop this run's leftovers and retry once.
    "  export failed, retrying once in 15 s"
    Start-Sleep -Seconds 15
    Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Godot') -Filter 'tmpexport*' -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -ge $exportStart } | Remove-Item -Force -ErrorAction SilentlyContinue
    $script:failed = $false
    Invoke-Godot 'export_retry' @('--headless', '--path', $tmp, $exportFlag, 'Android', $Out)
}
Remove-Item Env:\GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD -ErrorAction SilentlyContinue
if (-not (Test-Path $Out)) { "APK NOT CREATED"; $script:failed = $true }
else {
    "--- apk: {0:N1} MB" -f ((Get-Item $Out).Length / 1MB)
    $ErrorActionPreference = 'Continue'
    $sig = & (Join-Path $bt.FullName 'apksigner.bat') verify --verbose --print-certs $Out 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -ne 0) { "SIGNATURE FAIL"; $sig | Select-Object -First 8; $script:failed = $true }
    else { $sig | Where-Object { $_ -match 'Verified using v[0-9] scheme.*true|Signer #1 certificate DN|Signer #1 certificate SHA-256' } | ForEach-Object { '  ' + $_ } }
    $badging = & (Join-Path $bt.FullName 'aapt2.exe') dump badging $Out 2>&1 | ForEach-Object { "$_" }
    $badging | Where-Object { $_ -match "^(package|sdkVersion|targetSdkVersion|uses-permission|application-label:|application: |launchable-activity|native-code|uses-gl-es)" } |
        ForEach-Object { '  ' + $_.Substring(0, [Math]::Min(170, $_.Length)) }
    $ErrorActionPreference = 'Stop'
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z = [IO.Compression.ZipFile]::OpenRead($Out)
    $names = @($z.Entries | ForEach-Object { $_.FullName })
    $z.Dispose()
    $leak = @($names | Where-Object { $_ -match '(^|/)(tests|\.tools|tools|builds)/' })
    "  entries: $($names.Count), native libs: " + (($names | Where-Object { $_ -like 'lib/*' }) -join ', ')
    if ($leak.Count -gt 0) { "  EXCLUDED FILES INSIDE: " + (($leak | Select-Object -First 5) -join ', '); $script:failed = $true }
}
if (-not $Keep) { Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue }
if ($script:failed) { "RESULT: FAIL"; exit 1 }
"RESULT: PASS"
