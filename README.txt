ViceCityCoop v1.8
============================================

Target: VODKA Continued 1.1.3 for Windows, using the supplied release executable.
The manager accepts the reference Continued version. Other builds must match the reference DirectX, SDL3 and shader files.
The existing VODKA 0.9.2 profile uses the v1.2 payload.

Extract the package and run ViceCityCoop-Manager.cmd. Choose Install and
select your existing loader folder. Choose Update if you used an earlier
co-op version. Close the built-in launcher before running the manager.

After installation, open the usual VODKA or VODKA Continued launcher and
press Play. F8 opens the co-op menu. You can play solo with the menu closed.

The manager installs ViceCityCoopRunner.exe, ViceCityCoop.exe and a
ViceCityCoop folder beside the stock runner. The launcher profile is switched
to the co-op runner during setup. Uninstall restores the prior runner if the
profile still points to co-op. Co-op uses the standard renderer.

The co-op files go inside the selected
loader. Co-op uses the normal save profile and reads the saved DLC, resolution,
display and native mod settings. Co-op loads its own shader copy from
ViceCityCoop\shader-replace-coop. For troubleshooting, run the installed
Play-ViceCityCoop.cmd --no-mods for a session without other mods.
Older separate copies are kept where they are, including any old saves or logs.
The shared plugin expects title timestamp 1794606036.

Host source: https://git.gtahub.pk/ClemEsBot1/vodka-continued
Tag: vodka-continued-1.1.3
Upstream commit: b2676aa62d760f406d9b7a07502d420ffcee4076
Apply the included vodka-continued-1.1.3-port.patch to that tag, then build
with Rust 1.98.1, MSVC and the Windows SDK:
    cargo +1.98.1-x86_64-pc-windows-msvc build --locked --release -p larp
Copy target/release/vodka.exe to continued/vodka-continued-coop.exe.
See the retained upstream GPL-3.0 license and ViceCityCoop notices.
The offline build excludes the optional FidelityFX SDK frame-generation fixes.
Gameplay, controller routing in-game and graphics behavior need a playtest.

Shared v1.2 ScriptHook and plugin source:
https://github.com/aydentristenadams-stack/ViceCityCoop/tree/source-v1.2
The source also documents the legacy VODKA 0.9.2 host and build.

Manager
-------
Use S to pick a default among installed co-op copies. A successful Install,
Update or Repair also remembers the selected copy. P plays the default
through the built-in launcher. For maintenance, press Enter to accept the highlighted default or
choose a different number. The choice is stored per Windows user under
%LOCALAPPDATA%\ViceCityCoop. Use --list for a read-only inventory.

The bundled Continued co-op host is based on 1.1.3. The runtime check for other installations does not verify gameplay.

v1.8
The game keeps its controls until the co-op overlay submits the menu frame.
If the frame cannot draw or stops drawing, controls are released and the
diagnostics record the failure.

The runner bridge source is in runner-source. Build it on Windows with
CMake and Visual Studio 2022 for x64, then place ViceCityCoopRunner.exe
in the package payload folder. The co-op host, ScriptHook and plugin
binaries are reused from v1.7.

Exit through the game menu when possible. The launcher's force-stop can
end both the bridge and the game process.
