@echo off
setlocal EnableExtensions
title ViceCityCoop - VODKA 0.9.2
color 0D

:menu
cls
echo.
echo   +----------------------------------------------------------+
echo   ^|        V I C E   C I T Y   C O - O P                     ^|
echo   ^|        VODKA 0.9.2  /  LOCAL MULTIPLAYER                  ^|
echo   +----------------------------------------------------------+
echo.
echo   [1] Install ViceCityCoop
echo   [2] Repair installation
echo   [3] Update installation
echo   [4] Uninstall ViceCityCoop
echo   [5] Exit
echo.
choice /C 12345 /N /M "  Choose an option: "
if errorlevel 255 goto :done
if errorlevel 5 goto :done
if errorlevel 4 (set "COOP_MANAGER_ACTION=Uninstall" & goto :run)
if errorlevel 3 (set "COOP_MANAGER_ACTION=Update" & goto :run)
if errorlevel 2 (set "COOP_MANAGER_ACTION=Repair" & goto :run)
if errorlevel 1 (set "COOP_MANAGER_ACTION=Install" & goto :run)
goto :done

:run
cls
color 0D
echo.
echo   Working on: %COOP_MANAGER_ACTION%
echo.
set "COOP_MANAGER_SELF=%~f0"
set "COOP_MANAGER_ROOT=%~dp0"
powershell.exe -NoLogo -NoProfile -Command "$text=Get-Content -Raw -LiteralPath $env:COOP_MANAGER_SELF; $marker='# --- PS_PAYLOAD_BEGIN ---'; $at=$text.LastIndexOf($marker); if($at -lt 0){throw 'Embedded manager payload is missing.'}; $script=[scriptblock]::Create($text.Substring($at+$marker.Length)); & $script -Action $env:COOP_MANAGER_ACTION -PackageRoot $env:COOP_MANAGER_ROOT"
if errorlevel 1 (color 0C & echo. & echo   The operation failed.) else (color 0A & echo. & echo   Operation completed.)
echo.
pause
color 0D
goto :menu

:done
color 07
echo.
echo   See you in Vice City.
exit /b 0

# --- PS_PAYLOAD_BEGIN ---
param(
    [Parameter(Mandatory=$true)][ValidateSet('Install','Repair','Update','Uninstall')][string]$Action,
    [Parameter(Mandatory=$true)][string]$PackageRoot
)
$ErrorActionPreference = 'Stop'
$PayloadRoot = Join-Path $PackageRoot 'payload'
$ManifestName = '.vicecitycoop-manifest.json'
$InstallName = 'ViceCityCoop-v0.9.2'
$LegacyManifestName = '.4playerscoop-manifest.json'
$LegacyInstallName = '4PlayersCoop-v0.9.2'
$config = $null
$configPath = Join-Path $env:APPDATA 'app.skuza.vodka\launcher-config.json'
if (Test-Path -LiteralPath $configPath -PathType Leaf) {
    try { $config = Get-Content -Raw -Encoding UTF8 -LiteralPath $configPath | ConvertFrom-Json }
    catch { Write-Warning "Unable to read VODKA's launcher settings. Checking common folders." }
}

function Resolve-VodkaBase([string]$Path) {
    $Path = $Path.Trim().Trim('"')
    if (-not $Path) { return }
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        if ((Split-Path -Leaf $Path) -notin @('vodka.exe','larp.exe')) { return }
        $Path = Split-Path -Parent $Path
    }
    foreach ($exe in @('vodka.exe','larp.exe')) {
        if (Test-Path -LiteralPath (Join-Path $Path $exe) -PathType Leaf) {
            return (Resolve-Path -LiteralPath $Path).Path
        }
    }
}

