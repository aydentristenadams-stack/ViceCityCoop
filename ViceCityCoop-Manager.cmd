@echo off
setlocal EnableExtensions
title ViceCityCoop v1.8
color 0D
set "COOP_DIAGNOSTIC_BASE="
if /I "%~1"=="--diagnose" set "COOP_DIAGNOSTIC_BASE=%~2"
if /I "%~1"=="--list" (set "COOP_MANAGER_ACTION=List" & goto :run)
if /I "%~1"=="--diagnose" (set "COOP_MANAGER_ACTION=Diagnose" & goto :run)

:menu
cls
echo.
echo   +----------------------------------------------------------+
echo   ^|        V I C E   C I T Y   C O - O P                     ^|
echo   ^|        VODKA + VODKA Continued                            ^|
echo   +----------------------------------------------------------+
echo.
echo   [P] Open the built-in launcher
echo   [S] Select default installation
echo   [1] Install ViceCityCoop
echo   [2] Repair installation
echo   [3] Update installation
echo   [4] Uninstall ViceCityCoop
echo   [5] Diagnostics
echo   [6] Exit
echo.
choice /C 123456PS /N /M "  Choose an option: "
if errorlevel 255 goto :done
if errorlevel 8 (set "COOP_MANAGER_ACTION=Select" & goto :run)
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
if /I "%~1"=="--list" exit /b %COOP_MANAGER_EXIT%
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
    [Parameter(Mandatory=$true)][ValidateSet('Play','Install','Repair','Update','Uninstall','Diagnose','List','Select')][string]$Action,
    [Parameter(Mandatory=$true)][string]$PackageRoot,
    [switch]$OfferPlay
)
$ErrorActionPreference = 'Stop'
$PayloadRoot = Join-Path $PackageRoot 'payload'
$ManifestName = '.vicecitycoop-manifest.json'
$InstallName = 'ViceCityCoop-v0.9.2'
$LegacyManifestName = '.4playerscoop-manifest.json'
$LegacyInstallName = '4PlayersCoop-v0.9.2'
$PackageBuild = 'v1.8'
$ReleaseFiles = @(
    'Play-ViceCityCoop.cmd',
    'vodka-coop.exe',
    'ViceCityCoopRunner.exe',
    'runtime\Launch-Profile.ps1',
    'runtime\shvi\coop.ini',
    'runtime\shvi\shvi_core.dll',
    'runtime\shvi\natives\1794606036.json',
    'runtime\shvi\plugins\story_probe.asi'
)
$ContinuedFingerprint = 'AC3D36B67A41988170AFA00452B36C09BADC64D01A2BB0816CD497492B492C01'
$LegacyFingerprint = '286FD48DE30C2EE1638CFD88CF37002E3E44A0B69317090CFB2F46845283426D'
$LegacyPackageMarker = $InstallName
$ContinuedPackageMarker = 'ViceCityCoop-Continued'
$InPlaceMarker = 'ViceCityCoop-InPlace'
$HostFile = 'ViceCityCoop.exe'
$RunnerFile = 'ViceCityCoopRunner.exe'
$PreferencePath = Join-Path $env:LOCALAPPDATA 'ViceCityCoop\manager-target.txt'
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
        if ((Split-Path -Leaf $Path) -notin @('vodka-continued.exe','vodka.exe','larp.exe','ViceCityCoopRunner.exe')) { return }
        $Path = Split-Path -Parent $Path
    }
    if (-not (Test-Path -LiteralPath $Path -PathType Container -ErrorAction SilentlyContinue)) { return }
    foreach ($exe in @('vodka-continued.exe','vodka.exe','larp.exe')) {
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
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $queue = [Collections.Generic.Queue[string]]::new()
    foreach ($root in $roots) {
        if ([IO.Directory]::Exists($root) -and $seen.Add($root)) { $queue.Enqueue($root) }
    }
    for ($depth = 0; $depth -le 4; $depth++) {
        $count = $queue.Count
        for ($index = 0; $index -lt $count; $index++) {
            $directory = $queue.Dequeue()
            if ([IO.Directory]::Exists([IO.Path]::Combine($directory, 'D3D12'))) {
                $match = Resolve-VodkaBase $directory
                if ($match) { $found.Add($match); continue }
            }
            if ($depth -eq 4) { continue }
            try {
                foreach ($child in [IO.Directory]::EnumerateDirectories($directory)) {
                    if ([IO.File]::GetAttributes($child) -band [IO.FileAttributes]::ReparsePoint) { continue }
                    if ($seen.Add($child)) { $queue.Enqueue($child) }
                }
            } catch [UnauthorizedAccessException] { continue } catch [IO.IOException] { continue }
        }
    }
    $found | Sort-Object -Unique
}

