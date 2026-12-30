ViceCityCoop v1.11
============================================

Windows loaders: VODKA 0.9.2, VODKA Continued 1.1.5 and Tequila 1.0.0 Classic.
Other Continued builds must match the reference DirectX, SDL3 and shader files.
Tequila requires the official 1.0.0 engine and launcher.

Close the game and the built-in launcher. Extract the package and run
ViceCityCoop-Manager.cmd. Choose Install or Update and select your loader
folder. The manager detects which operation to run.

After installation, open the usual VODKA or VODKA Continued launcher and
press Play. F8 opens the co-op menu. You can play solo with the menu closed.

For Tequila, configure the game and data folders in the regular Tequila
launcher first. Close it, then open ViceCityCoop\Play-ViceCityCoop.cmd inside
the Tequila folder for co-op. The command runs Tequila's launcher in portable
mode with a snapshot of the normal profile and selects Classic for co-op.
It uses the same saves, resolution and DLC options. The normal Tequila
launcher stays available for solo play and its optional Native renderer.

The manager installs ViceCityCoopRunner.exe, ViceCityCoop.exe and a
ViceCityCoop folder beside the stock runner. For VODKA and Continued, setup
switches the launcher profile to the co-op runner. Uninstall restores the
prior runner if the profile still points to co-op.

The co-op files go inside the selected
loader. Co-op uses the normal save profile and reads the saved DLC, resolution,
display and native mod settings. Co-op loads its own shader copy from
ViceCityCoop\shader-replace-coop. For troubleshooting, run the installed
Play-ViceCityCoop.cmd --no-mods for a session without other mods.
Older separate copies are kept where they are, including any old saves or logs.
The shared plugin expects title timestamp 1794606036.

Host source: https://git.gtahub.st/ClemEsBot1/vodka-continued
Tag: vodka-continued-1.1.5
Upstream commit: c978c8851fe659db5a63454476f54d959ac47920
Apply the included vodka-continued-1.1.5-port.patch to that tag, then build
with Rust 1.98.1, MSVC and the Windows SDK:
    cargo +1.98.1-x86_64-pc-windows-msvc build --locked --release -p larp
Copy target/release/vodka.exe to continued/vodka-continued-coop.exe.
See the retained upstream GPL-3.0 license and ViceCityCoop notices.
The offline build excludes the optional FidelityFX SDK frame-generation fixes.
Gameplay, controller routing in-game and graphics behavior need a playtest.

Tequila host source
-------------------
Upstream: https://github.com/recompdev/tequila
Tag: v1.0.0
Commit: e5ae11a553eb8b06925acf306d99958245f9bce5
Apply tequila-1.0.0-port.patch to that tag. With Rust 1.98.1, MSVC,
the Windows SDK and DXC, run from the checkout:
    $env:TEQUILA_BUILD_ID = '1.0.0-vicecitycoop'
    $env:RUSTFLAGS = '-C target-cpu=x86-64-v3 --remap-path-prefix=' + $PWD.Path + '=tequila'
    $env:CARGO_PROFILE_RELEASE_LTO = 'thin'
    $env:CARGO_PROFILE_RELEASE_CODEGEN_UNITS = '16'
    cargo +1.98.1-x86_64-pc-windows-msvc build --offline --locked --release -p larp --bin tequila
Copy target/release/tequila.exe to tequila/tequila-coop.exe.
Tequila reuses the installed Agility SDK and shader files. The stock launcher
is copied locally on first co-op play and is supplied by the user's Tequila
installation. See licenses/Tequila-LICENSE and licenses/Tequila-ATTRIBUTION.md.

Shared v1.2 ScriptHook and plugin source:
https://github.com/aydentristenadams-stack/ViceCityCoop/tree/source-v1.2
The source also documents the legacy VODKA 0.9.2 host and build.

Manager
-------
Install or Update detects the existing setup. Troubleshooting contains
Repair, Diagnostics, and Uninstall. After setup, launch from VODKA as usual.
Run the manager with --list for a read-only inventory.

Update indicator
----------------
The F8 menu shows the installed version. The built-in launch runner checks
GitHub for a newer public release once per Play session in the background.
When a newer release is available, click the top-right badge or select
Update available in the menu with the keyboard or controller. This opens
the GitHub release page. Download the ZIP there and use Install or Update.
If the check fails or is still running, the menu shows the installed version.

The bundled Continued co-op host is based on 1.1.5. The runtime check for other installations does not verify gameplay.

v1.11
Adds Tequila 1.0.0 Classic and keeps the Continued 1.1.5 host from v1.10.
The co-op F8 menu keeps the version badge, update link and control-release
behavior from earlier releases.

The runner bridge source is in runner-source. Build it on Windows with
CMake and Visual Studio 2022 for x64, then place ViceCityCoopRunner.exe
in the install-files folder. The Tequila host, plugin and launcher bridge are
built for v1.11. Both VODKA hosts and the ScriptHook core carry over.

Exit through the game menu when possible. The launcher's force-stop can
end both the bridge and the game process.
