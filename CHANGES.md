# Modification notices

ViceCityCoop modifies 4PlayersCoop v2.1.0 and integrates it with VODKA 0.9.2 and ScriptHook VI. The source release includes the modifications for the December 26, 2026 v1.2 build.

- December 24–26, 2026. Ported the co-op host and input routing to VODKA 0.9.2. The host patch identifies the changes to the pinned VODKA revision. [Host patch](patches/vodka-0.9.2-port.patch)
- December 26, 2026. Updated the co-op camera, controller reconnect handling, aiming, movement, and passenger boarding. Rebuilt the plugin with the static C++ runtime. Updated ScriptHook overlay scheduling and added startup information to the plugin log and menu.
- December 26, 2026. Updated the installer and launcher with diagnostics, build labels, missing-manifest repair, crash log preservation, and Play from the manager.

The original copyright and license notices remain with the source and in the [third-party notices](THIRD_PARTY_NOTICES.md).