function Get-ExecutableFingerprint([string]$Path) {
    $stream = [IO.File]::OpenRead($Path)
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-', '') }
    finally { $algorithm.Dispose(); $stream.Dispose() }
}

function Get-RememberedBase {
    if (Test-Path -LiteralPath $PreferencePath -PathType Leaf) {
        try { Resolve-VodkaBase (Get-Content -LiteralPath $PreferencePath -Raw -Encoding UTF8) }
        catch { Write-Warning 'Unable to read the default co-op installation. Select it again.' }
    }
}

function Remember-Base([string]$Base) {
    try {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $PreferencePath) | Out-Null
        $temporary = "$PreferencePath.$([guid]::NewGuid()).tmp"
        try {
            [IO.File]::WriteAllText($temporary, $Base)
            if ([IO.File]::Exists($PreferencePath)) {
                [IO.File]::Replace($temporary, $PreferencePath, "$temporary.bak")
            } else {
                [IO.File]::Move($temporary, $PreferencePath)
            }
        } finally {
            if ([IO.File]::Exists($temporary)) { [IO.File]::Delete($temporary) }
            if ([IO.File]::Exists("$temporary.bak")) { [IO.File]::Delete("$temporary.bak") }
        }
        Write-Host "Default installation: $Base" -ForegroundColor Cyan
    } catch {
        Write-Warning "Could not save the default installation. $($_.Exception.Message)"
    }
}

function Get-ContinuedRuntimeIssue([string]$Base,[string]$CoreHash) {
    foreach ($file in @('SDL3.dll','D3D12\D3D12Core.dll')) {
        if (-not (Test-Path -LiteralPath (Join-Path $Base $file) -PathType Leaf)) { return "Missing $file" }
    }
    if (-not (Test-Path -LiteralPath (Join-Path $Base 'shader-replace') -PathType Container)) {
        return 'Missing shader-replace'
    }
    if ($CoreHash -eq $ContinuedFingerprint) { return }
    $reference = Join-Path $PackageRoot 'continued\runtime-reference.json'
    if (-not (Test-Path -LiteralPath $reference -PathType Leaf)) { return 'Missing runtime reference in package' }
    try {
        $entries = @(Get-Content -LiteralPath $reference -Raw -Encoding UTF8 | ConvertFrom-Json)
        if (-not $entries.Count) { return 'Empty runtime reference in package' }
        foreach ($entry in $entries) {
            $file = Join-Path $Base $entry.path
            if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return "Missing $($entry.path)" }
            if ((Get-ExecutableFingerprint $file) -ne $entry.sha256) { return "Different $($entry.path)" }
        }
    } catch {
        return 'Could not verify the required runtime files'
    }
}

