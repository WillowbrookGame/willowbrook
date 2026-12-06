# Pet Vet exterior
Original, texture-free low-poly model. Use Blender in background mode:
`blender -b --python game/vet/exterior_art/build_pet_vet.py`
Pass `-- <glb> [editable.blend]` to choose outputs; keep editable Blender files outside Godot imports.
Model is in metres with the entrance facing Godot +Z and centred over the original Vet Town portal.
The Town scene owns wall-aligned collision, lettering and walk-up; the existing Vet treatment area and activity are unchanged.
