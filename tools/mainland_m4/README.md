# M4 · Walking into the Skate Park

Use an isolated Godot 4.7.2 desktop project and temporary profile as in [M3c](../mainland_m3c/README.md). Rebuild the [M3b terrain](../mainland_m3b/README.md) with the current bake.py --coast and cook.gd. The index must contain park_origin. An older terrain keeps the standalone route, since its removable floor misses part of the pool. DATA is the absolute OUT/data directory.

    GODOT --headless --fixed-fps 60 --path PROJECT --script res://tools/mainland_m4/check.gd -- --town-stream --shared-world --cedar-grove --maple-hollow --airfield-stream --woods-full --ferry-stream --mainland-dir=DATA --mainland-park
    node tools/mainland_m4/host.mjs DATA
    node tools/mainland_m3c/pair.mjs GODOT PROJECT OUT render park

Run the first command with site.gd as well. Both scripts print Done 0 on success. The headless walker starts at the Town plaza and follows the road. Replace --headless with --rendering-method gl_compatibility --windowed --resolution 1152x648 --audio-driver Dummy --disable-vsync for screenshots in DATA beginning at Birch Crossing. The geometry test compares the connected courts against a separate physics world containing the original layout, probes both sides of the fence opening, places a walker at the deepest sampled point and checks retirement and reuse.

The pair driver reuses M3c's loopback transport and ephemeral accounts. It sets an in-memory permit for one native client only. Players start at different approaches and walk continuously from there. Each keeps a companion and the original Town camera. Check both logs for four meetings, no missed samples and a moving rider visible to the spectator without a duplicate. The phone, browser build, persistent progression and skating across district boundaries are outside this check.

Omit --mainland-park and leave the host option park false to restore the standalone visit. The switch belongs to the native trial and requires no save migration.
