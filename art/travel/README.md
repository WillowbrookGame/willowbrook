# Travel loops

Open [the preview](../../browser-preview/preview-travel.html) locally and use the
arrow keys or destination menu. The preview runs indefinitely. In the game the
overlay closes on the destination's first draw, even mid-loop.

The live stage in `game/travel/flight.gd` shares the Balloon Climb sky and
vertex painting. `pilot.py` builds a separate articulated bear, an empty
basket and a wider glider frame using the Balloon Climb and Skyhill art tools.
`game/travel/pilot.gd` poses the bear with independent hands, feet, eyes and
head. `action.gd` handles the six vehicle and activity shots. Each shot uses a
four-second phase. Desktop renders it in a separate viewport. The browser
plays a silent render so the single-threaded game can load at the same time.
Web builds copy the clips and their first frames separately from the game pack.

## Rebuilding from the repository root

Use Blender 5.3, Godot 4.7.2 and a scratch directory outside the project.
The first two commands are only needed to rebuild and import the meshes.

```sh
blender --factory-startup -b --python-exit-code 1 -P art/travel/pilot.py
godot --headless --path . --import
godot --path . --audio-driver Dummy --disable-vsync --resolution 128x128 --script res://art/travel/render.gd -- /tmp/travel 1
blender --factory-startup -b --python-exit-code 1 -P art/travel/encode.py -- /tmp/travel
```

Append the same space-separated shot keys to the render and encode commands to
update a subset. For a quick look, render with stride 30 instead of 1 and skip
encoding. The renderer saves one sample per second at that stride.

`godot --headless --path . --script res://game/test_travel.gd` checks the
routes, blinks, motion across 120 frames, loop seams and asset pairs. Run
without `--headless` to test round trips from Town to Sunny Cafe and Air Mail
Dash. The postal garage shares the courier plane shot with the Airfield.

Use `node browser-preview/test-travel.mjs WEB_ROOT PLAYWRIGHT_INDEX CHROMIUM_EXE`
to exercise all 20 clips in an exported shell, including fallback, retry,
reduced motion and cleanup.
