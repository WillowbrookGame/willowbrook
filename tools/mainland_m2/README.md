# M2 · Native mainland trial

Build on the M1 survey. Use Godot 4.7.2, Node 24, Python with NumPy 2.5 and Shapely 2.1.2. The compiler reads the tracked survey and the Firefly river, with no network or saved-world input. Run in a disposable imported copy of the checkout with an isolated native user directory. Keep all generated files outside the project. The trial is opt-in through a SceneTree driver and uses the real Town and SharedWorld.

## Run

Set DATA to the absolute path of an empty output directory. Replace GODOT with the engine executable and DATA with this path in the following commands. Run from the imported project's root.

    python -B tools/mainland_m2/bake.py DATA
    node tools/mainland_m2/survey.mjs DATA DATA/probes.json
    GODOT --headless --path . --script res://tools/mainland_m2/cook.gd -- DATA
    GODOT --headless --fixed-fps 60 --path . --script res://tools/mainland_m2/trial.gd -- DATA --town-stream --shared-world --cedar-grove

Use --rendering-method gl_compatibility --windowed --resolution 1152x648 --disable-vsync in place of --headless for desktop measurements. Leave --fixed-fps 60 for scripted routes. It fixes simulation steps and lets the renderer run uncapped. Report wall times, never inferred device FPS. Optional switches after --cedar-grove select a different task.

- --baseline times Town with the same entry point and no field.
- --views uses a separate survey camera and writes six PNGs in the parent of DATA. A camera jump and GPU readback can stall a frame.
- --play starts the real Town walker at Birch, facing the recreation approach. Omit --fixed-fps and --disable-vsync when playing. Use the usual walk and look controls. The lake path leaves the left side of the reserve. Quit to return to the normal game.

## Decisions and limits

The main ridges have trails with views over the watershed. Go around the steep crags. Leave open meadows, scattered rocks, forest patches and ponds. Match M1's permanent coast and four road kits. Use a separate flat pool infill over the future bowl until the park shell can support a player. Do not excavate an empty hole. The park itself remains separate until M4.

The field outside Town is a single persistent mesh with an independently removable pool section. Render triangles and Jolt use the same float32 vertices. The Node sampler reads those vertices and computes the same height and water depth by barycentric interpolation. It returns null in the Town cutout and beyond the shelf. The compiler checks that all interior edges pair exactly. Trail ribbons are part of the ground. Water level is −0.16 m with shallow stone fords. The outer water plane is biased down 3 mm to preserve the existing bay. It is a visual stand-in for M3b. Keep the existing Reef and ocean controls unchanged.

Only vegetation and small rocks page in and out. Two batches hold distant trees. Replace them with authored trees and solid trunks one 64 m cell at a time. Keep the ground resident even when loading stalls. The trial reuses Town's glider and personal jetpack and the board motion model. The only change in normal game source is allowing glider touchdown and runout on explicitly tagged terrain above the usual roof cutoff. No normal surface has this tag.

The fixture widens the native walker's bounds and installs the four street kits without account data, lets the Town floor keep its own ferry opening, and leaves the existing routes intact. It is for inspecting terrain, not a substitute for the connected housing, Woods, Skyhill, air or swim routes. M3a needs the live neighborhood stream, authored valley floor handoff and trail restrictions replaced in coordination with server positions. Test approaching districts from the rear, pets and peers, permissions, landings near structures, occupied lots, and reconnects. M3b connects the shallow shelf, creek and coast to existing water. M3c covers full perimeter and off-road play. Keep the original park route and skateboard ownership rules until M4 and M5.
