# On-demand Web scene shaders

The connected Web build uses the patched single-threaded Godot 4.7.2 release template when available. The Windows and Linux builders check for `willowbrook-web-4.7.2.zip` next to the Godot executable. Automatic selection requires the exact archive recorded in `template.sha256`. The ZIP stays outside Git. A missing archive falls back to stock eager shaders with a warning. A mismatched archive stops the build.

To use a different trusted local build, set `WILLOWBROOK_WEB_TEMPLATE` to the full ZIP path or use the Windows option below. These explicit overrides take precedence over automatic selection. The editor's installed templates remain unchanged.

## Build the template

Use a disposable, clean Godot source tree with the Emscripten environment active. Tested with Emscripten 4.0.23 and SCons 4.11.1. In the engine tree run the following, substituting the absolute patch path.

```sh
git apply --check /path/to/godot-4.7.2-web.patch
git apply /path/to/godot-4.7.2-web.patch
scons platform=web target=template_release threads=no lto=none scu_build=yes scu_limit=8 -j14
```

Use the resulting `bin/godot.web.template_release.wasm32.nothreads.zip`. Adjust parallelism for the host. Preserve Godot's license and third-party notices when sharing the engine.

## Export and compare

Use the existing PowerShell account preview builder with a new output directory outside the checkout. Use only a trusted locally built template.

```powershell
./browser-preview/build-account.ps1 -Godot $Godot -Out $OutputDirectory -ExperimentalShaderTemplate $TemplateZip
```

The option edits the staged preset and shell. Compare the plain game link against `/?lazy-scene=0` on the same export. The plain link passes `--willowbrook-lazy-scene` along with the world options. A `/?classic=1` link disables both the connected routes and lazy compilation. Set `WILLOWBROOK_CLASSIC=1` at build time to use the unmodified stock engine and classic routes.

The patch gives each 3D scene variant an empty specialization map. On the first bind, the existing GLES3 cache miss path synchronously compiles the exact requested specialization and stores it for this session. Subsequent requests reuse it. Canvas, sky and other shader families retain their original initialization. The patch does not persist compiled shaders across visits. The existing wide first-view warmup remains active.

Test both modes on the same device. Include a fresh transfer, a cache revalidation, a complete first camera turn, the ferry, the Green, the arch, camp and the turn home. Check first-use effects in other areas before rollout.
