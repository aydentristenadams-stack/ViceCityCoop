@echo off
setlocal EnableExtensions
title 4PlayersCoop Manager - VODKA 0.9.2
color 0B

:menu
cls
echo.
echo ================================================================
echo             4PLAYERSCOOP MANAGER - VODKA 0.9.2
echo ================================================================
echo.
echo   [1] Install co-op
echo   [2] Repair installation
echo   [3] Update installation
echo   [4] Uninstall co-op
echo   [5] Exit
echo.
choice /C 12345 /N /M "  Choose an option: "
if errorlevel 5 goto :done
if errorlevel 4 set "COOP_MANAGER_ACTION=Uninstall" & goto :run
if errorlevel 3 set "COOP_MANAGER_ACTION=Update" & goto :run
if errorlevel 2 set "COOP_MANAGER_ACTION=Repair" & goto :run
if errorlevel 1 set "COOP_MANAGER_ACTION=Install" & goto :run

:run
cls
color 0B
echo.
echo   Working on: %COOP_MANAGER_ACTION%
echo.
set "COOP_MANAGER_SELF=%~f0"
set "COOP_MANAGER_ROOT=%~dp0"
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$self=$env:COOP_MANAGER_SELF; $text=Get-Content -Raw -LiteralPath $self; $marker='# --- PS_PAYLOAD_BEGIN ---'; $at=$text.LastIndexOf($marker); if($at -lt 0){throw 'Embedded manager payload is missing.'}; $code=$text.Substring($at+$marker.Length); $tmp=Join-Path $env:TEMP ('4PlayersCoop-Manager-'+[guid]::NewGuid().ToString()+'.ps1'); Set-Content -LiteralPath $tmp -Value $code -Encoding UTF8; try { & powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File $tmp -Action $env:COOP_MANAGER_ACTION -PackageRoot $env:COOP_MANAGER_ROOT; exit $LASTEXITCODE } finally { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }"
if errorlevel 1 (color 0C & echo. & echo   The operation failed.) else (color 0A & echo. & echo   Operation completed.)
echo.
pause
color 0B
goto :menu

:done
color 07
echo.
echo   Thanks for using 4PlayersCoop Manager.
exit /b 0

# --- PS_PAYLOAD_BEGIN ---
param(
    [Parameter(Mandatory=$true)][ValidateSet('Install','Repair','Update','Uninstall')][string]$Action,
    [Parameter(Mandatory=$true)][string]$PackageRoot
)
$ErrorActionPreference = 'Stop'
$PayloadRoot = Join-Path $PackageRoot 'payload'
$ManifestName = '.4playerscoop-manifest.json'
$InstallName = '4PlayersCoop-v0.9.2'

function Get-VodkaCandidates {
    $roots = @(
        'C:\Recomp Library',
        (Join-Path $env:ProgramFiles 'VODKA'),
        (Join-Path $env:USERPROFILE 'Downloads'),
        (Join-Path $env:USERPROFILE 'Desktop'),
        (Join-Path $env:USERPROFILE 'Documents')
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Container) }
    $found = [System.Collections.Generic.List[string]]::new()
    foreach ($root in $roots) {
        if (Test-Path -LiteralPath (Join-Path $root 'vodka.exe') -PathType Leaf) {
            $found.Add((Resolve-Path -LiteralPath $root).Path)
        }
        Get-ChildItem -LiteralPath $root -Directory -Depth 3 -ErrorAction SilentlyContinue | ForEach-Object {
            if (Test-Path -LiteralPath (Join-Path $_.FullName 'vodka.exe') -PathType Leaf) { $found.Add($_.FullName) }
        }
    }
    $found | Sort-Object -Unique
}

function Select-VodkaBase {
    $candidates = @(Get-VodkaCandidates)
    if ($candidates.Count -eq 0) {
        $manual = Read-Host 'Enter the full path to your VODKA 0.9.2 folder'
        if (-not (Test-Path -LiteralPath (Join-Path $manual 'vodka.exe') -PathType Leaf)) { throw "No vodka.exe found in '$manual'." }
        return (Resolve-Path -LiteralPath $manual).Path
    }
    if ($candidates.Count -eq 1) { Write-Host "Found VODKA: $($candidates[0])" -ForegroundColor Cyan; return $candidates[0] }
    Write-Host 'VODKA installations found:' -ForegroundColor Yellow
    for ($i=0; $i -lt $candidates.Count; $i++) { Write-Host "[$($i+1)] $($candidates[$i])" -ForegroundColor White }
    $choice = [int](Read-Host 'Choose a number')
    if ($choice -lt 1 -or $choice -gt $candidates.Count) { throw 'Invalid VODKA selection.' }
    $candidates[$choice-1]
}

