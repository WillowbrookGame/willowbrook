# Firefly Woods

Walk to the first cross street by the musical keys and follow the sign east between the homes. Use the normal Town interaction at the arch. Walk back through the south clearing to return. The same keyboard, mouse, gamepad and touch controls work in both scenes.

Find four striped paddles, one at a time, and fit them at the mill's short south pier. Ask the mill for a clue when empty-handed. Friends can carry different paddles simultaneously. The last one starts the wheel and the firefly flight. Explore the hollow behind the falls, the foxes, campfire, spring mushrooms, wishing tree and treehouse zipline. The carried paddle straps to the character's back and stays there during the two-handed zipline ride. The wheel tracks ownership for this visit only.

## Editing

Open `woods.tscn` for the landmarks, spawn, ladder, wire and pickup markers. In the editor the scenery uses the GLB geometry. Play the scene to see the twilight materials, trees, paths, creek and collision, which are assembled in `forest.gd`. Keep the mill's wheel over the creek and the bridge on the Z axis. The south pier interaction is four metres south of the mill pivot. If moving a paddle or the pier, update `../network/browser/woods_route.json` to match the markers. It is read by both the server and Godot. The Town arch is an instance in `../town.tscn`.

All new meshes and sound are original. Run `python game/firefly/build_woods.py` from the project root to rebuild the GLBs and ambience using the Python 3 standard library. Bell notes are synthesized in Godot. Coloured vertices, shared materials, instanced vegetation, a single firefly batch and flat water replace per-object light and shadow passes.

## Checks

Run these after importing the project with Godot 4.7.2.

```sh
godot --headless --path . --fixed-fps 60 --script res://game/firefly/test_woods.gd
node game/network/browser/test_woods.mjs
```

For a visual pass omit `--headless` and append `-- /absolute/path/to/existing/screenshot/folder`. The Godot test uses an unsaved character and checks both zipline grips for every multiplayer avatar. The browser test uses two disposable WebSocket clients. Leaving releases a carried part. The shared project resets when nobody remains in the woods.
