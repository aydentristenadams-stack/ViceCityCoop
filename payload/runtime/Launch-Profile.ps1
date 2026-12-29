function Set-CoopLaunchProfile($Config, [string]$Base, [string]$InheritedMods) {
    $launch = $Config.launch
    foreach ($name in @('LARP_OWNED','LARP_RESOLUTION','LARP_ULTRAWIDE','LARP_DISPLAY',
                         'LARP_DISPLAY_MODE','LARP_NO_MODS','LARP_MODS_DIR','LARP_MODS_DIR_ONLY',
                         'VISE_XINPUT_NO_BOOTSTRAP')) {
        [Environment]::SetEnvironmentVariable($name, $null, 'Process')
    }

    # Mirror the normal launcher's local owned-content selection.
    $owned = @(
        if ($launch.ultimateEdition -eq $true) { '9PN4LLBR8RCH' }
        if ($launch.viceCityPack -eq $true) { '9PLVSSH8849X' }
    )
    if ($owned.Count) { $env:LARP_OWNED = $owned -join ',' }
    Write-Check INFO "Selected DLC packs: $($owned.Count)"

    $resolution = ([string]$launch.resolution).Trim()
    $auto = -not $resolution -or $resolution -in @('default','auto')
    if (-not $auto) {
        if ($resolution -match '^[1-9]\d{2,4}x[1-9]\d{2,4}$') {
            $env:LARP_RESOLUTION = $resolution
            Write-Check INFO "Requested resolution: $resolution"
        } else {
            Write-Check WARN 'Invalid saved resolution. Using the game default.'
        }
    } elseif ($launch.ultrawide -eq $true) {
        $env:LARP_ULTRAWIDE = '1'
        Write-Check INFO 'Requested resolution: automatic ultrawide'
    }
    if (-not $env:LARP_ULTRAWIDE) { $env:LARP_ULTRAWIDE = '0' }
    $display = ([string]$launch.gameDisplay).Trim()
    if ($display -and $display -notin @('default','auto','last')) {
        $env:LARP_DISPLAY = $display
    }
    $mode = [string]$launch.displayMode
    if ($mode -in @('fullscreen','borderless','windowed')) {
        $env:LARP_DISPLAY_MODE = $mode.ToLowerInvariant()
    }

    if ($env:COOP_DISABLE_MODS -eq '1') {
        $env:LARP_NO_MODS = '1'
        $env:VISE_XINPUT_NO_BOOTSTRAP = '1'
        Write-Check INFO 'Mod-free launch selected for this session.'
        return
    }
    if ($launch.disableNativeMods -eq $true) {
        $env:LARP_NO_MODS = '1'
        Write-Check INFO 'Native mods disabled in the loader profile.'
    } else {
        $modsDir = [string]$Config.paths.modsDir
        if (-not $modsDir) { $modsDir = $InheritedMods }
        if ($modsDir) {
            if ($modsDir -match '^(?:[A-Za-z]:[\\/]|\\\\[^\\]+\\[^\\]+)' -and
                (Test-Path -LiteralPath $modsDir -PathType Container)) {
                $env:LARP_MODS_DIR = $modsDir
            } else {
                Write-Check WARN 'The configured extra mods folder is unavailable.'
            }
        }
        Write-Check INFO 'Native mods follow the loader profile.'
    }
    if ((Test-Path -LiteralPath (Join-Path $Base 'xinput1_4.dll') -PathType Leaf) -and
        (Test-Path -LiteralPath (Join-Path $Base 'vise_core.dll') -PathType Leaf)) {
        Write-Check INFO 'Enabled VISE proxy found.'
    }
}
