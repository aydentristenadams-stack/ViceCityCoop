param([string]$PackageRoot = (Join-Path $PSScriptRoot 'vicecitycoop-stability-preview7-r2-package'))
$ErrorActionPreference = 'Stop'
$package = (Resolve-Path -LiteralPath $PackageRoot).Path
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('ViceCityCoop test ' + [guid]::NewGuid())
$base = Join-Path $testRoot 'Custom VODKA location\Core'
$installed = Join-Path (Split-Path -Parent $base) 'ViceCityCoop-v0.9.2'
$legacyBase = Join-Path $testRoot 'Legacy VODKA location\Core'
$legacyInstall = Join-Path (Split-Path -Parent $legacyBase) '4PlayersCoop-v0.9.2'
$standaloneBase = Join-Path $testRoot 'Standalone VODKA\Core'
$standalone = Join-Path $standaloneBase '4PlayersCoop-v0.9.2'
$game = Join-Path $testRoot 'Mock game'
$savedAppData = $env:APPDATA
$env:APPDATA = Join-Path $testRoot 'App Data'
$config = Join-Path $env:APPDATA 'app.skuza.vodka'
$env:COOP_MANAGER_ROOT = $package + '\'
$env:COOP_MANAGER_SELF = Join-Path $package 'ViceCityCoop-Manager.cmd'

