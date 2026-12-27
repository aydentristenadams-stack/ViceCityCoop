@echo off
setlocal EnableExtensions
title ViceCityCoop Preview 7 - Manager r2
color 0D
if /I "%~1"=="--diagnose" (set "COOP_MANAGER_ACTION=Diagnose" & goto :run)

:menu
cls
echo.
echo   +----------------------------------------------------------+
echo   ^|        V I C E   C I T Y   C O - O P                     ^|
echo   ^|        VODKA 0.9.2  /  LOCAL MULTIPLAYER                  ^|
echo   +----------------------------------------------------------+
echo.
echo   [P] Play ViceCityCoop
echo   [1] Install ViceCityCoop
echo   [2] Repair installation
echo   [3] Update installation
echo   [4] Uninstall ViceCityCoop
echo   [5] Diagnostics
echo   [6] Exit
echo.
choice /C 123456P /N /M "  Choose an option: "
if errorlevel 255 goto :done
if errorlevel 7 (set "COOP_MANAGER_ACTION=Play" & goto :run)
if errorlevel 6 goto :done
if errorlevel 5 (set "COOP_MANAGER_ACTION=Diagnose" & goto :run)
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
set "COOP_MANAGER_INTERACTIVE="
if "%~1"=="" set "COOP_MANAGER_INTERACTIVE=1"
powershell.exe -NoLogo -NoProfile -Command "$text=Get-Content -Raw -LiteralPath $env:COOP_MANAGER_SELF; $marker='# --- PS_PAYLOAD_BEGIN ---'; $at=$text.LastIndexOf($marker); if($at -lt 0){throw 'Embedded manager payload is missing.'}; $script=[scriptblock]::Create($text.Substring($at+$marker.Length)); & $script -Action $env:COOP_MANAGER_ACTION -PackageRoot $env:COOP_MANAGER_ROOT -OfferPlay:($env:COOP_MANAGER_INTERACTIVE -eq '1' -and -not [Console]::IsInputRedirected)"
set "COOP_MANAGER_EXIT=%errorlevel%"
if /I "%~1"=="--diagnose" exit /b %COOP_MANAGER_EXIT%
if "%COOP_MANAGER_EXIT%"=="0" if "%COOP_MANAGER_ACTION%"=="Install" goto :menu
if "%COOP_MANAGER_EXIT%"=="0" if "%COOP_MANAGER_ACTION%"=="Repair" goto :menu
if "%COOP_MANAGER_EXIT%"=="0" if "%COOP_MANAGER_ACTION%"=="Update" goto :menu
if not "%COOP_MANAGER_EXIT%"=="0" (color 0C & echo. & echo   The operation failed.) else (color 0A & echo. & echo   Operation completed.)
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
    [Parameter(Mandatory=$true)][ValidateSet('Play','Install','Repair','Update','Uninstall','Diagnose')][string]$Action,
    [Parameter(Mandatory=$true)][string]$PackageRoot,
    [switch]$OfferPlay
)
$ErrorActionPreference = 'Stop'
$PayloadRoot = Join-Path $PackageRoot 'payload'
$ManifestName = '.vicecitycoop-manifest.json'
$InstallName = 'ViceCityCoop-v0.9.2'
$LegacyManifestName = '.4playerscoop-manifest.json'
$LegacyInstallName = '4PlayersCoop-v0.9.2'
$PackageBuild = 'Preview 7'
$ReleaseFiles = @(
    'Play-ViceCityCoop.cmd',
    'vodka-coop.exe',
    'runtime\shvi\coop.ini',
    'runtime\shvi\shvi_core.dll',
    'runtime\shvi\natives\1794606036.json',
    'runtime\shvi\plugins\story_probe.asi'
)
$config = $null
$configPath = Join-Path $env:APPDATA 'app.skuza.vodka\launcher-config.json'
if (Test-Path -LiteralPath $configPath -PathType Leaf) {
    try { $config = Get-Content -Raw -Encoding UTF8 -LiteralPath $configPath | ConvertFrom-Json }
    catch { Write-Warning "Unable to read VODKA's launcher settings at $configPath. Checking common folders." }
}

