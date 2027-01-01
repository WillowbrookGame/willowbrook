# M6.1 | Connected Skate Park and Paintball camera

The standard account Web build opens the connected mainland. Follow the western road to Birch Crossing, then turn toward the park opposite the neighborhood. Riley's gate and the lake trail both work. The former Town entrance gives directions. The park permit still controls riding beyond the fence. Skate progress stays on the server.

## Rollback and packaging

- Open the same game URL with `?mainland=0` to use the pre-expansion world and original park entrance. Append `&mainland=0` if the URL already has a query. Reload each client being compared. No account conversion is needed. The assets remain in the same pack. The option changes the route, so it does not reduce download size.
- `?shared-world=0` and `?classic=1` retain their broader rollback behavior. Disabling required districts also skips the mainland. Native development checks still take explicit flags.
- Use the normal account Web build. It copies mainland.scn and groves.bin from [the pinned bake](../mainland_m2/release/) to the project root. The account host uses ground.bin and index.json. The staging step checks all four hashes. The host checks the survey and matches the manifest ID in the exported shell before enabling the extended map. Older shells without the marker stay on their previous route. Keep the Web package, server and Paintball worker on one revision.
- To revise the terrain, run the valley, coast bake and cook steps in [M3b](../mainland_m3b/README.md) using Godot 4.7.2. Replace all four files from one run and update their lowercase SHA-256 hashes in manifest.json. Recheck the ferry berth, pool, gates and coastal poses. Avoid committing any test profiles or generated accounts.

## Checks before integration

On the physical Lenovo, the combined c79a2ec and 18e5bb2 trial passed all 28 movement goals and the three-round online match. Both firing lanes were clear in all recorded rounds. Paintball averaged 49.5–49.7 FPS with a 54.5 ms worst active frame. The separate staged mainland check on b8d084e passed 24 walking goals per client, two approaches, both gates, a short ride and pool checks.

| Lenovo approach | Earlier combined trial | Staged mainland |
|---|---:|---:|
| First worst frame | 300.6 ms | 109.8 ms |
| Repeat worst frame | 159.5 ms | 72.8 ms |
| Lowest three-second FPS on first approach | 28.32 | 31.59 |
| WebGL shader compiles / links per approach | 4 / 2 | 0 / 0 |

These were separate visits with different packages. The final combined default and rollback were checked on desktop. The unmodified exported client sent a grounded mainland pose on normal launch and a legacy pose on rollback. Verify with `node browser-preview/test-world-launch.mjs`, `node browser-preview/test-shared-world-package.mjs WEB_DIR`, `node tools/mainland_m4/host.mjs tools/mainland_m2/release` and the native game/test_warehouse_parity.gd. Server tests also cover skate progress, neighborhood claims and restart. A full match and a full mainland sweep were not repeated on the final package.

## Optimization and playtest backlog

1. **First approach and retirement.** Instrument the layout, art and visit loads separately. The first 109.8 and 104.0 ms frames preceded the main node increase with unchanged WebGL counters. A staged Town return had a 102.2 ms eviction frame. Record the full approach so future changes cannot hide a stall just before activation.
2. **Memory and startup.** Settled graphics rose from 177.47 to 194.79 MiB and stayed there across two short returns, with 29 additional nodes. Check longer sessions including other activities. The 16.28 s local startup used a service worker. Measure a real first download separately.
3. **Other routes.** Profile Skyhill ridge (224.7 ms), outbound ferry (216.6 ms) and both ferry directions below 30 FPS in short windows. Recheck Woods exit (29.8 FPS) and grinding (28.5 FPS) over longer stretches. Ferry hull clearance passed 150 sampled poses with a 45.66 cm minimum on the desktop survey.
4. **Controls and visibility.** Check physical gamepad and touch on both gates, the bowl and rails. Resolve nameplates covering Riley, trick controls over the rider, keyboard hints on touch and oversized overhead signs. Check oblique mural and badge clarity with the shared texture filters.
5. **Paintball.** Practice and online entry still have multi-second loading gaps (7.38 and 6.09 s). Town returns took roughly 2.5–2.7 s. Recheck the west camera retracting to first person, the east forklift edge, and manual cover use. Track the earlier 54–56 versus 49–50 FPS difference with a matched comparison before assigning a cause.

Local evidence folders are M6-acceptance/Luna-20270101-141316, M6-stage/Luna-20270101-144048 and M6-default. Keep future raw logs outside the source repository.
