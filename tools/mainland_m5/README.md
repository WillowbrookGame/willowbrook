# M5 · Riding from Birch Crossing to Town

Use the isolated imported Godot 4.7.2 native project, temporary profile and Node setup from [M4](../mainland_m4/README.md). Rebuild the [M3b terrain](../mainland_m3b/README.md) including valley.gd, bake.py --coast and cook.gd with this revision. DATA is the absolute OUT/data directory. The terrain needs the trail index as well as park_origin. Older data defaults to the original park.

Run one command at a time from the checkout. GODOT is the console executable. PROJECT is the imported copy with current scripts. Use a fresh output folder or unique labels. Keep the lesson window focused for the simulated controller events.

    node tools/mainland_m4/host.mjs DATA
    node game/network/browser/test_skate_progress.mjs
    node tools/mainland_m3c/pair.mjs GODOT PROJECT OUT renderLesson lesson
    node tools/mainland_m3c/pair.mjs GODOT PROJECT OUT renderRide ride
    node tools/mainland_m3c/pair.mjs GODOT PROJECT OUT renderShore surface
    GODOT --headless --fixed-fps 60 --path PROJECT --script res://tools/mainland_m5/road.gd -- --town-stream --shared-world --cedar-grove --maple-hollow --airfield-stream --woods-full --ferry-stream --mainland-dir=DATA --mainland-park

Each network check starts an ephemeral loopback host with disposable accounts. The native adapter uses the account session's actual save queue and substitutes an in-memory token for tab storage. Labels beginning with render capture desktop screenshots. Other labels run headlessly. Use real time for network checks. Fixed simulation speed is for the solo route only.

- **Lesson** uses scripted starts near parts, rails, ramps and characters. Verify all nine landings, certificate, permit, two reconnects, Town grind, wipeout and recovery. The driver restarts the host against the same accounts with the original entrance and verifies the saved board and progress before removing the temporary accounts.
- **Ride** uses a permitted fixture. A second player joins after mounting, witnesses a wipeout and pickup, waits for reconnection and follows on foot. Expect five meetings, no missed samples and no duplicate walking avatar.
- **Surface** checks the trail, grass, sand, swim and rescue. The board stays owned and cannot be mounted in the water.
- **Staging** runs with the Road command using staging.gd. It cancels a park build before and after attaching the hidden layout, checks gradual opening and retirement, then tests an immediate spawn inside the park.
- **Road** reverses through both gates and follows a continuous out-and-back ride with one camera and rider. The park must retire and reopen.

Check for Done 0 in every client log, including fallback.log. The native pilot requires --mainland-park and the matching host option. Omit both to use the original park. No save conversion is needed. Browser, physical controls, larger layouts and device performance remain M6 work.
