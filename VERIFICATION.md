# ViceCityCoop v1.2 build verification

The Windows ZIP was distributed as Stability Preview 7 r2. Its SHA-256 is `8a1e5681fbd7aee1c1d8bcb7b0c7dddab556d55440648152ad2f8ce21ad58b63`. The 227 files in the ZIP were checked against the binary tree on GitHub. [v1.2 binary tree](https://github.com/aydentristenadams-stack/ViceCityCoop/tree/1b89e98f8c184fe8cb4a6c01df9e72bac8e1191b31c92379c469e6a89a980c25)

| Packaged binary | SHA-256 | Source and build evidence |
| --- | --- | --- |
| `vodka-coop.exe` | `ab4cc1ea3ec8cd3e620924081d1ccdc3ebdd7cb0c7a0316f9003c03d2e1b126a` | Exact match to the saved VODKA 0.9.2 `target/release/vodka.exe`. The staged VODKA source retains the same eight port changes and the original lockfile. The saved Cargo fingerprint records the x86-64-v3 flag, and the host binary records the port build ID. All 197 shipped shader files match the saved build's shader output. |
| `shvi_core.dll` | `20afe22a63be7661e3a6638fdac1f40a7c1a2ab49b8a835976a189467c996866` | Exact match to the saved camera-enabled CMake project's core output. Its project points to the same ScriptHook source tree, camera bridge generator, and C++ dependencies included here. The clean staged rebuild has an identical executable code section. |
| `story_probe.asi` | `be2f6fd4e3c33564620a196ef0fc950d73dd15198855412377a3bb6038ebefcf` | Exact match to the saved v1.2 plugin output. Its CMake project points to the plugin source and SDK included here. The clean staged rebuild compiled and passed `coop_regression`. |

Clean offline builds from this source completed for the host, plugin, and camera-enabled core. The plugin regression passed, and the fresh host build reproduced all 197 shipped shaders byte for byte. The rebuilt executables had different whole-file hashes. The SHA-256 values above identify the exact saved artifacts used to assemble the original release.

The installer, launcher, default configuration, and native table here match the shipped v1.2 files. The build uses all 98 registry dependencies from the host lockfile. Each bundled dependency was selected by its locked version and checked against the package checksum recorded in the lockfile.

This report covers v1.2. Earlier versions used different plugin or core builds and require their own source verification.