function Get-VodkaCandidates {
    $roots = @(
        'C:\Recomp Library',
        $PackageRoot,
        (Split-Path -Parent $PackageRoot.TrimEnd('\')),
        (Join-Path $env:ProgramFiles 'VODKA'),
        [Environment]::GetFolderPath('Desktop'),
        [Environment]::GetFolderPath('MyDocuments'),
        (Join-Path $env:USERPROFILE 'Downloads'),
        (Join-Path $env:USERPROFILE 'Desktop'),
        (Join-Path $env:USERPROFILE 'Documents')
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Container) }
    $found = [System.Collections.Generic.List[string]]::new()
    foreach ($drive in [IO.DriveInfo]::GetDrives()) {
        if ($drive.DriveType -ne 'Fixed' -or -not $drive.IsReady) { continue }
        foreach ($folder in @('VODKA','Recomp Library','Games','Downloads')) {
            $roots += Join-Path $drive.RootDirectory.FullName $folder
        }
        $base = Resolve-VodkaBase $drive.RootDirectory.FullName
        if ($base) { $found.Add($base) }
    }
    foreach ($root in ($roots | Where-Object { Test-Path -LiteralPath $_ -PathType Container } | Sort-Object -Unique)) {
        $base = Resolve-VodkaBase $root
        if ($base) { $found.Add($base) }
        Get-ChildItem -LiteralPath $root -Directory -Depth 3 -ErrorAction SilentlyContinue | ForEach-Object {
            $base = Resolve-VodkaBase $_.FullName
            if ($base) { $found.Add($base) }
        }
    }
    $found | Sort-Object -Unique
}

function Select-VodkaBase {
    $configured = Resolve-VodkaBase ([string]$config.paths.larpExe)
    if ($configured) {
        Write-Host "Using VODKA Launcher configuration: $configured" -ForegroundColor Cyan
        return $configured
    }
    $candidates = @(Get-VodkaCandidates)
    if ($candidates.Count -eq 0) {
        $manual = Read-Host 'VODKA was not detected. Paste your VODKA folder or executable path'
        $base = Resolve-VodkaBase $manual
        if (-not $base) { throw "No VODKA executable found at '$manual'." }
        return $base
    }
    if ($candidates.Count -eq 1) { Write-Host "Found VODKA: $($candidates[0])" -ForegroundColor Cyan; return $candidates[0] }
    Write-Host 'VODKA installations found:' -ForegroundColor Yellow
    for ($i=0; $i -lt $candidates.Count; $i++) { Write-Host "[$($i+1)] $($candidates[$i])" -ForegroundColor White }
    $choice = [int](Read-Host 'Choose a number')
    if ($choice -lt 1 -or $choice -gt $candidates.Count) { throw 'Invalid VODKA selection.' }
    $candidates[$choice-1]
}

function Get-RuntimeLinks([string]$Base) {
    $agility = Join-Path $Base 'D3D12'
    $core = Join-Path $agility 'D3D12Core.dll'
    if (-not (Test-Path -LiteralPath $core -PathType Leaf)) {
        throw "Required DirectX runtime missing: $core. Check the VODKA core location in VODKA Launcher."
    }
    $links = [ordered]@{ D3D12 = $agility }
    $markers = @{
        streamline = @('sl.interposer.dll')
        dlss = @('nvngx_dlss.dll','nvngx_dlssg.dll','nvngx_dlssnr.dll')
        fsr = @('amd_fidelityfx_loader_dx12.dll')
        xess = @('libxess.dll','libxess_fg.dll')
    }
    foreach ($name in @('streamline','dlss','dlss-int8','dlss-nr-compat','mfg','fsr','xess')) {
        $source = Join-Path $Base $name
        if ($markers.ContainsKey($name) -and $config.paths.gameDir -and
            -not @($markers[$name] | Where-Object { Test-Path -LiteralPath (Join-Path $source $_) -PathType Leaf }).Count) {
            $fallback = Join-Path $config.paths.gameDir "bin\$name"
            if (@($markers[$name] | Where-Object { Test-Path -LiteralPath (Join-Path $fallback $_) -PathType Leaf }).Count) {
                $source = $fallback
            }
        }
        if (Test-Path -LiteralPath $source -PathType Container) {
            $links[$name] = $source
            Write-Host "Runtime found: $name ($source)" -ForegroundColor DarkCyan
        } else {
            Write-Host "Optional runtime not found: $source" -ForegroundColor DarkYellow
        }
    }
    if ($links.Contains('streamline')) {
        foreach ($file in @('sl.interposer.dll','sl.common.dll','sl.dlss_g.dll','sl.reflex.dll','sl.pcl.dll','nvngx_dlssg.dll')) {
            if (-not (Test-Path -LiteralPath (Join-Path $links['streamline'] $file) -PathType Leaf)) {
                Write-Warning "Frame Generation may be unavailable: Streamline is missing $file in $($links['streamline'])."
            }
        }
    }
    return $links
}
function Get-InstallPath([string]$Base) {
    $parent = Split-Path -Parent $Base
    if (-not $parent) { $parent = $Base }
    $current = Join-Path $parent $InstallName
    $legacy = Join-Path $parent $LegacyInstallName
    if (-not (Test-Path -LiteralPath $current) -and
        (Test-Path -LiteralPath (Join-Path $legacy $LegacyManifestName) -PathType Leaf)) {
        return $legacy
    }
    if (-not (Test-Path -LiteralPath $current)) {
        foreach ($folder in @($legacy,(Join-Path $Base $LegacyInstallName))) {
            if (Test-Path -LiteralPath (Join-Path $folder $ManifestName) -PathType Leaf) {
                return $folder
            }
            if ($Action -in @('Repair','Update') -and (Test-StandaloneCoop $folder)) {
                return $folder
            }
        }
    }
    return $current
}
function Test-StandaloneCoop([string]$Install) {
    foreach ($file in @('vodka-coop.exe','Play-Coop-0.9.2.cmd','runtime\shvi\shvi_core.dll','runtime\shvi\plugins\story_probe.asi')) {
        if (-not (Test-Path -LiteralPath (Join-Path $Install $file) -PathType Leaf)) { return $false }
    }
    return $true
}
function Copy-CoopPayload([string]$Install) {
    New-Item -ItemType Directory -Force -Path $Install | Out-Null
    Get-ChildItem -LiteralPath $PayloadRoot -Force | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $Install -Recurse -Force }
}
function Ensure-RuntimeLink([string]$Install,[string]$Source,[string]$Name) {
    $target=Join-Path $Install $Name
    $item=Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue
    if ($item) {
        if ($item.LinkType -eq 'Junction') {
            if (@($item.Target) -contains $Source) { return }
            [IO.Directory]::Delete($item.FullName)
        } elseif ($item.PSIsContainer -and -not ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            Write-Host "Keeping existing local runtime: $target" -ForegroundColor DarkCyan
            return
        } else {
            throw "Cannot link '$Name': unexpected item at $target."
        }
    }
    New-Item -ItemType Junction -Path $target -Target $Source | Out-Null
}
function Install-RuntimeLinks([string]$Install,$Links) {
    foreach($name in $Links.Keys) { Ensure-RuntimeLink $Install $Links[$name] $name }
}
function Write-Manifest([string]$Install,[string]$Base) {
    [ordered]@{marker=$InstallName;install=$Install;vodkaBase=$Base;installedUtc=[DateTime]::UtcNow.ToString('o')} |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $Install $ManifestName) -Encoding UTF8
}
function Read-Manifest([string]$Install) {
    $path=Join-Path $Install $ManifestName
    $marker=$InstallName
    if (-not (Test-Path -LiteralPath $path -PathType Leaf) -and (Split-Path -Leaf $Install) -eq $LegacyInstallName) {
        $path=Join-Path $Install $LegacyManifestName
        $marker=$LegacyInstallName
    }
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Co-op manifest not found: $path" }
    $m=Get-Content -Raw -LiteralPath $path | ConvertFrom-Json
    if ($m.marker -ne $marker -or $m.install -ne $Install -or $m.vodkaBase -ne $base) { throw 'The folder is not a managed installation for the selected VODKA core.' }
    $m
}

