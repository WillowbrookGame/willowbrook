# Willowbrook fish

All 35 meshes, flank patterns, rigs and animation clips are original to this
project. The portraits in `../fish_thumbs/` are renders of these models.
The Quaternius dock and fishing rod credits remain in
[`../beach_art/beach-fishing/SOURCE.md`](../beach_art/beach-fishing/SOURCE.md).

## Model contract

- The exact GLB filename comes from `../fishing_game.gd`. The lowercase stem
  is the persistent species ID and portrait filename. Eight matching
  `WildlifeLanes` markers in `../scuba/reef_layout.tscn` use the case-sensitive
  stem. Their scale is the intended maximum dimension in metres.
- Each fish faces +Z, with Y up. Its neutral bounding box is centered at the
  origin and measures one metre along its longest axis. The same geometry
  serves the fishing line, the reef and the books.
- Each GLB contains one skinned mesh and a 256 × 128 embedded color map.
  The body uses mirrored UVs. Vertex colors tint the fins, face and extra
  features. The import script enables those colors and loops both clips.
- `Swim` sends a wave from the chest down the spine into the tail. `Catch`
  alternates quicker flicks with rests. Each pectoral fin has its own joint.
  The line follows the `Mouth` bone, including on fish with long bills.
  The anglerfish also has a `Lantern` joint.

## Rebuild

Use Python 3 with NumPy and Godot 4.7.2. Run from the project root.
The portrait pass needs a graphical renderer. To rebuild only selected
models, append their case-sensitive stems to the Python command.

```sh
python -B game/fish_art/source/build_fish.py
godot --headless --import
godot --script res://game/fish_art/source/render_portraits.gd
godot --headless --import
godot --headless --script res://game/test_fish_art.gd
```

Edit body profiles, fin cuts and motion in `source/build_fish.py`.
Flank markings live in `source/paint.py`. The writer in `source/glb.py`
packs the geometry, skin, hand-authored motion curves and paint into each GLB.
