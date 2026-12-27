VICE CITY CO-OP
===============
Local multiplayer for VODKA 0.9.2 | 2-4 players

V1.2 CORRESPONDING SOURCE
-------------------------
The GPL 3.0 source for v1.2 (Stability Preview 7 / Manager R2) includes
the host, plugin, ScriptHook core, installer, and their build instructions.
Browse: https://github.com/aydentristenadams-stack/ViceCityCoop/tree/source-v1.2
Download ZIP: https://github.com/aydentristenadams-stack/ViceCityCoop/archive/refs/heads/source-v1.2.zip

STABILITY PREVIEW 7 / MANAGER R2
-----------------
This build updates the indoor shared camera, adds independent on-foot
gamepad aim cursors, and keeps controller assignments during brief signal
loss. The overlay skips frames while the GPU is busy. The rebuilt plugin
links its C++ runtime statically, and the launcher records startup errors.
The co-op plugin was rebuilt locally. In-game stability still needs playtesting.
The launcher directs you to the manager if opened from the ZIP's payload
folder. Update and Repair skip logs left in the extracted package.
Vehicle boarding uses regular entry tasks and rechecks the seat immediately
before dispatch. This avoids the forced-seating call observed faulting in
Preview 2. Vehicle boarding changes have passed mock regression checks.
Duplicate Infinite Ammo inputs within 175 ms are ignored. Delayed shots
and ammo restoration are canceled when a player changes vehicles or when
the original vehicle disappears.
P2-P4 switch to sprint immediately using separate movement tasks.
Holding aim no longer cancels vehicle entry. Interrupted entries release
their seat reservation, and boarding keeps control until the assigned seat
is confirmed. P1 can request a seat in a teammate's car during a camera change.
On foot, a controller's free-aim cursor grabs a visible target under it for
up to 350 ms. Steering away releases the target. Move off and back onto
the target to lock it again. Teammates require Friendly Fire to be on.
The co-op menu header shows the loaded plugin build. The manager shows
the package build and, when recorded, the installed build before updating.

GET INTO THE GAME
-----------------
1. Extract the entire ZIP and open ViceCityCoop-Manager.cmd.
2. Choose [1] Install ViceCityCoop. The manager reads your VODKA Launcher
   settings first. If several installations are found in a folder scan,
   select one by number.
3. Press [P] Play now after installation, or choose [P] Play ViceCityCoop
   from the manager's main menu. You can also open Play-ViceCityCoop.cmd
   from the installed folder.
4. In Story Mode, use the co-op menu to pair controllers and add players.

Bring your own VODKA 0.9.2 setup, game files, and graphics runtimes. The
DirectX runtime (D3D12\D3D12Core.dll) belongs beside the configured VODKA
core. The ZIP contains the modified co-op host and co-op components.

KEEP YOUR CREW RUNNING
----------------------
The manager also handles Repair, Update, and Uninstall. Fresh installs use
ViceCityCoop-v0.9.2. Update also recognizes older standalone copies inside
the VODKA folder and keeps their local graphics runtime folders. After an
install, repair, or update, [P] Play now starts the copy you just worked on.
The manager moves a recognized older Play-Coop-0.9.2.cmd launcher to the
Recycle Bin after a successful update or repair. Customized launchers are kept.

For Frame Generation, verify your chosen mode in normal VODKA, close that
session, and run Repair to refresh the optional graphics runtime links.
If the issue continues, include your GPU, driver, selected mode, and
the exact status shown in F10 when reporting it.

DIAGNOSTICS
-----------
Choose [5] Diagnostics in ViceCityCoop Manager. With co-op installed,
you can also run Play-ViceCityCoop.cmd --diagnose from a Command Prompt.
This checks files, the game build, the overlay, and available graphics
runtimes without launching the game. The summary you can share is
runtime\logs\diagnostics.txt in the installed folder. It omits full paths.

If Install reports a missing package file, extract the entire ZIP and
check the exact path shown. The manager creates the install manifest
during setup. If the manifest is missing from a recognized co-op copy,
choose [2] Repair. Manager failures are recorded in manager-error.log
beside the manager. That log includes local paths.

The launcher keeps the last two sessions in runtime\logs\launch.log and
launch.previous.log. It also prints the location of launch.last-failed.log
when the host returns an error or reports an unhandled game exception.
ScriptHook writes its own details to runtime\shvi\shvi.log. Start with the
diagnostic summary when reporting a startup failure or an unresponsive
co-op menu. The supported title PE build ID is 1794606036.

CREDITS
-------
ViceCityCoop is a compatibility port of 4PlayersCoop by @vyksav.
Upstream project: https://github.com/vyksav/4PlayersCoop
