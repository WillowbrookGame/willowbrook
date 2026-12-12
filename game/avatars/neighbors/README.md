# Willowbrook residents

The [cast builder](../trail/source/build_neighbors.py) uses the [player kit](../trail/README.md), including its joint hierarchy, motion library and clothing geometry. The cast includes 15 regulars, 8 visitors and 3 sports teammates. Sam's interchangeable uniforms share one rig in [outfits](../outfits/README.md). Every other resident has one skinned mesh with a packed swatch texture. Each export carries only the clips its scene uses.

Authored rooms and the beach reference the GLBs in their layouts. Town assigns models in `town_npcs.gd`. Jobs and activities load their local choices through `instantiate_neighbor` in [the catalog](../catalog.gd). Only the three named bots use the jersey models. Player IDs and the six player assignments stay independent of these choices.

Rebuild from the project root with Blender 5.3 and Node. Pass role names after `--` for a partial build, for example `-- angler marina sam`. With no arguments the first command builds all 26 residents.

```sh
blender --background --factory-startup --python-exit-code 1 --python game/avatars/trail/source/build_neighbors.py
blender --background --factory-startup --python-exit-code 1 --python game/salon/styling_art/build_styling_kit.py -- --customer-only
godot --headless --path . --import
godot --headless --path . --script res://game/avatars/test_neighbors.gd
godot --headless --path . --script res://game/test_town_npcs.gd
```

The salon GLB holds just the brushable sections, hair tie and ponytail. Keep the three shape keys on each section when editing the hairstyle. The face and crown belong to the resident. The pier rod follows the right wrist using the palm center in the rest pose. Check both attachments in their scenes if you change the proportions.
