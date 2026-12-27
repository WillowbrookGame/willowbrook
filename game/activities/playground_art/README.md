# Willowbrook playground kit

Original, compact Blender assets in the same oak, green enamel and warm gold as the village furniture. The Town scene owns the ride transforms, physical bounds, animation pivots and boarding positions. The exported swing and seesaw moving pieces are deliberately separate from their fixed frames; the chute follows the original measured rider path. The sandbox is decorative.

Regenerate from the repository with Blender 5 or later:

    blender --background --factory-startup --python game/activities/playground_art/build_playground.py

The colored landing pads are a material on the original plaza mesh. No additional physics bodies are created.

## Baked playground surface

Town uses `playground_surface.png` on a standard material. The offline bake evaluates the original pad, border and speckle pattern once, at 50 texels per meter. The original shader remains available for visual comparison. The game does not load it for the playground.

To rebuild the texture, run Godot from the project root, then let the project import the changed PNG.

    godot --headless --script res://browser-preview/bake_playground_surface.gd

The top face of the 21 × 16 m BoxMesh runs from (2/3, 1) to (1/3, 1/2) in UV space. The material scales by (-3, -2) and offsets by (2, 2) to map that face onto the full image. Leave texture repeat at its default so the renderer can reuse the same shader variant as other Town props. Check the slide, swing and seesaw positions after any layout changes.
