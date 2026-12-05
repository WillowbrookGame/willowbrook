# Skyhill Flight Research Blender kit

These original Willowbrook meshes are CC0-1.0. The editable source can be rebuilt from `build_academy_assets.py`, which creates named collections and exports one GLB per model. The runtime copies batch opaque parts by material; glazing remains separate. The shader-free metal, painted panels and striped concrete are intended to work in the Godot Web export as well as natively.

```text
blender -b -t 2 --python game/jetpack/art/build_academy_assets.py -- game/jetpack/art Academy-Assets.blend
```

The hangar, terminal, boarding decks, guarded approach, cabin, jetpack, survey drone, range gates, landing pads, approach stripes, layered ridges and trees are Blender meshes. Cables, jet exhaust and the hover boundary are dynamic guides rendered by the game. No collision geometry or scoring thresholds are imported from Blender: keep the walkable ledges and approach courses in sync if moving their meshes. The roof profile in `hangar_roof.gd` matches the Blender hangar profile. Rebuild one model by adding `--only <asset-name>` after the output directory.
