# Reef avatar rigs

The six active divers live under `game/avatars/trail`. Their `-dive.glb` variants wear matching navy and aqua wetsuits. The two fins mount to the ankles and the twin tanks mount to the torso. The regulator follows the head. The [Dive Shop](../SHOP_EDITING.md) uses the same equipment meshes.

To regenerate only the six dive variants, run this from the repository root with Blender 5.3.

```shell
blender --background --factory-startup --python-exit-code 1 --python game/avatars/trail/source/build_players.py -- --dive-only
```

## Legacy fallback rigs

This directory also contains dive-only variants of the original 20 Kenney Mini Characters 2.0 (CC0). The original models, avatar IDs and land animation clips are unchanged. Each variant adds two knees and two ankles, reweights just the legs, and references the existing shared Kenney palette. Godot applies the same flutter animation to all these rigs and attaches fins to the ankle sockets.

To regenerate these fallback models, run this from the repository root with Blender 5.3.

```shell
blender --background --factory-startup --python-exit-code 1 --python game/scuba/rigs/build_dive_rigs.py
```

Open the project in Godot once to import the GLBs, then run the Reef tests.

```shell
godot --headless --path . --script res://game/scuba/test_scuba_roster_flutter.gd
godot --headless --path . --script res://game/scuba/test_dive_fin_fit.gd
godot --headless --path . --script res://game/scuba/test_dive_breathing_gear.gd
godot --headless --path . --script res://game/scuba/test_scuba_route.gd
```

See [the character license](../../KENNEY-CHARACTER-LICENSE.txt) and [project asset credits](../../../THIRD_PARTY_ART.md).