function Describe-VodkaBase([string]$Base) {
    $continued = Test-Path -LiteralPath (Join-Path $Base 'vodka-continued.exe') -PathType Leaf
    $name = if ($continued) { 'VODKA Continued' } else { 'VODKA' }
    $exe = if ($continued) { 'vodka-continued.exe' } elseif (Test-Path -LiteralPath (Join-Path $Base 'vodka.exe') -PathType Leaf) { 'vodka.exe' } else { 'larp.exe' }
    $path = Join-Path $Base $exe
    $version = (Get-Item -LiteralPath $path).VersionInfo.ProductVersion
    $hash = (Get-ExecutableFingerprint $path)
    $compatibility = 'Unverified'
    if ($continued) {
        $issue = Get-ContinuedRuntimeIssue $Base $hash
        if ($issue) {
            $compatibility = "Unsupported build ($issue)"
        } elseif ($hash -eq $ContinuedFingerprint) {
            $version = '1.1.3'
            $compatibility = 'Test build available'
        } else {
            $compatibility = 'Runtime files match the reference'
        }
    } elseif ($hash -eq $LegacyFingerprint) {
        $version = '0.9.2'
        $compatibility = 'Supported'
    }
    if (-not $version) { $version = 'version unknown' }
    if (-not (Test-Path -LiteralPath (Join-Path $Base 'D3D12\D3D12Core.dll') -PathType Leaf)) {
        $compatibility += ', DirectX runtime missing'
    }

    $install = Get-InstallPath $Base
    $item = Get-Item -LiteralPath $install -Force -ErrorAction SilentlyContinue
    $ready = $false
    $status = 'Co-op not installed'
    if (-not $item -and (Test-Path -LiteralPath (Get-PreviousInstallPath $Base) -PathType Container)) {
        $status = 'Older separate copy found. Choose Update.'
    }
    if ($item) {
        $status = 'Co-op needs repair or belongs to another loader folder'
        if ($item.PSIsContainer -and -not ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            try {
                $manifest = Read-Manifest $install $Base
                Assert-CoopHost $Base $manifest
                $missing = @(@('Play-ViceCityCoop.cmd','runtime\shvi\shvi_core.dll','runtime\shvi\plugins\story_probe.asi') |
                    Where-Object { -not (Test-Path -LiteralPath (Join-Path $install $_) -PathType Leaf) })
                if (-not $missing.Count) {
                    $runner = Join-Path $Base $RunnerFile
                    $status = if ($manifest.build -ne 'v1.8' -or -not (Test-Path -LiteralPath $runner -PathType Leaf)) {
                        'Co-op installed. Update to enable built-in Play'
                    } else { 'Co-op installed' }
                    if ($manifest.build) { $status += " ($($manifest.build))" }
                    $ready = $true
                }
            } catch { }
        }
    }
    [pscustomobject]@{ Base=$Base; Label="$name $version"; Compatibility=$compatibility; Status=$status
        CanPlay=($ready -and $compatibility -notlike 'Unsupported*' -and $compatibility -notlike '*missing') }
}

