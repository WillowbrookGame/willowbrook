# Little Nursery potting shift

In Town, get hired by the nursery lead. The local preview launcher skips hiring and starts at the same bench with an isolated save. Press E (or the usual Town interact control) at the potting bench. Drag pot to mat, work soil, seed and water into the pot, then slide it to the order tray for 1 Star. There is no timer. On a controller, D-pad/left stick selects props or drop targets and A picks up/drops; B leaves. Keyboard uses Left/Right, Enter and Esc.

Godot retires the old watering route, including active shifts, but keeps prior earnings, job membership, tuition history, and the separate Community Garden starter. Signed-in browser orders pay to the account after the server confirms the sequence and tray handoff. The classic standalone 3D implementation is unchanged. The Little Nursery uses original Blender models for the greenhouse, courtyard, display plants, workbench and tools. Godot keeps the gameplay anchors and collision shapes separate; the Community Garden art is shared and untouched.

Run the preview launcher with -Verify for the Town interaction and save regression.

### Art source

The editable Blender project has one collection per asset. The full nursery opens on its own; enable the other collections in the View Layer to edit the individual tools. The authored source can also be rebuilt from the deterministic script, for example:

    blender --background --factory-startup --python game/nursery/art/build_nursery.py -- <path-to-save-blend>

The script exports each GLB with its own local origin and groups meshes by material. Only scenery and the visuals attached to existing interaction anchors have changed.
