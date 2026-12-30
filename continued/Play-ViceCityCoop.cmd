@echo off
setlocal EnableExtensions DisableDelayedExpansion
title ViceCityCoop - v1.11
set "COOP_INSTALL_ROOT=%~dp0"
set "COOP_LAUNCH_SELF=%~f0"
set "COOP_DISABLE_MODS="
if /I "%~1"=="--no-mods" set "COOP_DISABLE_MODS=1"
if /I "%~2"=="--no-mods" set "COOP_DISABLE_MODS=1"
set "COOP_DIAGNOSE_ONLY="
if /I "%~1"=="--diagnose" set "COOP_DIAGNOSE_ONLY=1"
powershell.exe -NoLogo -NoProfile -Command "$text=Get-Content -Raw -LiteralPath $env:COOP_LAUNCH_SELF; $marker='# --- LAUNCH_SCRIPT_BEGIN ---'; $at=$text.LastIndexOf($marker); if($at -lt 0){throw 'Embedded launcher script is missing.'}; & ([scriptblock]::Create($text.Substring($at+$marker.Length))); if ($null -ne $LASTEXITCODE) { exit $LASTEXITCODE }"
set "COOP_LAUNCH_EXIT=%errorlevel%"
if not "%COOP_LAUNCH_EXIT%"=="0" if not defined COOP_DIAGNOSE_ONLY pause
exit /b %COOP_LAUNCH_EXIT%

# --- LAUNCH_SCRIPT_BEGIN ---
param(
    [switch]$Intro,
    [switch]$SeriesS,
    [switch]$SeriesX,
    [switch]$Check,
    [string]$GameDir
)
$ErrorActionPreference = 'Stop'

