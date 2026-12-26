@echo off
setlocal EnableExtensions
title ViceCityCoop - VODKA 0.9.2
set "COOP_INSTALL_ROOT=%~dp0"
set "COOP_LAUNCH_SELF=%~f0"
powershell.exe -NoLogo -NoProfile -Command "$text=Get-Content -Raw -LiteralPath $env:COOP_LAUNCH_SELF; $marker='# --- LAUNCH_PS_PAYLOAD ---'; $at=$text.LastIndexOf($marker); if($at -lt 0){throw 'Embedded launcher payload is missing.'}; & ([scriptblock]::Create($text.Substring($at+$marker.Length)))"
if errorlevel 1 pause
exit /b %errorlevel%

# --- LAUNCH_PS_PAYLOAD ---
param(
    [switch]$Intro,
    [switch]$SeriesS,
    [switch]$SeriesX,
    [switch]$Check,
    [string]$GameDir
)
$ErrorActionPreference = 'Stop'

$root = $env:COOP_INSTALL_ROOT
$runtime = Join-Path $root 'runtime'
$shvi = Join-Path $runtime 'shvi'
$coopExe = Join-Path $root 'vodka-coop.exe'

if (-not (Test-Path -LiteralPath $coopExe -PathType Leaf)) { throw "Missing rebuilt host: $coopExe" }
foreach ($required in @(
    (Join-Path $shvi 'shvi_core.dll'),
    (Join-Path $shvi 'plugins\story_probe.asi'),
    (Join-Path $shvi 'natives\1794606036.json')
)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Missing co-op component: $required" }
}

$configPath = Join-Path $env:APPDATA 'app.skuza.vodka\launcher-config.json'
$config = if (Test-Path -LiteralPath $configPath -PathType Leaf) {
    Get-Content -Raw -Encoding UTF8 -LiteralPath $configPath | ConvertFrom-Json
} else { $null }
$resolvedGameDir = $GameDir
if (-not $resolvedGameDir -and $config -and $config.paths.gameDir) { $resolvedGameDir = [string]$config.paths.gameDir }
if (-not $resolvedGameDir) { throw 'Game folder was not found. Set it in VODKA Launcher, then reopen co-op.' }
$title = Join-Path $resolvedGameDir 'game_scarlett_master.exe'
if (-not (Test-Path -LiteralPath $title -PathType Leaf)) { throw "Game executable not found: $title" }

$env:LARP_GAME_DIR = $resolvedGameDir
$env:LARP_DATA_DIR = if ($config -and $config.paths.dataDir) { [string]$config.paths.dataDir } else { Join-Path $env:APPDATA 'app.skuza.vodka\data' }
$env:LARP_CACHE_DIR = if ($config -and $config.paths.cacheDir) { [string]$config.paths.cacheDir } else { Join-Path $env:APPDATA 'app.skuza.vodka\cache' }
$env:LARP_SHADER_REPLACE = Join-Path $root 'shader-replace'
$bindings = if ($config -and $config.paths.bindings) { [string]$config.paths.bindings } else { Join-Path $resolvedGameDir 'bindings.ini' }
if (Test-Path -LiteralPath $bindings -PathType Leaf) { $env:LARP_MNK_BINDINGS = $bindings }
$env:LARP_NO_MODS = '1'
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
    $dir = Join-Path $root $graphicsPaths[$name]
    if (-not [Environment]::GetEnvironmentVariable($name) -and (Test-Path -LiteralPath $dir -PathType Container)) {
        [Environment]::SetEnvironmentVariable($name, $dir)
    }
}

# XeSS frame generation uses a swap chain selected before the game starts.
$settingsPath = Join-Path $env:LARP_DATA_DIR '7952987A\settings.ini'
if (-not $env:LARP_XESS_FG -and (Test-Path -LiteralPath $settingsPath -PathType Leaf)) {
    $saved = @{}
    foreach ($line in (Get-Content -LiteralPath $settingsPath)) {
        if ($line -match '^\s*(frame_generator|frame_generation)\s*=\s*(\w+)\s*(?:[#;].*)?$') {
            $saved[$Matches[1]] = $Matches[2]
        }
    }
    $generator = if ($env:LARP_FRAME_GENERATOR) { $env:LARP_FRAME_GENERATOR } else { $saved['frame_generator'] }
    $rate = if ($env:LARP_FRAME_GENERATION) { $env:LARP_FRAME_GENERATION } else { $saved['frame_generation'] }
    if ($generator -in @('xess','3') -and $rate -match '^([2-4])x?$') {
        $env:LARP_XESS_FG = $Matches[1]
    }
}

$console = if ($SeriesS) { 'series-s' } elseif ($SeriesX) { 'series-x' } elseif ($config -and $config.launch.console) { [string]$config.launch.console } else { 'series-s' }
$skipIntro = -not $Intro
if ($Check) { return }
New-Item -ItemType Directory -Force $env:LARP_DATA_DIR, $env:LARP_CACHE_DIR, (Join-Path $runtime 'logs') | Out-Null
Remove-Item -LiteralPath (Join-Path $shvi 'probe_status.txt') -ErrorAction SilentlyContinue

Write-Host 'VICE CITY CO-OP  /  VODKA 0.9.2' -ForegroundColor Magenta
Write-Host "Game: $title ($console)"
Write-Host 'Open the co-op menu in-game with F8.'
$arguments = @('run', $title, '--execute', '--console', $console, '--')
if ($skipIntro) { $arguments += '-skipToIIS' }
& $coopExe @arguments
exit $LASTEXITCODE


