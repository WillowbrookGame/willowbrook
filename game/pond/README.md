# Willow Pond

The Blender shoreline, reeds, and flowering lily pads replace the former Town pond art. The stone bank leaves a clear walk on the nursery side. The old crossed boxes are replaced by a water boundary built from the same outline the Blender export uses. This is a scenery and collision update, not a new fishing spot; the Island ferry and fishing remain separate.

Build the editable Blender scene and regenerate the GLB:

    blender --background --factory-startup --python game/pond/build_pond.py -- <path-to-save-blend>

Godot attaches animated water to the named PondWaterSurface mesh. The local Pond launcher starts a separate profile beside the new pond; its -Verify flag checks the actual Town layout without touching player saves.

## Animated surface on Web

Web Town uses the same shoreline and a looping texture on a standard double-sided material. The 96 tiles follow the depth colors and shimmer in `pond_water.gdshader`. The wave speeds fit a 16-second loop. The material advances six tiles per second. The original shader still runs on native platforms.

After changing the pond mesh or the water colors, rebuild the Web resource from the project root with the imported GLB available.

    godot --headless --script res://browser-preview/bake_pond_water.gd

Commit `game/pond/pond_water_web.res` with the change. Check the first turn toward the pond in Chrome, then watch the shimmer and the edges near the lily pads. The pond preview test also checks that the baked surface matches the source vertices and triangles and that the texture advances.
