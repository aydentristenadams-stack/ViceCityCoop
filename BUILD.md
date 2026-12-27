# Build ViceCityCoop v1.2

Build from an x64 Visual Studio 2022 Developer PowerShell. Use the v143 toolset, Windows SDK 10.0.22621.0 for the plugin and core, CMake 3.24 or later, Rust 1.98.1 x64 MSVC, and DXC. The build uses vendored Rust and C++ dependencies.

## Host and shader pack

Run from the source root. Set `DXC` to the path of your DXC executable if the build cannot discover it through the Windows SDK or PATH.

```powershell
Push-Location source/vodka
try {
    $env:VODKA_BUILD_ID = '4playerscoop-v2.1.0-vodka0.9.2'
    $env:RUSTFLAGS = '-C target-cpu=x86-64-v3'
    cargo +1.98.1-x86_64-pc-windows-msvc build --offline --locked --release -p larp
    if ($LASTEXITCODE) { throw 'Host build failed' }
} finally {
    Pop-Location
}
```

The host output is `source/vodka/target/release/vodka.exe`. The build script produces the shader replacement files in `source/vodka/target/release/shader-replace/`. The original host build was traced to this source and output tree. See the verification report for the recorded configuration and its limits.

## Co-op plugin and ScriptHook core

```powershell
$root = $PWD.Path
$build = Join-Path $root 'build/coop'
$deps = @(
    "-DFETCHCONTENT_SOURCE_DIR_IMGUI=$root/source/imgui",
    "-DFETCHCONTENT_SOURCE_DIR_MINHOOK=$root/source/minhook",
    "-DFETCHCONTENT_SOURCE_DIR_ZYCORE=$root/source/zycore",
    "-DFETCHCONTENT_SOURCE_DIR_ZYDIS=$root/source/zydis"
)
cmake -S "$root/probe" -B $build -G 'Visual Studio 17 2022' -A x64 -T v143 `
    '-DCMAKE_SYSTEM_VERSION=10.0.22621.0' "-DSHVI_SOURCE_DIR=$root/source/scripthook-vi" `
    '-DFETCHCONTENT_FULLY_DISCONNECTED=ON' '-DLARP_BUILD_SHVI_CAMERA_CORE=ON' `
    '-DSHVI_PLATFORM=win64' '-DSHVI_BUILD_SIM=ON' @deps
if ($LASTEXITCODE) { throw 'Configure failed' }
cmake --build $build --config Release --target story_probe coop_regression larp_camera_core -- /m:1 /nodeReuse:false
if ($LASTEXITCODE) { throw 'Native build failed' }
ctest --test-dir $build -C Release -R '^coop_regression$' --output-on-failure
if ($LASTEXITCODE) { throw 'Co-op regression failed' }
```

The plugin is `build/coop/Release/story_probe.asi`. The camera-enabled core is `build/coop/shvi/Release/shvi_core.dll`. CMake generates the combined camera profile and MinHook trampoline from the source included here.

## Package

Copy the contents of `installer/` and the `LICENSE` and `licenses/` entries into a new package folder. Copy the built `vodka.exe` to `payload/vodka-coop.exe`, the shader pack to `payload/shader-replace/`, the core to `payload/runtime/shvi/shvi_core.dll`, and the plugin to `payload/runtime/shvi/plugins/story_probe.asi`. ZIP the contents of the package folder. The packaged manager and launcher are editable CMD files in `installer/`.
