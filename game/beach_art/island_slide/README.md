# Island Slide
Original low-poly Blender artwork for the dry slide on Willowbrook Island. The asset includes the teal chute, timber ladder and lookout, and a concession shack with pennants, life ring and surfboards.

Rebuild from this folder with `blender -b --python build_beach_slide.py`. The scene positions the export at the center of the historic slide at its crest. The chute samples match `SLIDE_CHUTE` in `game/beach_layout.gd`; the original interactive approach, collision footprint, animation, timing and land exit are unchanged. The old third-party source stays in its original library, but is no longer instanced here.

Run from the project root: `godot --headless --path . --script res://game/beach_art/island_slide/test_beach_slide_art.gd`. Run without `--headless` and append `-- --capture` for an actual Beach render.
