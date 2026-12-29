# I1 · Snowbell geography survey

Desktop only. Run the survey in an empty folder outside the checkout. It creates a standalone
Godot project without Willowbrook autoloads, networking, account data or progress writes.
The game's root project ignores this tool directory. No generated meshes or Godot imports
belong in the checkout.

## Reproduce

Use Python 3 with NumPy and the Godot 4.7.2 console executable on PATH as godot.
From the repository root, choose an empty scratch folder in place of ../i1-survey.

```sh
python tools/island_i1/stage.py ../i1-survey
cd ../i1-survey
godot --headless --import
godot --headless --script res://survey.gd
python trial.py
godot --headless -- --test
godot --audio-driver Dummy -- --profile
godot --audio-driver Dummy -- --capture
godot
```

The last command replays the charter. Left and right change traces, up and down change playback speed,
Space pauses and Escape exits. The viewer follows prescribed paths. Helm controls, docking on foot,
passengers, rescue and shared network state belong to later milestones.

## Which coordinates to use

Keep the two original scene transforms in geography.json. X is east and Z south. Convert the map angles
to negative Godot Y rotations. The runway is the Snowbell origin. The selected reef center is the
transformed point (58, −81) in local XZ. The boundary belongs to surface boats only.
Town water is at −0.16 m. Translate Snowbell by +4.34 m and the reef by −0.16 m vertically.
Only procedural survey meshes and a charter pier, ferry and two existing boat models appear.
The underlying game scenes and course are unchanged.

The two excluded backdrops are zero-based peaks 1 and 2, skipped after the original random sequence.
The candidate dock center is (−35, −136) in Snowbell XZ, outside the circuit. Its short approach deck is
a marker. The connection to the plaza still needs design. The ferry crosses without blocking traffic.
The real blocked-off flight lesson, the race and the dive scene never run in this project.

## Reading the results

* inputs.json records source hashes and checkout HEAD. survey.json holds transforms, measured hull bounds,
  the original course frame samples and the submarine track. Original scene constants in model.gd,
  survey.gd and trial.py describe main 16baa78. Review those proxies if any inputs change.
* results.json and the CSVs record conservative distances on linear segments sampled at most 0.4 m apart.
  The open-water test wraps the hull in a circle, subtracts 0.2 m for interpolation and checks the straight
  berth against a box. The first two attempted turns were discarded. Use the third, turning farther inside.
* physics.json reports Godot Jolt overlap tests with the scaled offshore hull bounding box against fixed
  geometry, plus a camera ray at every pose. No dynamic simulation of speed, buoyancy or player input.
  A clear ray does not guarantee an unobstructed field of view. Sea-level obstacles still need real art checks.
* profile.json records four accelerated legs of 90 frames, after ten warm-up frames. Frame intervals use
  frame_post_draw. The regional build counter measures synchronous construction, excluding the first draw.
  Screenshots from --capture use a separate run. Restart in an empty staging directory for cold imports.
* Boat speeds are trial assumptions. The repeated stunt time integrates the current speed law in isolation
  at 120 Hz. The peak-speed constant gives an optimistic lower bound only. Takeoff, turns and docking add time.

## I2 · Take the helm

Complete staging through trial.py above, then run from the checkout root with Node 24 on PATH.
Replace GODOT_EXE with the path to the console executable. Use a fresh scratch directory for
each revision. The original survey remains the default scene.

```sh
node tools/island_i1/test_helm.mjs ../i1-survey
python tools/island_i1/play.py ../i1-survey GODOT_EXE
python tools/island_i1/play.py ../i1-survey GODOT_EXE --pair --smoke
python tools/island_i1/play.py ../i1-survey GODOT_EXE --channel
node game/network/browser/test_fishing_progress_preview.mjs game/network/browser/standalone-runtime
```

The launcher starts a temporary loopback host and stops it on exit. It uses no accounts.
Use --pair alone to play with a second window at the pier. Each captain starts on the
charter pier. Press E to board, hold S to reverse into open water, Space to brake, A/D to
turn and W to go ahead. H toggles the optional guide buoys. The small chart points north.
Return to the water 11–25 m south of the berth, within 10 m either side, slow below 2 m/s
and press E for dock assist. T calls a tow. F at the pier tests the berth cast or retrieves
the line. Esc closes the client. The screen controls also accept simultaneous touches.

Only the host advances the world. The client displays its poses, boundary response and
fishing state. The other charter streams out at 50 m and returns within 39 m. The ferry
is a visual crossing on the survey path. Boats, swimmers and the underwater launch are
outside the solid obstacle list. Test the real ladder, oxygen, divers, game ferry and
reconnect behavior again when connecting these systems. Only one crew can hold this helm.
The provisional I4 design lends one charter per crew, with an optional passenger.
Only launch and docking use a shared berth. Snowbell landing belongs to I3.

The deterministic tests drive discrete controls from local fixture positions and write
trials.json and helm.csv. The paired smoke test presses the client's touch regions and
writes captain.csv and angler.csv. The channel test starts at the pier and drives through
the ferry lane using live input messages. Its channel.csv includes ferry distance.
Use consecutive usec values for desktop frame intervals. Screenshot readbacks can stall
these traces. Add --timing to a trial for a separate CSV without screenshot readbacks.
No browser, tablet performance or live save conclusions follow from them.
