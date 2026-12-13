# Firefly Woods · 30-species collection

The forked stand is on the orange tent side of Ember Camp. Each camper can take one net with E or gamepad X. Use I or Camp → Backpack, then Bug Net → Put Away or Equip. A packed net stays packed across visits. The ordinary backpack inventory and flight selection remain independent.

Wild insects forage between nearby perches. Even Tiptoe can alert one from the front. Stop until the leaves settle, then tiptoe closer as the bug looks away. An immediate running swing can trigger a dodge during the wind-up. Move to face an insect. A bright ring shows when the net can reach it. G, left click, right trigger and Sweep all start the same stroke. Shift, left bumper and Tiptoe toggle a quieter walk. The first two scares send an insect to a nearby perch and cost a leaf each. A third sends it out of the Woods. Wait for the last leaf to settle before trying again. Wild insects have no labels. The name and colors appear only after a saved catch.

The orange tent has a sign to the Town museum. Walk through the butterfly doors and choose My garden or use the guest book. The four visitor doors feature the open gardens with the most residents. At 120 residents, lifetime catches decide who ranks higher. The guest book still lists all eligible rooms. Backpack → Visitors opens and closes your room. Empty doors lead to the guest book.

Inside your own room, use E or Backpack → Bug Case, pick a species and select an individual marked Case. Move into room introduces that individual after saving. Four of each species can live here. For a fifth, use Choose a swap, pick the outgoing resident and compare both before pressing Swap. Return to Case also works on its own. Only Release outdoors removes an individual from the collection, with a separate confirmation. Use the butterfly gate or Backpack → Back to lobby to leave.

Press H, the left bumper or Invite bug to hold out a hand in any occupied garden. Pick a resident by color. A flyer comes on its own and a walker rides a leaf. The same resident returns after a few seconds or you can wave goodbye with E. The server allows one visit per camper and one camper per resident. Returning a resident or closing a room ends affected visits. Visit actions never write the visitor's collection. During Flight of Colors the same controls toss leaves and brighten the butterfly. Temporary invite collections last for the visit.

The 40 × 36 m conservatory has six gardens for 20 residents each. Inspect a resident or select Backpack → Find a resident to follow a gold trail. Ring the flower at the front of the pool with E to start Flight of Colors. The server shares this 14.4 second show only with the room's visitors. Its performers and light trails leave ownership and saves alone. All 30 species can live here, five per garden. The full-room test loads four examples of every kind outside the save store. Undiscovered species stay unnamed in visitor lists. After a catch, the Bug Case records the habitat and a pair of field notes.

Garden residents use the shared room clock and individual seeds. The walking sticks pause and sway on fallen branches, stags roll acorns and stretch their wing covers, and glasswings bank between the Blender flower cups. The cup positions in the catalog are shared by the model generator and the movement code. Rendering distance changes the level of detail. It does not change the route. Each moving willow petal has a single instance phase so its vertices wrap together.

## Rebuilding

Run these from the repository root with Blender 5.3, Godot 4.7.2 and Node 24.

```sh
blender --background --factory-startup --python-exit-code 1 --python game/firefly/bugs/build_bugs.py
blender --background --factory-startup --python-exit-code 1 --python game/firefly/bugs/build_species.py
blender --background --factory-startup --python-exit-code 1 --python game/firefly/bugs/build_garden.py
blender --background --factory-startup --python-exit-code 1 --python game/firefly/bugs/build_museum.py
blender --background --factory-startup --python-exit-code 1 --python game/firefly/bugs/build_gate.py
blender --background --factory-startup --python-exit-code 1 --python game/firefly/bugs/build_case.py
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 --script res://game/firefly/bugs/test_hunt.gd
godot --headless --path . --fixed-fps 60 --script res://game/firefly/bugs/test_garden.gd
godot --headless --path . --fixed-fps 60 --script res://game/firefly/bugs/test_roster.gd
godot --headless --path . --fixed-fps 60 --script res://game/firefly/bugs/test_lobby.gd
godot --headless --path . --fixed-fps 60 --script res://game/firefly/bugs/test_visits.gd
node game/network/browser/test_bugs.mjs
node game/network/browser/test_garden_load.mjs
```

Each GLB has named pivot meshes and paint slots. The net uses a SkeletonModifier3D after the shared walk and sprint clips. The grip is 18 mm along the wrist in unscaled walker space. The action clock runs independently of gait playback. The appearance seed drives the same model on the trail, in the net, in the close-up and in the room.

`game/network/browser/bug_catalog.json` holds the stroke points in walker-facing coordinates and the species heights. `bug_sites.json` holds three perches per site and the low cover footprints. Check both the server tests and the real Godot route after moving trees or tents. The browser server commits the specimen and receipt in one profile save before retiring the wild ID. Profiles only send their case to the owner. Room guests receive just the residents. The native solo path uses the local profile.

The catalog index is the saved kind. Append future entries and keep indices 0–2 for the original stick, stag and glasswing. The 27 additional rigs use named hinges and a packed paint index in vertex alpha. The same appearance, trip progress and warning state drive all clients. The trail keys are triples of normalized time, segment distance and lift. Reversals stay on the checked route. Both feeding implementations use smoothstep between keys. The room samples its own movement and prop positions from the shared clock. The test suite checks clock wrap and samples every joint.

Each of six areas has five species. The server picks among habitats with eligible sites and rolls a 5% chance for the rare pool. After 18 ordinary arrivals, the next one is rare. That history belongs to the shared forest. Native play uses the same rule. The forest has 90 sites and three dodge perches per site. Four to six insects are live across the entire forest. Every perch of the replacement must be at least 12 m from the latest escape, catch and migration. Ten retired sites are skipped. Set WILLOWBROOK_BUG_INTRO=1 on the local server to put just the first encounter by the orange tent for a teaching run. Use WILLOWBROOK_BUG_INTRO=trail for a head-on approach to a glasswing across the trail. Leave this unset for ordinary random placement.

The Blender conservatory exports seven vertex-painted batches with animated water and petals in the shader. `build_garden.py` runs `build_borders.py` to generate six window bed designs, wisteria, a lantern and a corner pot. Godot instances these nine meshes around the four walls, including 54 planted sections. Up to 18 nearby residents use detailed rigs. Sustained slow frames reduce that budget to six. At that setting, distant silhouettes alternate updates. Tracked bugs and hand visits get priority, up to the same 18-rig ceiling. Four seconds of fast frames restore the full budget. The room advances its animations once per rendered frame with accumulated physics time. Far silhouettes, the compass trail and the show lights use MultiMesh. The shared catalog sets garden coordinates and show duration. Keep the real species assignments within five per garden and rerun the full-room test when expanding the roster. Hand visits promote the original model within the same 18-rig budget. The shared clock continues to advance while it visits. On departure it rejoins its current route or the bell performance.

The browser receives the resident list on entry and acknowledges the owner and garden revision after applying it. Until acknowledged, the server keeps sending the list. A transfer, re-entry or explicit state refresh sends a new snapshot. Timers, visitors and performances continue between snapshots. The personal case has its own revision. The load test uses 16 disposable local accounts and checks one shared garden, four groups, individual visits, a simultaneous catch and a swap retried after restart.
