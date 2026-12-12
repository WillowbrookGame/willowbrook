# Starter Skateboard

Original Willowbrook art made in Blender. No external model or texture. The maple deck, two trucks, and four wheels form one board, but the quest can use them as three independent pickups.

- `starter_skateboard.tscn`: assembled board, facing **-Z**, with its origin at wheel-contact height. Each wheel owns a separate axle-centered node (local X is the spin axis). Nose and foot markers are starting points for fitting the future rider pose, not a rider rig.
- `deck_pickup.tscn`, `trucks_pickup.tscn`, `wheels_pickup.tscn`: stand-alone visual pickup sets with their origins on the placement surface. No interaction, collision, or save data is built into these models.
- The same assembled model and three sets are visible on the **workbench** in the existing skate park walkthrough. They are display-only in this preview.
- `blender_source/starter_skateboard.blend` has editable meshes and assembly collections. `build_starter_board.py` rebuilds the source and exports the three reusable GLBs. To rebuild from scratch, pass that script to Blender with `-b --factory-startup --python-exit-code 1 --python`. Regeneration replaces the three GLBs and the source .blend, so do not run it over manual edits you want to keep. Godot ignores the Blender source directory; opening the game does not require Blender.
