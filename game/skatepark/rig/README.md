# Skate rider rig

The preview rider is derived from the project's male-a Kenney Mini Characters 2.0 (CC0) dive variant. This version retains its knees, ankles and original palette, and adds elbow and wrist bones with separate forearm and hand weights. The shared avatar roster and dive GLBs are untouched. Godot poses the rider for skating and grips; the wipeout solver uses separate upper arms, forearms and elbow hinges.

To rebuild, run this from the checkout root in Blender 5:

```sh
blender --background --factory-startup --python-exit-code 1 --python game/skatepark/rig/build_skate_rig.py
```

Import the rebuilt GLB in Godot before running the preview. See the [character license](../../KENNEY-CHARACTER-LICENSE.txt).
