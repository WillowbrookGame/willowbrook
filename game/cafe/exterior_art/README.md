# Sunny Café exterior

Original Blender model built for Willowbrook. Run `blender -b -P game/cafe/exterior_art/build_sunny_cafe.py` to regenerate the texture-free glTF. Add `-- --save-blend` to save an editable copy in the ignored art-source directory. Front faces Godot -Z. The existing café door, Town return, kitchen and job code retain their positions and behavior.

The higher and lower flat roofs have explicit collision in Town. Keep these authored colliders when carrying the art into the Christmas branch; omit the generic roof bake for SunnyCafe there so overlapping surfaces do not compete. The flight branch and live server are not changed by this preview.

Local Windows preview: `& "$HOME\Open-Willowbrook-Sunny-Cafe.ps1"` (street), or add `-Aerial` for the alternate camera, `-Probe` for the physical roof and door checks, or `-Capture` for both views.
