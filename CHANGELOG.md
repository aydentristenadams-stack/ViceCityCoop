# Changes since v1.9

## v1.11

- Added **Tequila 1.0.0 Classic** to the same installer as VODKA and VODKA Continued. The manager finds Tequila installations and checks the engine, launcher, DirectX runtime, and shader folder.
- Added a Tequila co-op launch command that uses the configured save folder, resolution, and DLC settings. The co-op session uses Classic and its own shader cache. The regular Tequila launcher remains available for solo play, including Tequila's optional Native renderer.
- Ported the co-op menu and per-player controller routing to Tequila Classic, including camera routing and vehicle passenger controls.
- Extended install, repair, diagnostics, and uninstall to Tequila. Rebuilt the shared plugin and runner for v1.11. The F8 version badge, GitHub update check, and selectable release link carry over.
- Kept the VODKA Continued 1.1.5 host and existing VODKA 0.9.2 support in the same ZIP.

## v1.10

- Rebuilt the VODKA Continued co-op host for **1.1.5** and refreshed the installer's executable and runtime references for that release.
- Adapted the co-op F8 shortcut handling to Continued 1.1.5. The regular Continued launcher still starts co-op through **Play** after setup.
- Verified an in-place upgrade from v1.9 after a stock Continued upgrade. The test preserved the save path, display resolution, and co-op settings.
