# Firefly Woods

Walk to the first cross street by the musical keys and follow the sign east between the homes. Use the normal Town interaction at the arch. Walk back through the south clearing to return. The same keyboard, mouse, gamepad and touch controls work in both scenes.

Find four striped paddles, one at a time, and fit them at the mill's short south pier. Ask the mill for a clue when empty-handed. Everyone has a personal set. Friends can pick up the same paddle together and see each other carrying it. Fit all four yourself to start your wheel and the firefly flight. Explore the hollow behind the falls, the foxes, campfire, spring mushrooms, wishing tree and treehouse zipline. The carried paddle straps to the character's back and stays there during the two-handed zipline ride. Fitted paddles are saved when you install them. Leave with an unfitted paddle and it returns to its hiding place. Come back after completing the hunt to replay the lanterns at the mill.

## Using the unlock

Call `woods_hunt_complete()` on a map to show or hide activities for the current player. Browser activities must also check `hasCompletedPaddleHunt(p.profile)` from `../network/browser/woods.mjs` on the server before granting access. The server sends completion only to the owner. Native players use their own local profiles even in a multiplayer game. An invite-only browser guest without a saved account keeps progress for that connection.

The first four bits of `woodsPaddles` on the account or `woods_paddles` in the local profile correspond to camp, grotto, willow and treehouse, in that order. Keep those indices stable. Completion requires all four bits. The previous shared activity saved no individual credit, so existing players begin at zero.

## Editing

Open `woods.tscn` for the landmarks, spawn, ladder, wire and pickup markers. In the editor the scenery uses the GLB geometry. Play the scene to see the twilight materials, trees, paths, creek and collision, which are assembled in `forest.gd`. Keep the mill's wheel over the creek and the bridge on the Z axis. The south pier interaction is four metres south of the mill pivot. If moving a paddle or the pier, update `../network/browser/woods_route.json` to match the markers. It is read by both the server and Godot. The Town arch is an instance in `../town.tscn`.

All new meshes and sound are original. Run `python game/firefly/build_woods.py` from the project root to rebuild the GLBs and ambience using the Python 3 standard library. Bell notes are synthesized in Godot. Coloured vertices, shared materials, instanced vegetation, a single firefly batch and flat water replace per-object light and shadow passes.

## Checks

Run these after importing the project with Godot 4.7.2.

```sh
godot --headless --path . --fixed-fps 60 --script res://game/firefly/test_woods.gd
node game/network/browser/test_woods.mjs
```

For a visual pass omit `--headless` and append `-- /absolute/path/to/existing/screenshot/folder`. The Godot test uses an unsaved character and disposable profiles. It verifies persistence, the unlock, both zipline grips on every avatar and the return to Town. The browser test checks two disposable accounts picking up the same paddle, independent progress, failed saves, retries and a server restart.