function Resolve-VodkaBase([string]$Path) {
    $Path = $Path.Trim().Trim('"')
    if (-not $Path) { return }
    if (Test-Path -LiteralPath $Path -PathType Leaf -ErrorAction SilentlyContinue) {
        if ((Split-Path -Leaf $Path) -notin @('vodka.exe','larp.exe')) { return }
        $Path = Split-Path -Parent $Path
    }
    if (-not (Test-Path -LiteralPath $Path -PathType Container -ErrorAction SilentlyContinue)) { return }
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
    if ($config.paths.larpExe) {
        Write-Warning "The VODKA core configured in the launcher was not found: $($config.paths.larpExe)"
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
            if ($Action -in @('Repair','Update','Diagnose','Play') -and (Test-StandaloneCoop $folder)) {
                return $folder
            }
        }
    }
    return $current
}
function Test-StandaloneCoop([string]$Install) {
    foreach ($file in @('vodka-coop.exe','runtime\shvi\shvi_core.dll','runtime\shvi\plugins\story_probe.asi')) {
        if (-not (Test-Path -LiteralPath (Join-Path $Install $file) -PathType Leaf)) { return $false }
    }
    return (Test-Path -LiteralPath (Join-Path $Install 'Play-ViceCityCoop.cmd') -PathType Leaf) -or
        (Test-Path -LiteralPath (Join-Path $Install 'Play-Coop-0.9.2.cmd') -PathType Leaf)
}
function Get-MissingPayload {
    foreach ($file in $ReleaseFiles) {
        $path = Join-Path $PayloadRoot $file
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { $path }
    }
    $shaders = Join-Path $PayloadRoot 'shader-replace'
    if (-not (Test-Path -LiteralPath $shaders -PathType Container)) {
        $shaders
    }
}
function Copy-CoopPayload([string]$Install) {
    # Copy release files only so package diagnostics never overwrite installed logs.
    foreach ($file in $ReleaseFiles) {
        $target = Join-Path $Install $file
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
        Copy-Item -LiteralPath (Join-Path $PayloadRoot $file) -Destination $target -Force
    }
    Copy-Item -LiteralPath (Join-Path $PayloadRoot 'shader-replace') -Destination $Install -Recurse -Force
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
    try {
        New-Item -ItemType Junction -Path $target -Target $Source | Out-Null
    } catch {
        throw "Could not link runtime '$Name' from '$Source' to '$target'. $($_.Exception.Message)"
    }
}
function Install-RuntimeLinks([string]$Install,$Links) {
    foreach($name in $Links.Keys) { Ensure-RuntimeLink $Install $Links[$name] $name }
}
function Write-Manifest([string]$Install,[string]$Base) {
    [ordered]@{marker=$InstallName;install=$Install;vodkaBase=$Base;build=$PackageBuild;installedUtc=[DateTime]::UtcNow.ToString('o')} |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $Install $ManifestName) -Encoding UTF8
}
function Read-Manifest([string]$Install,[string]$Base) {
    $path=Join-Path $Install $ManifestName
    $marker=$InstallName
    if (-not (Test-Path -LiteralPath $path -PathType Leaf) -and (Split-Path -Leaf $Install) -eq $LegacyInstallName) {
        $path=Join-Path $Install $LegacyManifestName
        $marker=$LegacyInstallName
    }
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Co-op manifest is missing: $path`nThe manager creates this file during installation. If this is an existing co-op copy, choose Repair. For a fresh install, move the existing destination folder aside and select Install again."
    }
    try { $m=Get-Content -Raw -LiteralPath $path | ConvertFrom-Json }
    catch { throw "Could not read the co-op manifest as JSON: $path. Keep a copy of the folder before reinstalling." }
    if ($m.marker -ne $marker -or $m.install -ne $Install -or $m.vodkaBase -ne $Base) {
        throw "The manifest at $path identifies a different install folder or VODKA core. Selected core: $Base. Check the VODKA Launcher path and whether the co-op folder was moved."
    }
    $m
}

function Invoke-InstalledCoop([string]$Install) {
    $launcher = Join-Path $Install 'Play-ViceCityCoop.cmd'
    if (-not (Test-Path -LiteralPath $launcher -PathType Leaf)) {
        throw "Co-op launcher is missing: $launcher. Choose Repair to restore it."
    }
    Write-Host "Playing ViceCityCoop from $Install" -ForegroundColor Cyan
    Push-Location -LiteralPath $Install
    try {
        & $launcher | Out-Host
        return $LASTEXITCODE
    } finally {
        Pop-Location
    }
}

function Remove-VerifiedLegacyLauncher([string]$Install) {
    $path = Join-Path $Install 'Play-Coop-0.9.2.cmd'
    $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
    if (-not $item) { return }
    if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        Write-Warning "Kept unexpected item at $path."
        return
    }

    try {
        $knownHashes = @(
            'b0e4a05f8031788213a71f74b92e7b0dbc507ee82711fe249356010de3c42a9d',
            'ccfb6ca31cfe34f3414553ab303b530c77df271983b2da7089ae040fbe2875e8'
        )
        $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        $shim = @(
            '@echo off',
            'powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0launch-coop.ps1" %*',
            'exit /b %errorlevel%'
        ) -join "`n"
        $text = (Get-Content -Raw -LiteralPath $path).Replace("`r`n", "`n").TrimEnd()
        if ($hash -notin $knownHashes -and $text -cne $shim) {
            Write-Warning "Kept customized legacy launcher at $path."
            return
        }

        Add-Type -AssemblyName Microsoft.VisualBasic
        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile(
            $path, [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs,
            [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin)
        if (-not (Test-Path -LiteralPath $path)) {
            Write-Host 'Moved the legacy co-op launcher to the Recycle Bin.' -ForegroundColor Cyan
        }
    } catch {
        Write-Warning "Could not recycle the legacy launcher: $($_.Exception.Message)"
    }
}

try {
    Write-Host "ViceCityCoop package: $PackageBuild (VODKA 0.9.2)" -ForegroundColor Cyan
    $missing = if ($Action -notin @('Play','Uninstall')) { @(Get-MissingPayload) }
    if ($missing) {
        $message = "Package files are missing. Extract the entire ZIP and keep its folder structure.`n  " + ($missing -join "`n  ")
        if ($Action -ne 'Diagnose') { throw $message }
        Write-Warning $message
    }
    $base=Select-VodkaBase
    $install=Get-InstallPath $base
    Write-Host "Co-op destination: $install"
    $existing=Get-Item -LiteralPath $install -Force -ErrorAction SilentlyContinue
    if ($existing -and (-not $existing.PSIsContainer -or ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint))) {
        throw "Unsafe co-op destination: $install"
    }
    $hasManifest = (Test-Path -LiteralPath (Join-Path $install $ManifestName)) -or
        (Test-Path -LiteralPath (Join-Path $install $LegacyManifestName))
    if ($Action -eq 'Play') {
        if (-not $existing) {
            throw "Co-op installation not found: $install. Choose Install for this VODKA core."
        }
        if ($hasManifest -or -not (Test-StandaloneCoop $install)) {
            Read-Manifest $install $base | Out-Null
        }
        exit (Invoke-InstalledCoop $install)
    } elseif ($Action -eq 'Diagnose') {
        if (-not $missing.Count) { Write-Host 'Package files found.' }
        if ($existing) {
            try {
                $manifest = Read-Manifest $install $base
                if ($manifest.build) { Write-Host "Installed build: $($manifest.build)" }
                else { Write-Host 'Installed build: unversioned release' }
            } catch {
                Write-Warning $_.Exception.Message
            }
        } else {
            Write-Host 'No co-op installation was found for this core. Choose Install to create one.'
        }
        try { Get-RuntimeLinks $base | Out-Null }
        catch { Write-Warning $_.Exception.Message }
        $launcher = Join-Path $install 'Play-ViceCityCoop.cmd'
        $launcherText = if (Test-Path -LiteralPath $launcher -PathType Leaf) { Get-Content -Raw -LiteralPath $launcher }
        if ($launcherText -and $launcherText.Contains('--diagnose')) {
            & $launcher --diagnose
        } elseif ($existing) {
            Write-Warning "Diagnostic launcher unavailable: $launcher. Choose Repair to refresh the launcher."
        }
    } elseif ($Action -eq 'Uninstall') {
        if (-not $existing) { throw "Co-op installation not found: $install" }
        Read-Manifest $install $base | Out-Null
        $answer=Read-Host "Remove '$install' and its contents? (Y/N)"
        if($answer -match '^(y|yes)$'){
            foreach ($junction in (Get-ChildItem -LiteralPath $install -Directory -Force | Where-Object LinkType -eq 'Junction')) {
                [IO.Directory]::Delete($junction.FullName)
            }
            Remove-Item -LiteralPath $install -Recurse -Force
            Write-Host 'Removed co-op.' -ForegroundColor Green
        }
    } else {
        if (-not $existing -and $Action -ne 'Install') {
            throw "Co-op installation not found: $install. Choose Install or select the VODKA core used for this copy."
        }
        if ($existing) {
            $verifiedStandalone = -not $hasManifest -and $Action -in @('Repair','Update') -and (Test-StandaloneCoop $install) -and
                ((Split-Path -Leaf $install) -eq $LegacyInstallName -or
                    (Get-FileHash -LiteralPath (Join-Path $install 'vodka-coop.exe')).Hash -eq
                    (Get-FileHash -LiteralPath (Join-Path $PayloadRoot 'vodka-coop.exe')).Hash)
            if ($verifiedStandalone) {
                Write-Host "Restoring the missing manifest for standalone co-op at $install." -ForegroundColor Cyan
            } else {
                $manifest = Read-Manifest $install $base
                $installedBuild = if ($manifest.build) { $manifest.build } else { 'unversioned release' }
                Write-Host "Installed build: $installedBuild. Package build: $PackageBuild."
            }
        }
        $links=Get-RuntimeLinks $base
        Copy-CoopPayload $install
        Install-RuntimeLinks $install $links
        Write-Manifest $install $base
        Remove-VerifiedLegacyLauncher $install
        Write-Host "$Action completed at $install" -ForegroundColor Green
        if ($OfferPlay) {
            choice.exe /C PM /N /M '[P] Play now   [M] Main menu'
            if ($LASTEXITCODE -eq 1) {
                try {
                    $launchExit = Invoke-InstalledCoop $install
                    if ($launchExit) { Write-Warning "The launcher returned exit code $launchExit." }
                } catch {
                    Write-Warning "Could not start co-op: $($_.Exception.Message)"
                }
            }
        } else {
            Write-Host "Launch with $(Join-Path $install 'Play-ViceCityCoop.cmd')" -ForegroundColor Cyan
        }
    }
} catch {
    $message = $_.Exception.Message
    Write-Host $message -ForegroundColor Red
    $logPath = Join-Path $PackageRoot 'manager-error.log'
    try {
        @(
            "ViceCityCoop $PackageBuild | $(Get-Date -Format o)",
            "Action: $Action",
            "VODKA core: $base",
            "Co-op destination: $install",
            $message
        ) | Set-Content -LiteralPath $logPath -Encoding UTF8
        Write-Host "Manager error log: $logPath"
    } catch {
        Write-Warning 'Could not write manager-error.log beside the manager.'
    }
    exit 1
}
