# Firefly Woods · first playable

The forked stand is on the orange tent side of Ember Camp. Each camper can take one net with E or gamepad X. Use I or Camp → Backpack, then Bug Net → Put Away or Equip. A packed net stays packed across visits. The ordinary backpack inventory and flight selection remain independent.

Move to face an insect. A bright ring shows when the net can reach it. G, left click, right trigger and Sweep all start the same stroke. Shift, left bumper and Tiptoe toggle a quieter walk. The first two scares send an insect to a nearby perch and cost a leaf each. A third sends it out of the Woods. Wait for the last leaf to settle before trying again. Wild insects have no labels. The name and colors appear only after a saved catch.

The temporary walk-in museum is just west of the tent. Use the door to choose your room or a friend's. Open the Bug Case inside your own room to introduce a resident. Four of each kind can live here. A fifth stays in the case until you choose a swap or release it. Walk to the door at the far end to leave. Invite collections are temporary.

## Rebuilding

Run these from the repository root with Blender 5.3, Godot 4.7.2 and Node 24.

```sh
blender --background --factory-startup --python-exit-code 1 --python game/firefly/bugs/build_bugs.py
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 --script res://game/firefly/bugs/test_hunt.gd
node game/network/browser/test_bugs.mjs
```

Each GLB has named pivot meshes and paint slots. The net uses a SkeletonModifier3D after the shared walk and sprint clips. The grip is 18 mm along the wrist in unscaled walker space. The action clock runs independently of gait playback. The appearance seed drives the same model on the trail, in the net, in the close-up and in the room.

`game/network/browser/bug_catalog.json` holds the stroke points in walker-facing coordinates and the species heights. `bug_sites.json` holds three perches per site and the low cover footprints. Check both the server tests and the real Godot route after moving trees or tents. The browser server commits the specimen and receipt in one profile save before retiring the wild ID. Profiles only send their case to the owner. Room guests receive just the residents. The native solo path uses the local profile.

The three prototypes roam all six areas. The forest has 90 sites and three dodge perches per site. Four to six insects are live across the entire forest. Every perch of the replacement must be at least 12 m from the latest escape, catch and migration. Ten retired sites are skipped. Set WILLOWBROOK_BUG_INTRO=1 on the local server to put just the first encounter by the orange tent for a teaching run. The full rarity distribution, other species, Town exterior, public directory controls, performance tiers and Flight of Colors belong to later milestones.