function Select-VodkaBase {
    if ($Action -eq 'Diagnose' -and $env:COOP_DIAGNOSTIC_BASE) {
        $requested = Resolve-VodkaBase $env:COOP_DIAGNOSTIC_BASE
        if (-not $requested) { throw 'The requested diagnostic installation could not be located.' }
        return $requested
    }
    $saved = Get-RememberedBase
    if ($Action -eq 'Play' -and $saved -and (Describe-VodkaBase $saved).CanPlay) {
        Write-Host "Using default installation: $saved" -ForegroundColor Cyan
        return $saved
    }
    $configured = Resolve-VodkaBase ([string]$config.paths.larpExe)
    $candidates = @(@($saved; $configured; Get-VodkaCandidates) | Where-Object { $_ } | Sort-Object -Unique)
    $defaultIndex = 0
    for ($i=0; $i -lt $candidates.Count; $i++) {
        $details = Describe-VodkaBase $candidates[$i]
        $defaultLabel = ''
        if ($details.Base -eq $saved) {
            $defaultIndex = $i + 1
            $defaultLabel = ' [default]'
        }
        Write-Host "[$($i+1)] $($details.Label)$defaultLabel | $($details.Compatibility) | $($details.Status)"
        Write-Host "    $($details.Base)"
    }
    if ($Action -eq 'List') { return }
    $prompt = 'Choose a number, or M to enter a folder'
    if ($defaultIndex) { $prompt += " [Enter = $defaultIndex]" }
    $answer = if ($candidates.Count) { (Read-Host $prompt).Trim() } else { 'M' }
    if ($answer -eq 'M') {
        $manual = Read-Host 'Paste the VODKA installation folder or executable path'
        $base = Resolve-VodkaBase $manual
        if (-not $base) { throw "No VODKA executable found at '$manual'." }
        return $base
    }
    if (-not $answer -and $defaultIndex) { return $candidates[$defaultIndex-1] }
    $choice = 0
    if (-not [int]::TryParse($answer, [ref]$choice) -or $choice -lt 1 -or $choice -gt $candidates.Count) {
        throw 'Enter one of the installation numbers.'
    }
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
    Join-Path $Base 'ViceCityCoop'
}
function Get-PreviousInstallPath([string]$Base) {
    if (Test-Path -LiteralPath (Join-Path $Base 'vodka-continued.exe') -PathType Leaf) {
        return Join-Path (Split-Path -Parent $Base) ("ViceCityCoop-" + (Split-Path -Leaf $Base) + "-Continued")
    }
    $parent = Split-Path -Parent $Base
    if (-not $parent) { $parent = $Base }
    $current = Join-Path $parent $LegacyPackageMarker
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
            if (Test-StandaloneCoop $folder) {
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
function Get-PayloadFile([string]$File) {
    if ($continued) {
        if ($File -in @('Play-ViceCityCoop.cmd','vodka-continued-coop.exe')) {
            return Join-Path (Join-Path $PackageRoot 'continued') $File
        }
        if ($File -eq 'shader-replace') { return Join-Path $base $File }
    }
    return Join-Path $PayloadRoot $File
}
function Get-MissingPayload {
    foreach ($file in $ReleaseFiles) {
        $path = Get-PayloadFile $file
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { $path }
    }
    $shaders = Get-PayloadFile 'shader-replace'
    if (-not (Test-Path -LiteralPath $shaders -PathType Container)) {
        $shaders
    }
}
function Copy-CoopPayload([string]$Install,[string]$Base) {
    # Copy release files only so package diagnostics never overwrite installed logs.
    foreach ($file in $ReleaseFiles) {
        if ($file -eq $RunnerFile) {
            $target = Join-Path $Base $RunnerFile
        } elseif ($file -in @('vodka-coop.exe','vodka-continued-coop.exe')) {
            $target = Join-Path $Base $HostFile
        } else {
            $target = Join-Path $Install $file
        }
        if ($file -eq 'runtime\shvi\coop.ini' -and (Test-Path -LiteralPath $target -PathType Leaf)) { continue }
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
        Copy-Item -LiteralPath (Get-PayloadFile $file) -Destination $target -Force
    }
    $shaderSource = Get-PayloadFile 'shader-replace'
    $shaderFolder = Join-Path $Install 'shader-replace-coop'
    if ((Get-Item -LiteralPath $shaderSource -Force).Attributes -band [IO.FileAttributes]::ReparsePoint -or
        @(Get-ChildItem -LiteralPath $shaderSource -Force -Recurse -Attributes ReparsePoint).Count) {
        throw "Shader source contains links: $shaderSource"
    }
    $next = Join-Path $Install ("shaders-" + [guid]::NewGuid().ToString('N'))
    Copy-Item -LiteralPath $shaderSource -Destination $next -Recurse
    if (Test-Path -LiteralPath $shaderFolder) {
        $previous = "$next.previous"
        [IO.Directory]::Move($shaderFolder, $previous)
        try { [IO.Directory]::Move($next, $shaderFolder) }
        catch { [IO.Directory]::Move($previous, $shaderFolder); throw }
        Remove-Item -LiteralPath $previous -Recurse -Force
    } else {
        [IO.Directory]::Move($next, $shaderFolder)
    }
}
function Assert-LocalTarget([string]$Root,[string]$RelativePath) {
    $target = $Root
    foreach ($component in ($RelativePath -split '[\\/]')) {
        $target = Join-Path $target $component
        $item = Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue
        if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Move the link out of the co-op installation before continuing: $target"
        }
    }
}
function Write-Manifest([string]$Install,[string]$Base,$RuntimePaths) {
    $hostPath = Join-Path $Base $HostFile
    [ordered]@{marker=$InPlaceMarker;install=$Install;vodkaBase=$Base;build=$PackageBuild
        hostSha256=(Get-ExecutableFingerprint $hostPath);runtimePaths=$RuntimePaths} |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $Install $ManifestName) -Encoding UTF8
}
function Read-Manifest([string]$Install,[string]$Base) {
    Assert-LocalTarget $Install $ManifestName
    $path = Join-Path $Install $ManifestName
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing co-op manifest: $path" }
    $manifest = Get-Content -Raw -LiteralPath $path | ConvertFrom-Json
    if ($manifest.marker -ne $InPlaceMarker -or $manifest.install -ne $Install -or $manifest.vodkaBase -ne $Base) {
        throw 'The co-op manifest belongs to a different installation.'
    }
    $manifest
}
function Assert-CoopHost([string]$Base,$Manifest,[switch]$AllowMissing) {
    Assert-LocalTarget $Base $HostFile
    $path = Join-Path $Base $HostFile
    if (-not (Test-Path -LiteralPath $path) -and $AllowMissing) { return }
    if (-not $Manifest -or -not (Test-Path -LiteralPath $path -PathType Leaf) -or
        (Get-ExecutableFingerprint $path) -ne $Manifest.hostSha256) {
        throw "Co-op executable missing or unexpectedly changed: $path"
    }
}

