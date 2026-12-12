# Willowbrook Shuttle

Original Blender-authored passenger launch for the Town and Island ferry landings. Rebuild the bundled GLB with:

    blender --background --factory-startup --python-exit-code 1 --python build_willowbrook_shuttle.py

The opaque vertex-painted mesh uses four draw batches, 5,876 triangles and no textures. Godot uses meters: +Z is forward, the fixed port opening is at x=-1.48 and centered on z=-4.80. Its deck lip is y=.554. Compare these dimensions to DECK_ENTRY in ferry_landing.gd if changing the hull.

The single moving gangway belongs to the dock. Its own collider allows approach right up to the lip; only the deliberate interaction starts the cinematic. The avatar clears the opening before the gangway folds; the hull waits for it to stow. The physical/network player stays at the departure point until a normal scene handoff.

The older CC0 Innerscene files remain in the source tree for provenance/older checkouts. The live ferry no longer loads them.
