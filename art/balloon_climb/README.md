# A Sky Full of Wonders

The two editable Blender galleries each contain 15 collections. Each landmark, companion, or flock is an individual mesh with a painted corner color attribute called `Pigment`. The gallery uses meters, positive Z up and negative Y forward. The Godot scenes use GLB with Y up. Only the jump course has collision.

## Generate the art

From the Godot project root with Blender 5.3, run the commands below. The first command creates **Sky Gallery.blend** one directory above the project. The second bakes the panoramic skies. The third paints the deck surfaces. The last Blender command packs those surfaces and the 66 equipment meshes into **Flight Works.blend** beside the first gallery. Back up any hand edits to these two files before regenerating them. The game exports go to `game/balloon_climb/art`. No external textures or third-party models are needed.

```powershell
$blender = 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe'
& $blender --factory-startup -b --python-exit-code 1 -P art/balloon_climb/wonders.py
& $blender --factory-startup -b --python-exit-code 1 -P art/balloon_climb/horizons.py
& $blender --factory-startup -b --python-exit-code 1 -P art/balloon_climb/treads.py
& $blender --factory-startup -b --python-exit-code 1 -P art/balloon_climb/works.py
godot --headless --script res://art/balloon_climb/pack_skies.gd
godot --headless --import
```

To export a saved hand-edited copy, preserve the collection names, gallery placements, object prefixes, custom `art_role` properties and the active vertex color layer. Edit the geometry in Edit Mode. New faces should be vertex painted. Re-export with the following command, then reimport in Godot.

```powershell
& $blender --factory-startup -b '../Sky Gallery.blend' --python-exit-code 1 -P art/balloon_climb/wonders.py -- rebake
& $blender --factory-startup -b '../Flight Works.blend' --python-exit-code 1 -P art/balloon_climb/works.py -- rebake
```

## Town takeoff

The original panoramas live in `art/balloon_climb/skies`. Run `pack_skies.gd` after baking them. It packs each sky into eight overlapping WebP strips in one Godot resource. At runtime the game decodes one strip per frame, discards the guard pixels, then uploads a single texture.

To rebuild the silent eight-second takeoff, render the 240 frames with a graphics context, then encode them with Blender. Use an output folder outside the Godot project. From the project root in PowerShell, with `$blender` defined as above, run

```powershell
$frames = Join-Path (Resolve-Path ..) 'prologue-frames'
godot --rendering-method gl_compatibility --resolution 1536x720 --audio-driver Dummy --disable-vsync --path . --script res://art/balloon_climb/prologue.gd -- $frames 1
& $blender --factory-startup -b --python-exit-code 1 -P art/balloon_climb/encode_flight.py -- $frames
```

The web build copies `browser-preview/balloon-flight.mp4` and `balloon-takeoff.js` next to the game. The browser prepares the 1024 × 480 clip near the basket. The illustrated balloon serves as a fallback when playback is unavailable and stays still for reduced motion. When the player boards in Town, the camera pulls away from a still of the opening shot. The climb renders the player, platform groups and panorama in separate frames under that cover. No climb shaders run during Town startup. The movie plays once at 30 FPS after the expensive draws. The **Start climbing** button appears as soon as the world settles. A click, tap, Space, E or Enter starts early, otherwise the film runs to the end.

The deck surfaces, Blender equipment and animated landmarks share `pigment.gdshader`. The material uniforms select which painting steps run for an entire draw. The deck uses vertex pigment and the tread atlas, equipment uses the linear colors baked in Blender, and distant props add haze and optional motion. Check all three when changing the shader.

## Runtime details

- The authoring scripts are outside the runtime and marked with `.gdignore`. The game uses GLBs, panoramic skies and a shared 2048 × 2048 surface texture. Blender casts short occlusion rays and sunlight rays while baking colors. There are no dynamic shadow maps on the landmarks.
- `sky.gd` places the models beside the course and gives them independent movement. A vertex shader moves tails, jellyfish tendrils and rocket exhaust. A separate pivot turns the windmill. The same GLB resource can serve adjacent legs.
- A single sphere draws an opaque sky. Its UVs match the nonlinear angular sampling in `horizons.py`, with more texels in the forward view. Keep the mapping in both files in sync. Godot holds one panorama and at most one neighbor during a transition.
- In Flight Works, the swatches preview the atlas. Change the patterns in `treads.py`. The 4 × 4 grid reserves 10 pixels on each side of each tile. Match the inset in `treads.gd`. Preserve the centers and axes of rotating parts. Each deck base spans a nominal four meters on both horizontal axes. Fit it below the top at Z = 0.
- `works.gd` groups repeated bases and flag corners per leg with MultiMesh. Moving platforms carry their bases, paint and signs as a unit. The visible pendulum pivots, sweepers and gate posts use the same transforms as the hazards.
- `decks.gd` adds region emblems, edge trim and signs in the deck mesh. A pair of chevrons marks launchers and boost pads. A crack warns of a breakaway surface. A double arrow marks moving shuttles and an hourglass marks timed ice.
- Run `godot --headless --script res://game/balloon_climb/test_works.gd` to check kit coverage and base fit across the full course.
- Test the first four flags with friends joining, jump across flag 12, and climb from 48 to the jump bay on the tablet after changing the art. Check the sky facing both ways, then take the skydive and walk back into Town.

## Starfall

The HALO bay, flight crew, solar gates and parachute share the climb’s painted enamel. Rebuild **Starfall.blend** and four small GLB kits with Blender 5.3. The procedural planet and galaxy are separate textures. Run from the project root.

```powershell
& $blender --factory-startup -b --python-exit-code 1 -P art/balloon_climb/blue_hour.py
& $blender --factory-startup -b --python-exit-code 1 -P art/balloon_climb/starfall.py
& $godot --headless --path . --import
$frames = Join-Path (Resolve-Path ..) 'drop-frames'
& $godot --path . --rendering-method gl_compatibility --resolution 1536x720 --disable-vsync --script res://art/balloon_climb/drop_film.gd -- $frames 1
& $blender --factory-startup -b --python-exit-code 1 -P art/balloon_climb/encode_flight.py -- $frames drop
& $godot --path . --rendering-method gl_compatibility --resolution 1024x480 --disable-vsync --script res://art/balloon_climb/drop_film.gd -- $frames 0
```

The final command renders the preflight background and 48 transparent bear poses. The browser steps through the sheet at 20 fps on a 2.4-second loop. Keep the camera, crop and first pose aligned with the film. The bay, wave and silent movie load at the summit. The interactive scene uses the game camera, live player and shared meshes. The offline frames and Blender scene stay outside the game download.

### Parachute fit

The two risers run from the pack clips at X ±0.22, Y 0.75, Z 0.43 to the gold buckles outside the pilot’s shoulders. The suspension lines fan out from those buckles. Keep the clip midpoint in `dive_art.gd` aligned with `foil()` in `starfall.py`. Both the live wing and the bear’s wing pivot about this point. Run the four routes in `test_dive.gd` after a fit change to check the left and right attachments while banking. Re-render the main flight after changing the sail. The separate idle loop only needs rebuilding if its opening pose, bear or bay changes.