function Get-BuiltInLauncher([string]$Base) {
    $names = if (Test-Path -LiteralPath (Join-Path $Base 'vodka-continued.exe') -PathType Leaf) {
        @('vodka-continued-launcher.exe')
    } else { @('vodka-launcher.exe','larp-launcher.exe') }
    foreach ($name in $names) {
        $exe = Join-Path $Base $name
        if (Test-Path -LiteralPath $exe -PathType Leaf) { return $exe }
    }
    throw 'The selected folder is missing the built-in VODKA launcher.'
}

function Get-RunnerConfig([string]$Base) {
    $portable = Join-Path $Base 'launcher-config.json'
    $legacy = 'F:\UserData\larp-launcher\launcher-config.json'
    if ((Test-Path -LiteralPath $portable -PathType Leaf) -or
        (Test-Path -LiteralPath (Join-Path $Base 'vodka-portable.txt') -PathType Leaf)) { return $portable }
    if (Test-Path -LiteralPath $legacy -PathType Leaf) { return $legacy }
    return $configPath
}

function Write-RunnerJson([string]$Path,$Value) {
    $tmp = "$Path.$([guid]::NewGuid().ToString('N')).tmp"
    try {
        [IO.File]::WriteAllText($tmp, ($Value | ConvertTo-Json -Depth 100))
        if ([IO.File]::Exists($Path)) { [IO.File]::Replace($tmp,$Path,"$tmp.bak") }
        else { [IO.File]::Move($tmp,$Path) }
    } finally {
        foreach ($item in @($tmp,"$tmp.bak")) {
            if ([IO.File]::Exists($item)) { [IO.File]::Delete($item) }
        }
    }
}

function Get-RunnerSetup([string]$Install,[string]$Base) {
    Get-BuiltInLauncher $Base | Out-Null
    $configFile = Get-RunnerConfig $Base
    if (-not (Test-Path -LiteralPath $configFile -PathType Leaf)) {
        throw 'Open the built-in launcher and finish configuring the game folder, then close it and run Install again.'
    }
    if ((Get-Item -LiteralPath $configFile -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw 'The launcher configuration is a link. Select a regular launcher configuration.'
    }
    $settings = Get-Content -LiteralPath $configFile -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not $settings.paths -or -not $settings.paths.gameDir) {
        throw 'Set the game folder in the built-in launcher first.'
    }
    $runner = Join-Path $Base $RunnerFile
    $original = [string]$settings.paths.larpExe
    $renderer = [string]$settings.launch.renderer
    $recordPath = Join-Path $Install 'runner-install.json'
    $previous = if (Test-Path -LiteralPath $recordPath -PathType Leaf) {
        Get-Content -LiteralPath $recordPath -Raw -Encoding UTF8 | ConvertFrom-Json
    }
    if ($previous -and $previous.config -eq $configFile -and $original -eq $runner) {
        $original = [string]$previous.originalRunner
        if ($renderer -eq 'normal' -and $previous.originalRenderer -eq 'native') { $renderer = 'native' }
    } elseif ($original -eq $runner) {
        throw 'The launcher already points to co-op but the original runner record is missing. Re-select the stock runner in VODKA and run Repair.'
    } elseif ($original -and (Resolve-VodkaBase $original) -ne $Base) {
        throw 'This profile points to another runner. Select this loader in its launcher settings, close the launcher, then run Update.'
    }
    [pscustomobject]@{config=$configFile;settings=$settings;originalRunner=$original;originalRenderer=$renderer;previous=$previous}
}

function Assert-InstalledRunner([string]$Base,$Record) {
    Assert-LocalTarget $Base $RunnerFile
    $path = Join-Path $Base $RunnerFile
    if (Test-Path -LiteralPath $path) {
        $expected = if ($Record) { $Record.runnerSha256 } else { $null }
        if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or
            ((Get-ExecutableFingerprint $path) -notin @($expected,(Get-ExecutableFingerprint (Join-Path $PayloadRoot $RunnerFile))))) {
            throw "The co-op runner is unexpectedly changed or belongs to another installation: $path"
        }
    }
}

