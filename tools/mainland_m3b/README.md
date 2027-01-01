# M3b · Outer mainland water

Use an imported, isolated copy of the project with Godot 4.7.2, Node 24 and the [M2 Python dependencies](../mainland_m2/README.md). Point APPDATA and LOCALAPPDATA to an empty test profile. Replace GODOT with the engine executable and DATA with an empty absolute output directory outside the project.

    GODOT --headless --path . --script res://tools/mainland_m3a/valley.gd -- DATA
    python -B tools/mainland_m2/bake.py DATA --coast
    GODOT --headless --path . --script res://tools/mainland_m2/cook.gd -- DATA
    python -B tools/mainland_m3b/survey.py DATA
    node tools/mainland_m3b/survey.mjs DATA
    node tools/mainland_m3b/wire.mjs DATA
    GODOT --headless --fixed-fps 60 --path . --script res://tools/mainland_m3b/check.gd -- --town-stream --shared-world --airfield-stream --woods-full --ferry-stream --mainland-dir=DATA
    node tools/mainland_m3b/replay.mjs DATA
    GODOT --headless --fixed-fps 60 --path . --script res://game/test_ferry_clearance.gd -- --town-stream --shared-world --airfield-stream --woods-full --ferry-stream --mainland-dir=DATA

Rebake and cook the shelf after berth changes. Use the same data on both sides. The host survey samples the stern and the empty berth below the quay. The final command sweeps the actual ferry hull envelope against the cooked collision mesh. Running without --mainland-dir skips the shelf.

Replace `--headless` on the final Godot command with `--rendering-method gl_compatibility --windowed --resolution 1152x648 --audio-driver Dummy --disable-vsync` to capture views. The native driver loads ordinary Town, starts separate walks on four sides and beside the jetty, changes to a temporary suit for the last four routes, and records physics poses. Replay covers every phase of a 10 Hz position stream. The ring survey checks clearance, the actual collision surface and host movement separately from the shorter in-game swims.

Use these same flags after `--` to walk in the native Town scene. Swim out from a gently sloping shore. Use Rise and Dive, or Space and Shift, when equipped. Back to shore returns to the bank where this swim began. At the outer edge turn along the coast or toward land. The sloping sand runs beyond the swimming limit to keep its edge out of sight. The shelf does not expand charter travel or connect directly to the separate Reef controls. Inland water retains its existing crossings.

The host adapter needs the same DATA as the client. See wire.mjs for startLocalServer with the optional mainland adapter. It uses a throwaway loopback account store, checks two swimmers, saves only public packets for the native decoder and removes the store after restart. It never needs family saves. The ordinary export does not include a cooked mainland field.
