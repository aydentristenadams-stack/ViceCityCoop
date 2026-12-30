function Get-TequilaProfilePath([string]$Base) {
    $portable = Join-Path $Base 'launcher-config.json'
    if ((Test-Path -LiteralPath $portable -PathType Leaf) -or
        (Test-Path -LiteralPath (Join-Path $Base 'tequila-portable.txt') -PathType Leaf) -or
        (Test-Path -LiteralPath (Join-Path $Base 'vodka-portable.txt') -PathType Leaf)) {
        return $portable
    }
    if (Test-Path -LiteralPath 'F:\UserData' -PathType Container) {
        return 'F:\UserData\tequila-launcher\launcher-config.json'
    }
    return Join-Path $env:APPDATA 'app.tequila.launcher\launcher-config.json'
}

function Get-TequilaSessionProfile($Config, [string]$Base, [string]$Install, [switch]$NoMods) {
    $Config.paths | Add-Member NoteProperty larpExe (Join-Path $Base 'ViceCityCoopRunner.exe') -Force
    $Config.paths | Add-Member NoteProperty cacheDir (Join-Path $Install 'runtime\cache') -Force
    $Config.paths | Add-Member NoteProperty shaderReplace (Join-Path $Install 'shader-replace-coop') -Force
    if (-not $Config.launch) {
        $Config | Add-Member NoteProperty launch ([pscustomobject]@{}) -Force
    }
    $Config.launch | Add-Member NoteProperty engine 'classic' -Force
    if ($NoMods) {
        $debug = @(([string]$Config.launch.debugVars -split '\r?\n') | Where-Object { $_ -notmatch '^\s*LARP_NO_MODS\s*=' })
        $Config.launch | Add-Member NoteProperty debugVars (($debug + 'LARP_NO_MODS=1') -join [Environment]::NewLine) -Force
    }
    return $Config
}

function Start-TequilaCoop($Config, [string]$Base, [string]$Install, [switch]$NoMods) {
    $runtime = Join-Path $Install 'runtime'
    $launchDir = Join-Path $runtime 'tequila-start'
    $source = Join-Path $Base 'tequila-launcher.exe'
    $launcher = Join-Path $launchDir 'tequila-launcher.exe'
    $destination = Join-Path $launchDir 'launcher-config.json'
    $runner = Join-Path $Base 'ViceCityCoopRunner.exe'
    if (-not (Test-Path -LiteralPath $runner -PathType Leaf)) {
        throw 'Co-op runner is missing. Choose Repair in ViceCityCoop Manager.'
    }
    foreach ($path in @($runtime,$launchDir,$launcher,$destination)) {
        $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
        if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Move the link out of the co-op launch folder first: $path"
        }
    }
    if (Test-Path -LiteralPath (Join-Path $launchDir 'tequila.exe')) {
        throw 'An unexpected Tequila engine is in the co-op launch folder. Move it out and retry.'
    }
    if ((Get-FileHash -LiteralPath $source).Hash -ne '22D44759CAA4E5AAD6F7477223C0115C30F70CE3E6B84A59A2C6499705795BAF') {
        throw 'This Tequila launcher differs from v1.0.0. Install the matching ViceCityCoop update.'
    }
    [IO.Directory]::CreateDirectory($launchDir) | Out-Null
    $lockPath = Join-Path $launchDir 'play.lock'
    $existingLock = Get-Item -LiteralPath $lockPath -Force -ErrorAction SilentlyContinue
    if ($existingLock -and ($existingLock.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'The Tequila co-op session lock is a link. Move it out and retry.'
    }
    $lock = [IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try {
        if (-not (Test-Path -LiteralPath $launcher -PathType Leaf) -or
            (Get-FileHash -LiteralPath $launcher).Hash -ne (Get-FileHash -LiteralPath $source).Hash) {
            Copy-Item -LiteralPath $source -Destination $launcher -Force
        }
        $profile = Get-TequilaSessionProfile $Config $Base $Install -NoMods:$NoMods
        [IO.File]::WriteAllText($destination,($profile | ConvertTo-Json -Depth 100))
        $process = Start-Process -FilePath $launcher -ArgumentList '--play' -WorkingDirectory $launchDir -Wait -PassThru
        return $process.ExitCode
    } finally {
        $lock.Dispose()
    }
}
