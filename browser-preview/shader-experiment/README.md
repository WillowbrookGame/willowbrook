# On-demand Web scene shaders

Local experiment based on Willowbrook `ccddbfa` and the Godot `4.7.2-stable` source tag. It uses a custom single-threaded Web release template. The stock export remains the default. Leave the installed templates alone.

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

The option edits only the staged preset and shell. Serve that output with a disposable local preview account. The same engine and pack support both URLs.

- `/?woods-trail=1&town-stream=1` keeps eager initialization.
- `/?woods-trail=1&town-stream=1&lazy-scene=1` passes `--willowbrook-lazy-scene` after the user argument separator.

The patch gives each 3D scene variant an empty specialization map. On the first bind, the existing GLES3 cache miss path synchronously compiles the exact requested specialization and stores it for this session. Subsequent requests reuse it. Canvas, sky and other shader families retain their original initialization. The patch does not persist compiled shaders across visits. The existing wide first-view warmup remains active.

Test both modes on the same device. Include a fresh transfer, a cache revalidation, a complete first camera turn, the ferry, the Green, the arch, camp and the turn home. Check first-use effects in other areas before rollout. Omitting the template parameter restores the ordinary export flow.
