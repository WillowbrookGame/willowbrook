# General Store interior kit

Use Blender's background mode to regenerate the original vertex-colored kit:

    blender -b -P game/store/interior_art/build_general_store_interior.py

The GLB contains 13 named single-surface meshes sharing one vertex palette, with no texture files or added live lights. The fixture roots in room_layout.tscn still own placement and collision. The kit mounts on those roots at runtime. Floorboards and the open-backed ceiling are visual only; the original shell retains walk and camera collision. Parcel wayfinding stays parented to the existing pickup, without moving the parcel or changing the delivery state.

On WorleyDT, run the Store Interior preview launcher. It opens the real Town Store on a disposable profile already eligible for furniture and delivery; it does not use the regular save.
