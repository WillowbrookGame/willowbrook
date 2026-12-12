# Willow Pond

The Blender shoreline, reeds, and flowering lily pads replace the former Town pond art. The stone bank leaves a clear walk on the nursery side. The old crossed boxes are replaced by a water boundary built from the same outline the Blender export uses. This is a scenery and collision update, not a new fishing spot; the Island ferry and fishing remain separate.

Build the editable Blender scene and regenerate the GLB:

    blender --background --factory-startup --python game/pond/build_pond.py -- <path-to-save-blend>

Godot attaches animated water to the named PondWaterSurface mesh. The local Pond launcher starts a separate profile beside the new pond; its -Verify flag checks the actual Town layout without touching player saves.
