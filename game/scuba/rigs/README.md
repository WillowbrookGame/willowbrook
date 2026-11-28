# Reef avatar rigs

These are dive-only variants of the 20 selectable Kenney Mini Characters 2.0 (CC0). The original models, avatar IDs and land animation clips are unchanged. Each variant adds two knees and two ankles, reweights just the legs, and references the existing shared Kenney palette. Godot applies the same flutter animation to all these rigs and attaches fins to the ankle sockets.

To regenerate after changing the roster, run this from the repository root with Blender 5.3:

```shell
blender --background --factory-startup --python-exit-code 1 --python game/scuba/rigs/build_dive_rigs.py
```

Open the project in Godot once to import the GLBs, then run the Reef roster test:

```shell
godot --headless --path . --script res://game/scuba/test_scuba_roster_flutter.gd
```

See [the character license](../../KENNEY-CHARACTER-LICENSE.txt) and [project asset credits](../../../THIRD_PARTY_ART.md).