try {
    $base=Select-VodkaBase
    $install=Get-InstallPath $base
    $existing=Get-Item -LiteralPath $install -Force -ErrorAction SilentlyContinue
    if ($existing -and (-not $existing.PSIsContainer -or ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint))) {
        throw "Unsafe co-op destination: $install"
    }
    if ($Action -eq 'Install') {
        if ($existing) { Read-Manifest $install | Out-Null }
        $links=Get-RuntimeLinks $base
        Copy-CoopPayload $install; Write-Manifest $install $base; Install-RuntimeLinks $install $links
        Write-Host "Installed to $install" -ForegroundColor Green
    } elseif ($Action -eq 'Uninstall') {
        if (-not (Test-Path -LiteralPath $install)) { throw "Co-op installation not found: $install" }
        Read-Manifest $install | Out-Null
        $answer=Read-Host "Remove '$install' and its contents? (Y/N)"
        if($answer -match '^(y|yes)$'){
            foreach ($junction in (Get-ChildItem -LiteralPath $install -Directory -Force | Where-Object LinkType -eq 'Junction')) {
                [IO.Directory]::Delete($junction.FullName)
            }
            Remove-Item -LiteralPath $install -Recurse -Force
            Write-Host 'Removed co-op.' -ForegroundColor Green
        }
    } else {
        if (-not (Test-Path -LiteralPath $install)) { throw "Co-op installation not found: $install" }
        if ((Test-Path -LiteralPath (Join-Path $install $ManifestName)) -or
            (Test-Path -LiteralPath (Join-Path $install $LegacyManifestName))) {
            Read-Manifest $install | Out-Null
        } elseif ((Split-Path -Leaf $install) -eq $LegacyInstallName -and (Test-StandaloneCoop $install)) {
            Write-Host "Updating standalone co-op installation: $install" -ForegroundColor Cyan
        } else {
            throw "Co-op installation manifest not found: $install"
        }
        $links=Get-RuntimeLinks $base
        Copy-CoopPayload $install; Install-RuntimeLinks $install $links; Write-Manifest $install $base
        Write-Host "$Action completed at $install" -ForegroundColor Green
    }
} catch { Write-Host $_.Exception.Message -ForegroundColor Red; exit 1 }
