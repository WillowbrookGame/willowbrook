# M3c · Desktop traversal and recovery

Run with an isolated native project and empty APPDATA and LOCALAPPDATA. Use the [M3b setup](../mainland_m3b/README.md) through the cook step, rebuilding with `--coast` to include the three stone fords. OUT is an absolute directory and DATA must be its data subdirectory. PROJECT is the imported project directory containing project.godot. Use the Godot 4.7.2 console executable and the M2 Python dependencies.

    python -B tools/mainland_m3c/routes.py OUT
    node tools/mainland_m3c/probe.mjs OUT
    GODOT --headless --fixed-fps 30 --path PROJECT --script res://tools/mainland_m3c/walk.gd -- --town-stream --shared-world --cedar-grove --maple-hollow --airfield-stream --woods-full --ferry-stream --mainland-dir=DATA --walk=coast
    node tools/mainland_m3c/validate.mjs OUT

Repeat the Godot command with `--walk=reverse`, `--walk=north` and `--walk=west` **before** running validate. Every run starts on the field once and follows ordinary analog movement. The order of the perimeter points reverses for the second loop. Reverse holds detail streaming at its initial state. North allows one scenery update per 24 waypoints. Validation covers the recorded 10 Hz coordinates, with the original Town envelope and the host terrain adapter outside it. The route generator makes small detours around static trunks and rocks. Check each log for the final End line, zero unsupported steps and failed false.

    GODOT --headless --fixed-fps 60 --path PROJECT --script res://tools/mainland_m3c/landing.gd -- --town-stream --shared-world --cedar-grove --maple-hollow --airfield-stream --woods-full --ferry-stream --mainland-dir=DATA
    node tools/mainland_m3c/pair.mjs GODOT PROJECT OUT render
    node tools/mainland_m3b/wire.mjs DATA --resume

The landing driver uses two 32 m drops with detail streaming suspended until after touchdown. It then restarts scenery and checks displacement and normal walking. The remaining cases exercise apron openings, alternate Town approaches, the Woods, the bank below Skyhill and a river mouth. For screenshots use the M3b rendering flags on landing.gd.

The pair runner starts a loopback host, two independent native Godot processes with separate user directories and disposable local profiles. It requires a label, starting with render for OpenGL, otherwise headless. Append space-separated case names for a subset, e.g. `render-check arch ridge shore`. The native client substitutes a local endpoint and in-memory session token for the browser tab. It uses normal login, account, presence and reconnect handling. It borrows the M3a public street fixture for the door bindings. Barrier files keep the two processes at the same checkpoint. They store only test positions. Each player is placed once per case, then the walker crosses the boundary and returns with the observer nearby. The checks cover peer nodes and reported positions, not continuous line of sight through solid scenery. A deliberate socket close during shore is excluded from visibility counts until both clients confirm the reunion.

The separate wire test resumes a geared swimmer midway through a qualifying dive, rejects an implausible position, checks the landing reward and restarts the host. It writes the four public packets used by the M3b driver. Run M3a's wire test in a different directory to avoid replacing those packets.
