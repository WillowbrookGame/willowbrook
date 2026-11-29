# Skate rider rig

Each skate rider is derived from its matching Kenney Mini Characters 2.0 (CC0) dive variant. The generated rigs retain knees, ankles and the original palette, and add elbow and wrist bones with separate forearm and hand weights. The park and Town use the selected account avatar while skating, and other players see that same character. The shared avatar roster and dive GLBs are untouched. Godot poses the rider for skating and grips; the wipeout solver uses separate upper arms, forearms and elbow hinges.

To rebuild, run this from the checkout root in Blender 5:

```sh
blender --background --factory-startup --python-exit-code 1 --python game/skatepark/rig/build_skate_rig.py
```

Append `-- female-b robot` to rebuild only those presets. Import the rebuilt GLBs in Godot before running the preview. See the [character license](../../KENNEY-CHARACTER-LICENSE.txt).