try {
    $fixturePackage = Join-Path $testRoot 'Extracted ZIP'
    New-Item -ItemType Directory -Path $testRoot -Force | Out-Null
    Copy-Item -LiteralPath $package -Destination $fixturePackage -Recurse
    $package = $fixturePackage
    $env:COOP_MANAGER_ROOT = $package + '\'
    $env:COOP_MANAGER_SELF = Join-Path $package 'ViceCityCoop-Manager.cmd'
    $env:COOP_TEST_LAUNCHER = Join-Path $package 'payload\Play-ViceCityCoop.cmd'
    $result = (& cmd.exe /d /c 'echo.|call "%COOP_TEST_LAUNCHER%" 2>&1') -join "`n"
    if (-not $LASTEXITCODE -or $result -notmatch 'This is the extracted payload' -or
        $result -notmatch 'choose Install or Update') {
        throw "The extracted launcher did not direct the user to the installer: $result"
    }
    $packageLogs = Join-Path $package 'payload\runtime\logs'
    New-Item -ItemType Directory -Path $packageLogs -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $packageLogs 'launch.log') -Value 'Extracted package log'
    Write-Host 'PASS: extracted payload refuses to launch and points to the manager.'

    New-Item -ItemType Directory -Path $config, "$base\D3D12", "$game\bin" -Force | Out-Null
    New-Item -ItemType File -Path "$base\vodka.exe", "$base\D3D12\D3D12Core.dll" | Out-Null
    @{paths=@{larpExe="$base\vodka.exe";gameDir=$game}} | ConvertTo-Json |
        Set-Content -LiteralPath (Join-Path $config 'launcher-config.json')

    $wrapper = Get-Content -LiteralPath $env:COOP_MANAGER_SELF | Where-Object { $_ -like 'powershell.exe*' }
    $command = $wrapper.Substring($wrapper.IndexOf('-Command "') + 10).TrimEnd('"')
    $packagePlugin = Join-Path $package 'payload\runtime\shvi\plugins\story_probe.asi'
    Move-Item -LiteralPath $packagePlugin -Destination "$packagePlugin.fixture"
    $env:COOP_MANAGER_ACTION = 'Install'
    $result = (& powershell.exe -NoLogo -NoProfile -Command $command) -join "`n"
    if (-not $LASTEXITCODE -or $result -notmatch 'Package files are missing' -or
        -not $result.Contains($packagePlugin) -or (Test-Path -LiteralPath $installed) -or
        -not (Test-Path -LiteralPath (Join-Path $package 'manager-error.log'))) {
        throw "Incomplete payload was not reported before installation: $result"
    }
    Move-Item -LiteralPath "$packagePlugin.fixture" -Destination $packagePlugin
    Write-Host 'PASS: missing package component reports its location before copying.'

    & cmd.exe /d /c 'echo 1|call "%COOP_MANAGER_SELF%"'
    if (-not (Test-Path -LiteralPath "$installed\runtime\shvi\shvi_core.dll")) {
        throw 'Install without optional graphics runtimes failed.'
    }
    if ((Get-Item -LiteralPath "$installed\D3D12").LinkType -ne 'Junction') {
        throw 'DirectX runtime was not linked.'
    }
    if (Test-Path -LiteralPath "$installed\runtime\logs\launch.log") {
        throw 'The installer copied an extracted package log.'
    }
    $manifestPath = Join-Path $installed '.vicecitycoop-manifest.json'
    $manifest = Get-Content -Raw -LiteralPath $manifestPath | ConvertFrom-Json
    if ($manifest.build -ne 'Preview 7') { throw 'The installed manifest did not record the package build.' }
    Move-Item -LiteralPath $manifestPath -Destination "$manifestPath.fixture"
    $result = (& powershell.exe -NoLogo -NoProfile -Command $command) -join "`n"
    if (-not $LASTEXITCODE -or $result -notmatch 'manager creates this file' -or -not $result.Contains($manifestPath)) {
        throw "Missing manifest did not explain where it comes from: $result"
    }
    $env:COOP_MANAGER_ACTION = 'Repair'
    $result = (& powershell.exe -NoLogo -NoProfile -Command $command) -join "`n"
    if ($LASTEXITCODE -or $result -notmatch 'Restoring the missing manifest' -or
        -not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        throw "Repair failed to recover a recognized install: $result"
    }
    Write-Host 'PASS: missing manifest identifies the exact path and Repair recovers a recognized install.'
    New-Item -ItemType Directory -Path "$installed\runtime\logs" -Force | Out-Null
    Set-Content -LiteralPath "$installed\runtime\logs\launch.log" -Value 'Installed launch log'

    New-Item -ItemType Directory -Path "$game\bin\streamline" | Out-Null
    New-Item -ItemType File -Path "$game\bin\streamline\sl.interposer.dll" | Out-Null
    Set-Content -LiteralPath "$installed\runtime\shvi\shvi_core.dll" -Value 'stale'
    $env:COOP_MANAGER_ACTION = 'Repair'
    & powershell.exe -NoLogo -NoProfile -Command $command
    if ($LASTEXITCODE -or
        (Test-Path -LiteralPath "$installed\runtime\runtime") -or
        (Get-FileHash -LiteralPath "$installed\runtime\shvi\shvi_core.dll").Hash -ne
        (Get-FileHash -LiteralPath "$package\payload\runtime\shvi\shvi_core.dll").Hash) {
        throw 'Repair did not refresh active files.'
    }
    if (-not (Test-Path -LiteralPath "$installed\streamline\sl.interposer.dll")) {
        throw 'VODKA game-bin fallback did not link.'
    }
    if ((Get-Content -Raw -LiteralPath "$installed\runtime\logs\launch.log").Trim() -ne 'Installed launch log') {
        throw 'Repair overwrote the real installation launch log.'
    }

    $env:COOP_INSTALL_ROOT = $installed
    New-Item -ItemType File -Path "$game\game_scarlett_master.exe" | Out-Null
    $launcher = Get-Content -Raw -LiteralPath "$installed\Play-ViceCityCoop.cmd"
    $marker = '# --- LAUNCH_PS_PAYLOAD ---'
    $launcherBody = $launcher.Substring($launcher.LastIndexOf($marker) + $marker.Length)
    & ([scriptblock]::Create($launcherBody)) -Check
    if ($env:LARP_STREAMLINE_DIR -ne (Join-Path $installed 'streamline')) {
        throw 'Co-op launcher did not pass the linked Streamline location.'
    }
    Write-Host 'PASS: automatic install, optional graphics, repair fallback, and launcher runtime setup.'

    $installedLauncher = Join-Path $installed 'Play-ViceCityCoop.cmd'
    $packageLauncher = Join-Path $package 'payload\Play-ViceCityCoop.cmd'
    $env:COOP_TEST_PLAY_RECEIPT = Join-Path $testRoot 'play-receipt.txt'
    $launcherFixture = @(
        '@echo off',
        '> "%COOP_TEST_PLAY_RECEIPT%" echo %~dp0',
        '>> "%COOP_TEST_PLAY_RECEIPT%" echo %CD%',
        'exit /b 0'
    )
    Move-Item -LiteralPath $installedLauncher -Destination "$installedLauncher.fixture"
    $launcherFixture | Set-Content -LiteralPath $installedLauncher -Encoding ASCII
    Move-Item -LiteralPath $packageLauncher -Destination "$packageLauncher.fixture"
    & cmd.exe /d /c 'echo P|call "%COOP_MANAGER_SELF%"' | Out-Null
    $receipt = Get-Content -LiteralPath $env:COOP_TEST_PLAY_RECEIPT
    if ($receipt[0] -ne "$installed\" -or $receipt[1] -ne $installed) {
        throw 'Main menu Play did not run the installed launcher in the selected folder.'
    }
    Write-Host 'PASS: main menu Play starts the installed launcher with the correct working directory and no package launcher.'

    $env:COOP_TEST_PLAY_RECEIPT = Join-Path $testRoot 'play-after-repair-receipt.txt'
    $launcherFixture | Set-Content -LiteralPath $packageLauncher -Encoding ASCII
    $managerText = Get-Content -Raw -LiteralPath $env:COOP_MANAGER_SELF
    $managerMarker = '# --- PS_PAYLOAD_BEGIN ---'
    $managerBody = $managerText.Substring($managerText.LastIndexOf($managerMarker) + $managerMarker.Length)
    & {
        function choice.exe { & cmd.exe /d /c 'exit /b 1' }
        & ([scriptblock]::Create($managerBody)) -Action Repair -PackageRoot $package -OfferPlay
    } | Out-Null
    $receipt = Get-Content -LiteralPath $env:COOP_TEST_PLAY_RECEIPT
    if ($receipt[0] -ne "$installed\" -or $receipt[1] -ne $installed) {
        throw 'Play after Repair did not run the launcher for the installation just repaired.'
    }
    Move-Item -LiteralPath "$installedLauncher.fixture" -Destination $installedLauncher -Force
    Move-Item -LiteralPath "$packageLauncher.fixture" -Destination $packageLauncher -Force
    Write-Host 'PASS: Play after Repair starts the same installation.'

    # Use a synthetic executable header. Diagnose must return without ever running the host.
    $header = [byte[]]::new(128)
    [BitConverter]::GetBytes([uint16]0x5A4D).CopyTo($header, 0)
    [BitConverter]::GetBytes([uint32]64).CopyTo($header, 0x3C)
    [BitConverter]::GetBytes([uint32]0x00004550).CopyTo($header, 64)
    [BitConverter]::GetBytes([uint32]1794606036).CopyTo($header, 72)
    [IO.File]::WriteAllBytes("$game\game_scarlett_master.exe", $header)
    $env:COOP_TEST_LAUNCHER = Join-Path $installed 'Play-ViceCityCoop.cmd'
    $result = (& cmd.exe /d /c 'call "%COOP_TEST_LAUNCHER%" --diagnose' 2>&1) -join "`n"
    if ($LASTEXITCODE -or $result -notmatch 'Title PE timestamp: 1794606036 \(expected 1794606036\)' -or
        $result -match 'Open the co-op menu') {
        throw "Diagnostic-only CMD did not report the synthetic build without entering launch mode: $result"
    }
    Write-Host 'PASS: diagnostic-only launcher reads the synthetic PE build and exits.'

    $reportPath = Join-Path $installed 'runtime\logs\diagnostics.txt'
    $result = (& cmd.exe /d /c 'call "%COOP_MANAGER_SELF%" --diagnose' 2>&1) -join "`n"
    $report = Get-Content -Raw -LiteralPath $reportPath
    if ($LASTEXITCODE -or $result -notmatch 'Installed build: Preview 7' -or $report -notmatch 'Title PE timestamp' -or
        $report.Contains($testRoot) -or $result -match 'Open the co-op menu') {
        throw "Manager diagnostics did not produce a path-free report: $result"
    }
    $installedPlugin = Join-Path $installed 'runtime\shvi\plugins\story_probe.asi'
    Move-Item -LiteralPath $installedPlugin -Destination "$installedPlugin.fixture"
    Move-Item -LiteralPath "$game\game_scarlett_master.exe" -Destination "$game\game.fixture"
    $result = (& cmd.exe /d /c 'call "%COOP_TEST_LAUNCHER%" --diagnose' 2>&1) -join "`n"
    $report = Get-Content -Raw -LiteralPath $reportPath
    if ($LASTEXITCODE -or $report -notmatch 'Missing .*story_probe\.asi' -or
        $report -notmatch 'Game executable was not found' -or $report.Contains($testRoot)) {
        throw "Diagnostics did not aggregate missing launch prerequisites: $result"
    }
    Move-Item -LiteralPath "$installedPlugin.fixture" -Destination $installedPlugin
    Move-Item -LiteralPath "$game\game.fixture" -Destination "$game\game_scarlett_master.exe"
    Write-Host 'PASS: manager diagnostics save a path-free report and aggregate missing prerequisites.'

    # Use a Windows utility as a failing host fixture. It rejects the game-launch arguments.
    $installedHost = Join-Path $installed 'vodka-coop.exe'
    Copy-Item -LiteralPath (Join-Path $env:SystemRoot 'System32\whoami.exe') -Destination $installedHost -Force
    $result = (& cmd.exe /d /c 'echo.|call "%COOP_TEST_LAUNCHER%" 2>&1') -join "`n"
    $failedLog = Join-Path $installed 'runtime\logs\launch.last-failed.log'
    $previousLog = Join-Path $installed 'runtime\logs\launch.previous.log'
    if (-not $LASTEXITCODE -or $result -notmatch 'Host exit code: [1-9]\d* \(0x[0-9A-F]{8}\)' -or
        (Get-Content -Raw -LiteralPath $previousLog).Trim() -ne 'Installed launch log' -or
        (Get-Content -Raw -LiteralPath $failedLog) -notmatch 'Host exit code:' -or
        (Get-Content -Raw -LiteralPath $reportPath) -notmatch 'Host exit code:') {
        throw "A failing host did not preserve the previous log and record the exit code: $result"
    }
    Write-Host 'PASS: a failing host records its exit code and preserves both session logs.'

    $env:COOP_TEST_CRASH_HOST = Join-Path $testRoot 'crash-fixture.exe'
    $env:COOP_TEST_CRASH_SOURCE = @'