$root = $env:COOP_INSTALL_ROOT
$base = Split-Path -Parent $root.TrimEnd('\')
$runtime = Join-Path $root 'runtime'
$tequila = Test-Path -LiteralPath (Join-Path $base 'tequila-launcher.exe') -PathType Leaf
$loaderName = if ($tequila) { 'Tequila' } else { 'Continued' }
$shvi = Join-Path $runtime 'shvi'
$coopExe = Join-Path $base 'ViceCityCoop.exe'
$build = 'v1.11'
$logs = Join-Path $runtime 'logs'
$launchLog = Join-Path $logs 'launch.log'
$hookLog = Join-Path $shvi 'shvi.log'
$reportPath = Join-Path $logs 'diagnostics.txt'

$parent = Split-Path -Parent $root.TrimEnd('\')
if ((Split-Path -Leaf $root.TrimEnd('\')) -in @('install-files', 'continued') -and
    (Test-Path -LiteralPath (Join-Path $parent 'ViceCityCoop-Manager.cmd') -PathType Leaf)) {
    $manager = Join-Path (Split-Path -Parent $root.TrimEnd('\')) 'ViceCityCoop-Manager.cmd'
    throw "This is the extracted install folder. Run ViceCityCoop-Manager.cmd from the extracted ZIP folder and choose Install or Update. Then open Play-ViceCityCoop.cmd from the installed folder. Manager: $manager"
}

$startupReport = [System.Collections.Generic.List[string]]::new()
$startupReport.Add("ViceCityCoop $build | $(Get-Date -Format s)")
Write-Host $startupReport[0] -ForegroundColor Cyan

function Write-Check([string]$Level, [string]$Message, [string]$LocalPath) {
    $line = "[$Level] $Message"
    $startupReport.Add($line)
    if ($LocalPath) { $line += " ($LocalPath)" }
    Write-Host $line
}
function Save-Diagnostics {
    try {
        New-Item -ItemType Directory -Force -Path $logs | Out-Null
        $startupReport | Set-Content -LiteralPath $reportPath -Encoding UTF8
        Write-Host "Diagnostic report: $reportPath"
    } catch {
        Write-Warning "Could not write the diagnostic report: $($_.Exception.Message)"
    }
}

$runtimeFiles = if ($tequila) {
    $agility = if (Test-Path -LiteralPath (Join-Path $base 'D3D12\D3D12Core.dll') -PathType Leaf) {
        'D3D12\D3D12Core.dll'
    } else {
        'native\D3D12\D3D12Core.dll'
    }
    @($agility,'tequila.exe','tequila-launcher.exe','ViceCityCoopRunner.exe','runtime\Tequila-Profile.ps1')
} else {
    @('D3D12\D3D12Core.dll','SDL3.dll')
}
foreach ($relativePath in $runtimeFiles + @(
    'ViceCityCoop.exe',
    'runtime\shvi\coop.ini',
    'runtime\shvi\shvi_core.dll',
    'runtime\shvi\plugins\story_probe.asi',
    'runtime\shvi\natives\1794606036.json'
)) {
    $location = if ($relativePath -like 'runtime\*') { $root } else { $base }
    $required = Join-Path $location $relativePath
    if (Test-Path -LiteralPath $required -PathType Leaf) {
        Write-Check OK $relativePath
    } else {
        Write-Check FAIL "Missing $relativePath. Choose Repair in ViceCityCoop Manager." $required
    }
}
if (-not (Test-Path -LiteralPath (Join-Path $root 'shader-replace-coop') -PathType Container)) {
    Write-Check FAIL 'The co-op shader folder is missing. Choose Repair in ViceCityCoop Manager.'
}
$manifestPath = Join-Path $root '.vicecitycoop-manifest.json'
$manifest = $null
if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
    Write-Check FAIL 'The install manifest is missing. Choose Repair in ViceCityCoop Manager.'
} else {
    try {
        $manifest = Get-Content -Raw -LiteralPath $manifestPath | ConvertFrom-Json
        if ($manifest.marker -ne 'ViceCityCoop-InPlace' -or $manifest.install -ne $root.TrimEnd('\') -or $manifest.vodkaBase -ne $base) {
            Write-Check FAIL 'The install manifest has no installation marker. Check it in ViceCityCoop Manager.'
        } elseif ($manifest.build -and $manifest.build -ne $build) {
            Write-Check WARN 'The launcher and install manifest report different builds. Choose Repair to refresh them.'
        }
    } catch {
        Write-Check FAIL 'The install manifest could not be read as JSON.' $manifestPath
    }
}

# Portable Continued keeps its launcher config beside the original executable.
# Read the game and data locations and launch preferences.
$configPath = Join-Path $base 'launcher-config.json'
if ($tequila) {
    $profileScript = Join-Path $runtime 'Tequila-Profile.ps1'
    if (Test-Path -LiteralPath $profileScript -PathType Leaf) {
        . ([scriptblock]::Create((Get-Content -LiteralPath $profileScript -Raw -Encoding UTF8)))
        $configPath = Get-TequilaProfilePath $base
    }
} elseif (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
    if ($base -and ((Test-Path -LiteralPath (Join-Path $base 'launcher-config.json') -PathType Leaf) -or
                    (Test-Path -LiteralPath (Join-Path $base 'vodka-portable.txt') -PathType Leaf))) {
        $configPath = Join-Path $base 'launcher-config.json'
    } else {
        $configPath = Join-Path $env:APPDATA 'app.skuza.vodka\launcher-config.json'
    }
}
$config = $null
if (Test-Path -LiteralPath $configPath -PathType Leaf) {
    try {
        $config = Get-Content -Raw -Encoding UTF8 -LiteralPath $configPath | ConvertFrom-Json
        Write-Check OK "$loaderName launcher configuration was read." $configPath
    } catch {
        Write-Check WARN 'VODKA Launcher configuration could not be read as JSON.' $configPath
    }
} else {
    Write-Check WARN 'VODKA Launcher configuration was not found.' $configPath
}
$resolvedGameDir = $GameDir
if (-not $resolvedGameDir -and $config -and $config.paths.gameDir) { $resolvedGameDir = [string]$config.paths.gameDir }
if (-not $resolvedGameDir -and $base -and (Test-Path -LiteralPath (Join-Path $base 'game_scarlett_master.exe') -PathType Leaf)) {
    $resolvedGameDir = $base
}
$title = $null
if (-not $resolvedGameDir) {
    Write-Check FAIL "Set the game folder in the $loaderName launcher, then reopen co-op."
} elseif (-not (Test-Path -LiteralPath $resolvedGameDir -PathType Container -ErrorAction SilentlyContinue)) {
    Write-Check FAIL 'The configured game folder is unavailable. Check the path in VODKA Launcher.' $resolvedGameDir
} else {
    $resolvedGameDir = (Get-Item -LiteralPath $resolvedGameDir).FullName
    if ($runtime.StartsWith($resolvedGameDir.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'ScriptHook requires the co-op runtime to be outside the game folder.'
    }
    $title = Join-Path $resolvedGameDir 'game_scarlett_master.exe'
    if (-not (Test-Path -LiteralPath $title -PathType Leaf)) {
        Write-Check FAIL 'Game executable was not found in the configured game folder.' $title
        $title = $null
    }
}

$sharedData = [string]$config.paths.dataDir
if ($sharedData -notmatch '^(?:[A-Za-z]:[\\/]|\\\\[^\\]+\\[^\\]+)' -or
    -not (Test-Path -LiteralPath $sharedData -PathType Container)) {
    Write-Check FAIL "$loaderName data folder unavailable. Check the data folder in the loader settings."
    $sharedData = $null
} else {
    $sharedData = (Get-Item -LiteralPath $sharedData).FullName
    Write-Check OK "Using the normal $loaderName profile and saves." $sharedData
}

if ($tequila -and $env:COOP_DIAGNOSE_ONLY -ne '1') {
    if ($startupReport -match '^\[FAIL\]') {
        Save-Diagnostics
        exit 1
    }
    if (Get-Process -Name 'tequila','tequila-launcher','tequila-native','ViceCityCoop','ViceCityCoopRunner' -ErrorAction SilentlyContinue) {
        Write-Check FAIL 'Close Tequila and its launcher before starting another session with the same saves.'
        Save-Diagnostics
        exit 1
    }
    Write-Check INFO 'Starting Tequila Classic with the co-op runner. F8 opens the co-op menu.'
    try {
        if ($env:COOP_DISABLE_MODS -eq '1') { $env:VISE_XINPUT_NO_BOOTSTRAP = '1' }
        $launchExit = Start-TequilaCoop $config $base $root -NoMods:($env:COOP_DISABLE_MODS -eq '1')
        if ($launchExit) { Write-Check FAIL "Tequila returned exit code $launchExit." (Join-Path $runtime 'tequila-start\logs') }
    } catch {
        Write-Check FAIL $_.Exception.Message
        $launchExit = 1
    }
    Save-Diagnostics
    exit $launchExit
}

$inheritedMods = $env:LARP_MODS_DIR
# Scope Continued's direct-launch overrides to this process.
foreach ($entry in (Get-ChildItem Env: | Where-Object { $_.Name -match '^(LARP_|VICTORY_|VODKA_)' })) {
    [Environment]::SetEnvironmentVariable($entry.Name, $null, 'Process')
}
$env:LARP_GAME_DIR = $resolvedGameDir
if ($sharedData) { $env:LARP_DATA_DIR = $sharedData }
$previousSaves = Join-Path $runtime 'data\7952987A\saves'
if (Test-Path -LiteralPath $previousSaves -PathType Container) {
    Write-Check WARN 'Found earlier separate co-op saves. They remain in the co-op runtime folder.' $previousSaves
}
$env:LARP_CACHE_DIR = Join-Path $runtime 'cache'
$env:LARP_SHADER_REPLACE = Join-Path $root 'shader-replace-coop'
$env:LARP_SDL_PATH = $base
$env:LARP_MNK_BINDINGS = Join-Path $runtime 'bindings.ini'
$bindingsSeed = [string]$config.paths.bindings
if ($title -and (-not $bindingsSeed -or -not (Test-Path -LiteralPath $bindingsSeed -PathType Leaf))) {
    $bindingsSeed = Join-Path $resolvedGameDir 'bindings.ini'
}
$profileScript = Join-Path $runtime 'Launch-Profile.ps1'
if (Test-Path -LiteralPath $profileScript -PathType Leaf) {
    . ([scriptblock]::Create((Get-Content -LiteralPath $profileScript -Raw -Encoding UTF8)))
    Set-CoopLaunchProfile $config $base $inheritedMods
} else {
    Write-Check FAIL 'The launch profile script is missing. Choose Repair in ViceCityCoop Manager.'
}
$env:LARP_DUALSENSE = 'auto'
$env:LARP_DS_TRIGGERS = '0'
$env:LARP_DS_HAPTICS = '0'
$env:LARP_LOG = 'info'
$env:NO_COLOR = '1'
$env:VICTORY_SCRIPTHOOK = '1'
$env:VICTORY_SCRIPTHOOK_DIR = $runtime

# The regular launcher passes these model and plugin directories to the host.
$graphicsPaths = @{
    LARP_STREAMLINE_DIR = 'streamline'
    LARP_DLSS_PATH = 'dlss'
    LARP_DLSS_INT8_DIR = 'dlss-int8'
    LARP_FSR_PATH = 'fsr'
    LARP_XESS_PATH = 'xess'
}
foreach ($name in $graphicsPaths.Keys) {
    $folder = $graphicsPaths[$name]
    $dir = Join-Path $base $folder
    if ($manifest.runtimePaths -and $manifest.runtimePaths.PSObject.Properties[$folder]) {
        $dir = [string]$manifest.runtimePaths.$folder
    }
    if (Test-Path -LiteralPath $dir -PathType Container) {
        [Environment]::SetEnvironmentVariable($name, $dir)
    }
}

# XeSS frame generation uses a swap chain selected before the game starts.
$settingsPath = if ($env:LARP_DATA_DIR) { Join-Path $env:LARP_DATA_DIR '7952987A\settings.ini' }
if ($settingsPath -and (Test-Path -LiteralPath $settingsPath -PathType Leaf)) {
    $saved = @{}
    foreach ($line in (Get-Content -LiteralPath $settingsPath)) {
        if ($line -match '^\s*(frame_generator|frame_generation)\s*=\s*(\w+)\s*(?:[#;].*)?$') {
            $saved[$Matches[1]] = $Matches[2]
        }
    }
    if ($saved['frame_generator'] -in @('xess','3') -and $saved['frame_generation'] -match '^([2-4])x?$') {
        $env:LARP_XESS_FG = $Matches[1]
    }
}

$console = if ($SeriesS) { 'series-s' } elseif ($SeriesX) { 'series-x' } elseif ($config -and $config.launch.console) { [string]$config.launch.console } else { 'series-s' }
if ($console -cnotin @('series-s','series-x')) {
    Write-Check FAIL 'Set launch.console to series-s or series-x in launcher-config.json.'
}
$skipIntro = -not $Intro -and $config.launch.skipIntro -ne $false
if ($Check) { return }

function Get-TitleTimestamp([string]$Path) {
    $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
    $reader = [IO.BinaryReader]::new($stream)
    try {
        if ($stream.Length -lt 64 -or $reader.ReadUInt16() -ne 0x5A4D) {
            throw 'The selected executable does not have a DOS header.'
        }
        $stream.Position = 0x3C
        $peOffset = $reader.ReadUInt32()
        if ($peOffset -gt ($stream.Length - 12)) { throw 'The PE header is out of bounds.' }
        $stream.Position = $peOffset
        if ($reader.ReadUInt32() -ne 0x00004550) { throw 'The PE signature is invalid.' }
        $stream.Position += 4
        $reader.ReadUInt32()
    } finally {
        $reader.Dispose()
    }
}

$profileLabel = if ($console -in @('series-s','series-x')) { $console } else { 'custom' }
Write-Check INFO "Launch profile: $profileLabel"
if ($title) {
    try {
        $timestamp = Get-TitleTimestamp $title
        Write-Check INFO "Title PE timestamp: $timestamp (expected 1794606036)"
        if ($timestamp -ne 1794606036) {
            Write-Check WARN 'The title build differs from the co-op native table. VODKA may open the game without the co-op menu.'
        }
    } catch {
        Write-Check WARN 'The title PE build ID could not be read.' $title
    }
}
if (Test-Path -LiteralPath (Join-Path $shvi 'overlay.off') -PathType Leaf) {
    Write-Check WARN 'The local overlay.off file disables the in-game co-op menu.' (Join-Path $shvi 'overlay.off')
}
$streamline = $env:LARP_STREAMLINE_DIR
if ($streamline -and (Test-Path -LiteralPath $streamline -PathType Container)) {
    Write-Check INFO 'Optional Streamline runtime found.'
    foreach ($file in @('sl.interposer.dll','sl.common.dll','sl.dlss_g.dll','sl.reflex.dll','sl.pcl.dll','nvngx_dlssg.dll')) {
        if (-not (Test-Path -LiteralPath (Join-Path $streamline $file) -PathType Leaf)) {
            Write-Check WARN "Streamline is missing $file. Frame Generation may be unavailable." (Join-Path $streamline $file)
        }
    }
} else {
    Write-Check INFO 'Optional Streamline runtime was not found.'
}
foreach ($name in @('dlss','dlss-int8','dlss-nr-compat','mfg','fsr','xess')) {
    $variable = $graphicsPaths.Keys | Where-Object { $graphicsPaths[$_] -eq $name } | Select-Object -First 1
    $path = if ($variable) { [Environment]::GetEnvironmentVariable($variable) } else { Join-Path $root $name }
    $state = if ($path -and (Test-Path -LiteralPath $path -PathType Container)) { 'found' } else { 'not found' }
    Write-Check INFO "Optional ${name}: $state"
}
if (Test-Path -LiteralPath $hookLog -PathType Leaf) {
    $loaded = Select-String -LiteralPath $hookLog -SimpleMatch 'story_probe.asi: load returned 0' -Quiet -ErrorAction SilentlyContinue
    $state = if ($loaded) { 'reported a successful plugin load' } else { 'has no successful co-op plugin load entry' }
    Write-Check INFO "Existing ScriptHook log $state." $hookLog
    $blocked = Select-String -LiteralPath $hookLog -Pattern 'story_probe: Startup blocked: missing ScriptHook native ([A-Z0-9_]+)$' -ErrorAction SilentlyContinue |
        Select-Object -Last 1
    if ($blocked) { Write-Check WARN "Existing ScriptHook log reports a missing native: $($blocked.Matches[0].Groups[1].Value)" }
}
if (Test-Path -LiteralPath $launchLog -PathType Leaf) {
    $lastExit = Get-Content -LiteralPath $launchLog -Tail 12 -ErrorAction SilentlyContinue | Where-Object { $_ -match '^Host exit code: -?\d+ \(0x[0-9A-F]{8}\)$' } | Select-Object -Last 1
    if ($lastExit) { Write-Check INFO "Previous launch: $lastExit" }
}
if (Test-Path -LiteralPath (Join-Path $logs 'launch.last-failed.log') -PathType Leaf) {
    Write-Check INFO 'A failed session log is available as launch.last-failed.log.'
}
if ($env:COOP_DIAGNOSE_ONLY -eq '1') {
    Save-Diagnostics
    return
}
if ($startupReport -match '^\[FAIL\]') {
    Save-Diagnostics
    exit 1
}

if (Get-Process -Name 'vodka-continued','ViceCityCoop','vodka-continued-coop' -ErrorAction SilentlyContinue) {
    Write-Check FAIL 'Close the running Continued or co-op game before playing with shared saves.'
    Save-Diagnostics
    exit 1
}
Set-Location -LiteralPath $base
[IO.Directory]::CreateDirectory((Join-Path $env:LARP_CACHE_DIR 'shaders')) | Out-Null
if ($bindingsSeed -and (Test-Path -LiteralPath $bindingsSeed -PathType Leaf) -and
    -not (Test-Path -LiteralPath $env:LARP_MNK_BINDINGS)) {
    [IO.File]::Copy($bindingsSeed, $env:LARP_MNK_BINDINGS)
}
Remove-Item -LiteralPath (Join-Path $shvi 'probe_status.txt') -ErrorAction SilentlyContinue

Write-Host 'VICE CITY CO-OP  /  VODKA Continued 1.1.5' -ForegroundColor Magenta
Write-Host "Game: $title ($console)"
Write-Host 'Open the co-op menu in-game with F8.'
$arguments = @('run', $title, '--execute', '--console', $console, '--')
if ($skipIntro) { $arguments += '-skipToIIS' }
$hookBefore = Get-Item -LiteralPath $hookLog -ErrorAction SilentlyContinue
try {
    New-Item -ItemType Directory -Force -Path $logs | Out-Null
    if (Test-Path -LiteralPath $launchLog -PathType Leaf) {
        Copy-Item -LiteralPath $launchLog -Destination (Join-Path $logs 'launch.previous.log') -Force
    }
    $startupReport | Set-Content -LiteralPath $launchLog -Encoding Unicode
} catch {
    Write-Warning "Could not create the launch log: $($_.Exception.Message)"
    $launchLog = $null
}
if ($launchLog) {
    Write-Host "Launcher log: $launchLog"
    $unhandledException = $null
    $previousErrorAction = $ErrorActionPreference
    try {
        # The host writes ScriptHook diagnostics to stderr even when it continues successfully.
        $ErrorActionPreference = 'Continue'
        $global:LASTEXITCODE = $null
        & $coopExe @arguments 2>&1 | ForEach-Object {
            $line = $_.ToString()
            if ($line -match '\blarp: unhandled exception (0x[0-9A-F]{8})\b') {
                $unhandledException = $Matches[1]
            }
            $line
        } | Tee-Object -FilePath $launchLog -Append
        $hostExitCode = if ($null -eq $global:LASTEXITCODE) { 1 } else { $global:LASTEXITCODE }
    } finally {
        $ErrorActionPreference = $previousErrorAction
    }
    $exitLine = 'Host exit code: {0} (0x{0:X8})' -f [int]$hostExitCode
    Write-Check INFO $exitLine
    $failed = $hostExitCode -ne 0 -or $unhandledException
    if ($unhandledException) { Write-Check FAIL "The host reported an unhandled game exception: $unhandledException." }
    try {
        if ($unhandledException) {
            Add-Content -LiteralPath $launchLog -Value "Game exception: $unhandledException" -Encoding Unicode
        }
        Add-Content -LiteralPath $launchLog -Value $exitLine -Encoding Unicode
        if ($failed) {
            $failedLog = Join-Path $logs 'launch.last-failed.log'
            Copy-Item -LiteralPath $launchLog -Destination $failedLog -Force
            Write-Host "Failed session log: $failedLog" -ForegroundColor Yellow
            $hookAfter = Get-Item -LiteralPath $hookLog -ErrorAction SilentlyContinue
            if ($hookAfter -and (-not $hookBefore -or $hookAfter.LastWriteTimeUtc -ne $hookBefore.LastWriteTimeUtc)) {
                $failedHookLog = Join-Path $logs 'shvi.last-failed.log'
                Copy-Item -LiteralPath $hookLog -Destination $failedHookLog -Force
                Write-Host "Failed session ScriptHook log: $failedHookLog" -ForegroundColor Yellow
            } elseif (Test-Path -LiteralPath (Join-Path $logs 'shvi.last-failed.log') -PathType Leaf) {
                # Retire the older ScriptHook snapshot when the new failure never started ScriptHook.
                Move-Item -LiteralPath (Join-Path $logs 'shvi.last-failed.log') -Destination (Join-Path $logs 'shvi.previous-failed.log') -Force
            }
        }
    } catch {
        Write-Warning "Could not finish saving the launch log: $($_.Exception.Message)"
    }
    if ($failed) {
        Save-Diagnostics
        if ($hostExitCode -eq 0) { exit 1 }
    }
    exit $hostExitCode
}
& $coopExe @arguments
exit $LASTEXITCODE
