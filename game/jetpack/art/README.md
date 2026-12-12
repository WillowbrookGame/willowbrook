# Skyhill Flight Research art

These original Willowbrook meshes are CC0-1.0. Run `python -B game/jetpack/art/build_range.py` from the repository root to rebuild the Academy grounds, skyline, turbine rotors, Star Circuit target and wearable jetpack. The script reuses the Skyhill palette exporter and geometry helpers. Keep the ledge boundaries in sync with `course.gd` and rotor positions in sync with `academy.tscn`. The jetpack shares a torso socket and exhaust spacing across all pilots.

The Blender kit can be rebuilt from `build_academy_assets.py`, which creates named collections and exports one GLB per model. The runtime copies batch opaque parts by material; glazing remains separate. The shader-free metal, painted panels and striped concrete are intended to work in the Godot Web export as well as natively.

```text
blender -b -t 2 --python game/jetpack/art/build_academy_assets.py -- game/jetpack/art Academy-Assets.blend
```

The hangar, terminal, boarding decks, guarded approach, cabin, survey drone, range gates, landing pads, approach stripes, layered ridges and trees are Blender meshes. Cables, jet exhaust and the hover boundary are dynamic guides rendered by the game. No collision geometry or scoring thresholds are imported from Blender: keep the walkable ledges and approach courses in sync if moving their meshes. The roof profile in `hangar_roof.gd` matches the Blender hangar profile. Rebuild one model by adding `--only <asset-name>` after the output directory.
