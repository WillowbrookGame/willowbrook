# Original Willowbrook home exteriors

| Tier | Native size (X, Y, Z) |
| --- | --- |
| Starter craftsman | 7 × 6 × 7 |
| Roomier cottage | 9 × 7 × 8 |
| Two-story family | 11 × 8 × 10 |

All three Blender files export facing +Z with Y=0 at grade and X/Z centered under the roof footprint. The centered front door is recessed from the foremost eave. Portal locations, house physics and driveways belong to their Godot scenes, not these models.

`HousePaint` is the only tintable MeshInstance3D and has one neutral siding material surface. Use a per-instance material override so changes do not affect other lots. Every roof, foundation, step, front door, shutter, frame, window and chimney is outside the siding mesh.

The exterior FrontDoor mesh contains the original panel, glass, trim on the leaf and knob. The porch lamps remain in DoorHardware and the other windows in Glazing. The matching interior export keeps these three pieces separate. Connected homes put the moving parts on one hinge, preserving the closed transform. Keep the door bounds aligned with the casing. The live view and entrance collision use these bounds.

Rebuild: `blender -b --python build_house_exteriors.py` in this folder. The Godot test `browser-preview/test-house-exteriors.gd` verifies actual imported bounds, entrance orientation and paint isolation; render in the viewport with the `-- --capture` script option.
For the matching closed interior doors, run `blender -b --python build_house_exteriors.py -- --interior-doors-only`. This exports the existing entrance part independently, without modifying the exterior models.
