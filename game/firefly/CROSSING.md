# Town to Firefly Woods • Desktop prototype

Branch `codex/town-ember-camp` extends the first bend (`2043982`, based on `b23798b`) to Ember Camp. Use only a local preview with disposable accounts.

## Try it

Append `?woods-trail=1` to the root of a local Web Preview, or pass `-- --woods-trail` to Godot when running Town. Use `?classic=1` on Web or omit the native option to restore the original interaction at the arch.

Walk east from the Green along the street at Z = −12. Go through the Firefly Woods arch on foot. Turn left at the Ember Camp sign and follow the path toward the tents. Stop by the lanterns and wait for Maple to approach. Use **Pet Maple**. Turn around, take the right at the fork and walk home. Reverse under the arch to test the zone change.

Going straight past the fork retains the original Firefly Woods action. Use it for the mill, wheel repair, sleeping, roasting and other activities beyond this prototype. It still loads the complete scene and its original spawn. The left fork runs in Town without a second full map or a new download.

## What the prototype exercises

- The existing Town floor extends beyond the arch. Only a narrow opening admits a walker. The same player, camera, HUD and pet actors stay in the same scene. The main corridor ends 16 m past the gate. A side path leads to the Woods fire at (−19, 13) in the original Woods coordinate system.
- Within 32 m the client reads the existing woodland kit, builds a ground strip, adds firs and places detail on successive rendered frames. It moves the decorative treeline behind the path. Beyond 45 m it restores the backdrop and frees the strip. The gap between the two distances avoids repeated work on reversals.
- Within 22 m the campsite builds in four more steps. It uses the original camp model, shared tent and bench collisions, Maple and the fire ambience. The animated fire uses the two-colour flame from the woodland kit. The full scene retains its own shaders.
- The browser consumes the normal camping snapshots and sends the existing pet action. The feedback waits for the server cue. Native play passes the player's Woods coordinates to the existing solo simulation. No new reward, progress or server endpoint is involved.
- Scenery preparation has no multiplayer side effects. At the arch, the bound session changes between Town and Woods. The gate transform maps poses to the existing Woods coordinates and back. Players in distinct zones disappear from one another until both are on the same side. Only nearby Woods peers on the trail and in the clearing appear in the entrance view. The server and save formats are unchanged.
- If the trail is late or unavailable, the original travel action stays available. Default travel and the complete Woods scene remain intact.
- `FireflyCrossing.stats()` reports construction time per step in microseconds, loads, drops, crossings and fallback uses. The work runs on the main thread in Web. Measure first draws separately. These timings exclude later rendering and GPU work.

## Repeatable desktop checks

Use Godot 4.7.2 in a disposable, imported project copy. From its root, run

```sh
godot --headless --fixed-fps 60 --script res://game/firefly/test_crossing.gd -- --woods-trail
godot --headless --fixed-fps 60 --script res://game/firefly/test_woods.gd
godot --headless --fixed-fps 60 --script res://game/test_town_festival.gd
node game/network/browser/test_woods.mjs
node game/network/browser/test_camping.mjs
```

In a desktop Web preview, compare the same approach, first turn, return and five round trips. Count slow frames and check that the strip is released. Watch two clients walk through, disconnect one and rejoin from Town. Use the original trip into the complete Woods as a separate timing. The prototype reaches a much smaller destination.

## Open questions

- Looking through the gate from the bend can still submit roughly 1,000 draw calls. A temporary 58 m camera limit reduced that to about 207 but visibly cut the road off at the skyline. Keep the normal camera range. Try lower-detail distant streets when streaming Town.
- The first use of a material can stall even when its scenery takes only milliseconds to construct. Check the approach, arch, camp turn and reverse turn independently on the Lenovo when available. Desktop measures do not establish a tablet frame rate or graphics memory limit.
- The prototype keeps Town resident. It does not shrink the initial download, speed up the initial Town build or guarantee a faster trip to the campsite. The next connection to the mill will need to preserve the position, activity state and view without reloading the entrance.