using System;
public static class CrashFixture {
    public static int Main() {
        Console.Error.WriteLine("larp: unhandled exception 0xc0000005 at mock module");
        return 0;
    }
}
'@
    & powershell.exe -NoLogo -NoProfile -Command 'Add-Type -TypeDefinition $env:COOP_TEST_CRASH_SOURCE -OutputAssembly $env:COOP_TEST_CRASH_HOST -OutputType ConsoleApplication'
    if ($LASTEXITCODE) { throw 'Could not build the mock host for the exception test.' }
    Copy-Item -LiteralPath $env:COOP_TEST_CRASH_HOST -Destination $installedHost -Force
    $result = (& cmd.exe /d /c 'echo.|call "%COOP_TEST_LAUNCHER%" 2>&1') -join "`n"
    if (-not $LASTEXITCODE -or $result -notmatch 'unhandled game exception: 0xc0000005' -or
        (Get-Content -Raw -LiteralPath $failedLog) -notmatch 'Game exception: 0xc0000005' -or
        (Get-Content -Raw -LiteralPath $failedLog) -notmatch 'Host exit code: 0 \(0x00000000\)') {
        throw "A game exception was lost when the host exited with code zero: $result"
    }
    Write-Host 'PASS: a reported game exception is archived even when the host returns zero.'

    New-Item -ItemType Directory -Path "$legacyBase\D3D12", $legacyInstall -Force | Out-Null
    New-Item -ItemType File -Path "$legacyBase\vodka.exe", "$legacyBase\D3D12\D3D12Core.dll" | Out-Null
    @{paths=@{larpExe="$legacyBase\vodka.exe";gameDir=$game}} | ConvertTo-Json |
        Set-Content -LiteralPath (Join-Path $config 'launcher-config.json')
    @{marker='4PlayersCoop-v0.9.2';vodkaBase=$legacyBase;install=$legacyInstall} | ConvertTo-Json |
        Set-Content -LiteralPath (Join-Path $legacyInstall '.4playerscoop-manifest.json')
    Set-Content -LiteralPath "$legacyInstall\Play-Coop-0.9.2.cmd" -Value '@echo Custom launcher'
    $env:COOP_MANAGER_ACTION = 'Update'
    & powershell.exe -NoLogo -NoProfile -Command $command
    if ($LASTEXITCODE -or -not (Test-Path -LiteralPath "$legacyInstall\Play-ViceCityCoop.cmd") -or
        -not (Test-Path -LiteralPath "$legacyInstall\.vicecitycoop-manifest.json") -or
        (Get-Content -LiteralPath "$legacyInstall\Play-Coop-0.9.2.cmd") -cne '@echo Custom launcher') {
        throw 'The branded manager could not update a legacy installation.'
    }
    Write-Host 'PASS: legacy install updated in place.'

    $pluginDir = Join-Path $standalone 'runtime\shvi\plugins'
    New-Item -ItemType Directory -Path "$standaloneBase\D3D12", "$standalone\D3D12", $pluginDir -Force | Out-Null
    New-Item -ItemType File -Path "$standaloneBase\vodka.exe", "$standaloneBase\D3D12\D3D12Core.dll",
        "$standalone\vodka-coop.exe", "$standalone\Play-Coop-0.9.2.cmd",
        "$standalone\runtime\shvi\shvi_core.dll", "$pluginDir\story_probe.asi",
        "$standalone\D3D12\keep-local.txt" | Out-Null
    @('@echo off',
      'powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0launch-coop.ps1" %*',
      'exit /b %errorlevel%') | Set-Content -LiteralPath "$standalone\Play-Coop-0.9.2.cmd"
    @{paths=@{larpExe="$standaloneBase\vodka.exe";gameDir=$game}} | ConvertTo-Json |
        Set-Content -LiteralPath (Join-Path $config 'launcher-config.json')
    & powershell.exe -NoLogo -NoProfile -Command $command
    if ($LASTEXITCODE -or -not (Test-Path -LiteralPath "$standalone\Play-ViceCityCoop.cmd") -or
        -not (Test-Path -LiteralPath "$standalone\.vicecitycoop-manifest.json") -or
        -not (Test-Path -LiteralPath "$standalone\D3D12\keep-local.txt") -or
        (Test-Path -LiteralPath "$standalone\Play-Coop-0.9.2.cmd")) {
        throw 'The manager could not update the standalone install and preserve its local runtime.'
    }
    Write-Host 'PASS: standalone install inside VODKA updated in place with local runtime preserved.'
} finally {
    $env:APPDATA = $savedAppData
    $env:COOP_TEST_CRASH_SOURCE = $null
    $env:COOP_TEST_CRASH_HOST = $null
    $env:COOP_TEST_PLAY_RECEIPT = $null
    foreach ($fixture in @($installed,$legacyInstall,$standalone)) {
        foreach ($junction in (Get-ChildItem -LiteralPath $fixture -Directory -ErrorAction SilentlyContinue | Where-Object LinkType -eq 'Junction')) {
            [IO.Directory]::Delete($junction.FullName)
        }
    }
    if ($testRoot -like "$(Join-Path ([IO.Path]::GetTempPath()) 'ViceCityCoop test ')*" -and (Test-Path -LiteralPath $testRoot)) {
        Remove-Item -LiteralPath $testRoot -Recurse -Force
    }
}