function Assert-VodkaRuntime([string]$Base) {
    $required = @('vodka.exe','D3D12\D3D12Core.dll','streamline\sl.interposer.dll','dlss\nvngx_dlssnr.dll')
    $missing = @($required | Where-Object { -not (Test-Path -LiteralPath (Join-Path $Base $_) -PathType Leaf) })
    if ($missing.Count) { throw "Missing required VODKA runtime files: $($missing -join ', ')" }
}
function Get-InstallPath([string]$Base) { Join-Path (Split-Path -Parent $Base) $InstallName }
function Copy-CoopPayload([string]$Install) {
    New-Item -ItemType Directory -Force -Path $Install | Out-Null
    Get-ChildItem -LiteralPath $PayloadRoot -Force | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $Install $_.Name) -Recurse -Force }
}
function Ensure-RuntimeLink([string]$Install,[string]$Base,[string]$Name) {
    $source=Join-Path $Base $Name; $target=Join-Path $Install $Name
    if (-not (Test-Path -LiteralPath $source -PathType Container)) { throw "Missing runtime folder: $source" }
    if (Test-Path -LiteralPath $target) {
        $item=Get-Item -LiteralPath $target -Force
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return }
        throw "Cannot link '$Name': a normal folder already exists in the co-op folder."
    }
    New-Item -ItemType Junction -Path $target -Target $source | Out-Null
}
function Install-RuntimeLinks([string]$Install,[string]$Base) {
    foreach($name in @('D3D12','streamline','dlss','dlss-int8','dlss-nr-compat','mfg')) { Ensure-RuntimeLink $Install $Base $name }
}
function Write-Manifest([string]$Install,[string]$Base) {
    [ordered]@{marker='4PlayersCoop-v0.9.2';install=$Install;vodkaBase=$Base;installedUtc=[DateTime]::UtcNow.ToString('o')} |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $Install $ManifestName) -Encoding UTF8
}
function Read-Manifest([string]$Install) {
    $path=Join-Path $Install $ManifestName
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Co-op manifest not found: $path" }
    $m=Get-Content -Raw -LiteralPath $path | ConvertFrom-Json
    if ($m.marker -ne '4PlayersCoop-v0.9.2' -or $m.install -ne $Install) { throw 'Selected folder was not created by this manager.' }
    $m
}

try {
    $base=Select-VodkaBase
    $install=Get-InstallPath $base
    if ($Action -eq 'Install') {
        Assert-VodkaRuntime $base
        if (Test-Path -LiteralPath $install) { $answer=Read-Host "$install already exists. Repair it? (Y/N)"; if($answer -notmatch '^(y|yes)$'){exit 1} }
        Copy-CoopPayload $install; Install-RuntimeLinks $install $base; Write-Manifest $install $base
        Write-Host "Installed to $install" -ForegroundColor Green
    } elseif ($Action -eq 'Uninstall') {
        if (-not (Test-Path -LiteralPath $install)) { throw "Co-op installation not found: $install" }
        Read-Manifest $install | Out-Null
        $answer=Read-Host "Remove only '$install'? (Y/N)"; if($answer -match '^(y|yes)$'){Remove-Item -LiteralPath $install -Recurse -Force; Write-Host 'Removed co-op; VODKA was not changed.' -ForegroundColor Green}
    } else {
        Assert-VodkaRuntime $base
        if (-not (Test-Path -LiteralPath $install)) { throw "Co-op installation not found: $install" }
        Read-Manifest $install | Out-Null
        Copy-CoopPayload $install; Install-RuntimeLinks $install $base; Write-Manifest $install $base
        Write-Host "$Action completed at $install" -ForegroundColor Green
    }
} catch { Write-Host $_.Exception.Message -ForegroundColor Red; exit 1 }
