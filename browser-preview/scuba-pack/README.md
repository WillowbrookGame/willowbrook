# Scuba pack experiment

Use a disposable local Web Preview with Godot 4.7.2 and Node 24. Run from the repository root with a new export directory outside the checkout.

```powershell
$godot = Read-Host 'Path to the Godot 4.7.2 console executable'
$web = Join-Path $env:TEMP ('scuba-web-' + [guid]::NewGuid())
./browser-preview/build-account.ps1 -Godot $godot -Out $web
node browser-preview/scuba-pack/test.mjs "$web/index.pck"
node browser-preview/scuba-pack/split.mjs $web
node game/network/browser/game_compression.mjs $web
'{"first":"scuba-local-test-only"}' | node browser-preview/serve-scuba-demo.mjs $web
```

Open the printed loopback URL and use `scuba_demo` with the throwaway password above. Stop the demo with Ctrl+C. Use loopback or HTTPS for Cache Storage and Web Crypto. For a control build, omit the split command. Leave release packaging unchanged. Run the split once on a fresh export. Discard the directory if it fails. Neither the regular export nor the native game requires the bridge.

## Checking an asset update

Keep the isolated source stage printed by the first build, including its imported resources. In that disposable stage, change a dive-only resource such as `game/scuba/reef_kit/city-1.res`. Export the same stage to a new directory and require matching engine and base hashes before writing either pack.

```powershell
$stage = Read-Host 'Path to isolated browser export source'
$next = Join-Path $env:TEMP ('scuba-update-' + [guid]::NewGuid())
& "$stage/browser-preview/build.ps1" -Godot $godot -Out $next
node browser-preview/scuba-pack/split.mjs $next --scuba-only $web
if ($LASTEXITCODE) { throw 'Discard the failed update.' }
node game/network/browser/game_compression.mjs $next
```

For the tablet comparison, serve each completed directory in turn on the same local test origin. The disposable demo above picks a fresh port per run. The two exports must share an origin to reuse storage. A clean reimport of this revision changed 770 base and 34 dive scene payloads even with identical source. The check refuses such a rebuild instead of claiming a Scuba-only update or borrowing any files from a previous export.

## Boundary

The standard Web Preview uses all resources. Making a scene lazy alone still sends its art in the main PCK. The postprocessor partitions an unencrypted 4.7.2 PCK after import, keeping original records, resource paths, hashes and import descriptors. It resolves each selected GLB and bubble audio import to the payload Godot actually exported. The optional file also holds the reef-only sector meshes. It contains no scripts or project settings. All unrelated activities stay in the base for this single-pack test.

* The session autoload preloads diver presentation, which pulls in the tank, regulator and fitted fins. The shop and crossing need the passenger rigs, islands, boat and prizes including city-site meshes and Kestrel hull and screw. All stay in the base.
* The crossing waits until its first visible frames, then downloads and verifies the pack, copies it to the Web filesystem and mounts it without replacing files. Only then does the existing loader open `reef.tscn`. This matters because `reef.gd`, `reef_rings.gd`, `reef_wildlife.gd` and the layout eagerly reference the optional art and audio. The sector loader and its residency rules are unchanged.
* The shell pins the manifest and engine glue with subresource integrity. Only the two binary requests in the generated Godot loader use the adapter. A new navigation revalidates the manifest. Cache Storage keys include each file's SHA-256. A cache miss fetches the fixed public file without credentials and bypasses the HTTP cache and old worker. Boot responses pass browser integrity checks before atomic storage. The dive checks decoded length and SHA-256 before storage and mounting, including on local reads. If the server changes under a tab and the pinned pack is unavailable, retry after restoring the matching package or reload.
* The percentage in the boat caption measures decoded bytes. The route line still follows the crossing. Back and retry work independently of Town. Persistence is optional. Clearing site data removes stored files. Storage failures allow network play. There is no offline sign-in.

This is a short-lived experiment. Older content keys are retained for rollback, without an eviction policy. A new file hash means a new download, including if an unrelated reimport changes the base. The loader hook and PCK reader are pinned to this exact template and layout. Recheck both before changing Godot versions.