function Enable-BuiltInPlay([string]$Install,[string]$Base,$Setup) {
    $runner = Join-Path $Base $RunnerFile
    $configFile = $Setup.config
    $settings = $Setup.settings
    $record = [ordered]@{config=$configFile;originalRunner=$Setup.originalRunner
        originalRenderer=$Setup.originalRenderer;runnerSha256=(Get-ExecutableFingerprint $runner)}
    Write-RunnerJson (Join-Path $Install 'runner-install.json') $record
    $settings.paths | Add-Member NoteProperty larpExe $runner -Force
    if ($settings.launch.renderer -eq 'native') {
        $settings.launch.renderer = 'normal'
        Write-Host 'Co-op uses the standard renderer. Uninstall can restore the experimental renderer.'
    }
    Write-RunnerJson $configFile $settings
}

function Restore-BuiltInPlay([string]$Install,[string]$Base) {
    $path = Join-Path $Install 'runner-install.json'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        if (Test-Path -LiteralPath (Join-Path $Base $RunnerFile)) { throw 'Missing runner record. Choose Repair before uninstalling.' }
        return
    }
    $record = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
    Assert-InstalledRunner $Base $record
    $allowed = @((Join-Path $Base 'launcher-config.json'),$configPath,'F:\UserData\larp-launcher\launcher-config.json')
    if ($record.config -notin $allowed) { throw 'The co-op runner record points to an unexpected configuration.' }
    if (Test-Path -LiteralPath $record.config -PathType Leaf) {
        $settings = Get-Content -LiteralPath $record.config -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($settings.paths.larpExe -eq (Join-Path $Base $RunnerFile)) {
            $settings.paths.larpExe = [string]$record.originalRunner
            if ($record.originalRenderer -eq 'native' -and $settings.launch.renderer -eq 'normal') { $settings.launch.renderer = 'native' }
            Write-RunnerJson $record.config $settings
        }
    }
    [IO.File]::Delete((Join-Path $Base $RunnerFile))
}

function Invoke-InstalledCoop([string]$Install) {
    $base = Split-Path -Parent $Install
    $selectedConfig = Get-RunnerConfig $base
    $settings = Get-Content -LiteralPath $selectedConfig -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($settings.paths.larpExe -ne (Join-Path $base $RunnerFile)) {
        throw 'The built-in launcher is not set to use co-op. Choose Update or Repair.'
    }
    Start-Process -FilePath (Get-BuiltInLauncher $base) -WorkingDirectory $base
    return 0
}

try {
    $base=Select-VodkaBase
    if ($Action -eq 'List') { exit 0 }
    if ($Action -eq 'Select') {
        if (-not (Describe-VodkaBase $base).CanPlay) {
            throw 'Choose an installed, compatible co-op copy. Use Install or Repair to prepare it first.'
        }
        Remember-Base $base
        exit 0
    }
    $continued=Test-Path -LiteralPath (Join-Path $base 'vodka-continued.exe') -PathType Leaf
    if ($continued) {
        $InstallName=$ContinuedPackageMarker
        $PackageBuild='v1.8'
        $ReleaseFiles=@($ReleaseFiles | Where-Object { $_ -ne 'vodka-coop.exe' }) + @('vodka-continued-coop.exe')
        $portableConfig=Join-Path $base 'launcher-config.json'
        if (Test-Path -LiteralPath $portableConfig -PathType Leaf) {
            $config=Get-Content -LiteralPath $portableConfig -Raw -Encoding UTF8 | ConvertFrom-Json
        }
        if ($Action -in @('Install','Update','Repair','Play')) {
            $coreHash = Get-ExecutableFingerprint (Join-Path $base 'vodka-continued.exe')
            $issue = Get-ContinuedRuntimeIssue $base $coreHash
            if ($issue) { throw "Continued runtime check failed. $issue." }
        }
    }
    Write-Host "ViceCityCoop package: $PackageBuild" -ForegroundColor Cyan
    $missing = if ($Action -notin @('Play','Uninstall')) { @(Get-MissingPayload) }
    if ($missing) {
        $message = "Package files are missing. Extract the entire ZIP and keep its folder structure.`n  " + ($missing -join "`n  ")
        if ($Action -ne 'Diagnose') { throw $message }
        Write-Warning $message
    }
    $install=Get-InstallPath $base
    Write-Host "Co-op destination: $install"
    $existing=Get-Item -LiteralPath $install -Force -ErrorAction SilentlyContinue
    if ($existing -and (-not $existing.PSIsContainer -or ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint))) {
        throw "Unsafe co-op destination: $install"
    }
    if ($existing -and @(Get-ChildItem -LiteralPath $install -Force -Recurse -Attributes ReparsePoint).Count) {
        throw "The co-op folder contains links. Move them out before continuing: $install"
    }
    if ($Action -in @('Install','Update','Repair','Uninstall') -and
        (Get-Process -Name 'ViceCityCoop','ViceCityCoopRunner','vodka-coop','vodka-continued-coop','vodka','larp','vodka-continued','vodka-launcher','vodka-continued-launcher','larp-launcher' -ErrorAction SilentlyContinue)) {
        throw 'Close VODKA and the game before changing the installation.'
    }
    if ($Action -eq 'Play') {
        if (-not $existing) { throw "Co-op is not installed in $base. Choose Install or Update." }
        Assert-CoopHost $base (Read-Manifest $install $base)
        if ((Describe-VodkaBase $base).CanPlay -and (Get-RememberedBase) -ne $base) { Remember-Base $base }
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
        Assert-CoopHost $base (Read-Manifest $install $base) -AllowMissing
        $answer = Read-Host "Remove the co-op executable and '$install'? (Y/N)"
        if ($answer -match '^(y|yes)$') {
            Restore-BuiltInPlay $install $base
            [IO.File]::Delete((Join-Path $base $HostFile))
            Remove-Item -LiteralPath $install -Recurse -Force
            if ((Get-RememberedBase) -eq $base) { [IO.File]::Delete($PreferencePath) }
            Write-Host 'Removed co-op.' -ForegroundColor Green
        }
    } else {
        $manifest = $null
        if ($existing) {
            if ($Action -in @('Repair','Update') -and -not (Test-Path -LiteralPath (Join-Path $install $ManifestName))) {
                $payloadHost = if ($continued) { 'vodka-continued-coop.exe' } else { 'vodka-coop.exe' }
                $rootHost = Join-Path $base $HostFile
                Assert-LocalTarget $base $HostFile
                if (-not (Test-Path -LiteralPath $rootHost -PathType Leaf) -or
                    (Get-ExecutableFingerprint $rootHost) -ne (Get-ExecutableFingerprint (Get-PayloadFile $payloadHost)) -or
                    -not (Test-Path -LiteralPath (Join-Path $install 'runtime\shvi\shvi_core.dll') -PathType Leaf)) {
                    throw 'Missing co-op manifest. Could not verify that these files belong to ViceCityCoop.'
                }
                $manifest = @{hostSha256=(Get-ExecutableFingerprint $rootHost)}
                Write-Host 'Restoring the missing co-op manifest.' -ForegroundColor Cyan
            } else {
                $manifest = Read-Manifest $install $base
            }
        } else {
            $previous = Get-PreviousInstallPath $base
            if ($Action -ne 'Install' -and -not (Test-Path -LiteralPath $previous -PathType Container)) {
                throw 'Co-op installation not found. Choose Install.'
            }
            if (Test-Path -LiteralPath $previous -PathType Container) {
                Write-Host "The older separate copy stays at $previous."
            }
        }
        Assert-CoopHost $base $manifest -AllowMissing
        $setup = Get-RunnerSetup $install $base
        Assert-InstalledRunner $base $setup.previous
        $links = Get-RuntimeLinks $base
        if ($continued -and -not (Test-Path -LiteralPath (Join-Path $base 'SDL3.dll') -PathType Leaf)) {
            throw 'The selected Continued folder is missing SDL3.dll.'
        }
        foreach ($target in $ReleaseFiles + @('shader-replace-coop','runtime')) { Assert-LocalTarget $install $target }
        Copy-CoopPayload $install $base
        Write-Manifest $install $base $links
        Enable-BuiltInPlay $install $base $setup
        Remember-Base $base
        Write-Host "$Action completed at $install" -ForegroundColor Green
        if ($OfferPlay) {
            choice.exe /C PM /N /M '[P] Open launcher   [M] Main menu'
            if ($LASTEXITCODE -eq 1) {
                try {
                    $launchExit = Invoke-InstalledCoop $install
                    if ($launchExit) { Write-Warning "The launcher returned exit code $launchExit." }
                } catch {
                    Write-Warning "Could not start co-op: $($_.Exception.Message)"
                }
            }
        } else {
            Write-Host 'Open the regular VODKA launcher and press Play. F8 opens the co-op menu.' -ForegroundColor Cyan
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
