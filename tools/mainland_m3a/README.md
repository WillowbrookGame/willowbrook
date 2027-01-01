# M3a · Mainland walking trial

Use an isolated, imported desktop copy with Godot 4.7.2, Node 24 and the [M2 dependencies](../mainland_m2/README.md). Use a fresh APPDATA and LOCALAPPDATA for Godot. DATA is an existing empty absolute directory outside the project. Replace GODOT and DATA below. Keep the same DATA for every step.

    GODOT --headless --path . --script res://tools/mainland_m3a/valley.gd -- DATA
    python -B tools/mainland_m2/bake.py DATA --districts
    GODOT --headless --path . --script res://tools/mainland_m2/cook.gd -- DATA
    node tools/mainland_m3a/wire.mjs DATA
    GODOT --headless --fixed-fps 60 --path . --script res://tools/mainland_m3a/check.gd -- --town-stream --shared-world --cedar-grove --maple-hollow --airfield-stream --woods-full --mainland-dir=DATA

Replace `--headless` on the last command with `--rendering-method gl_compatibility --windowed --resolution 1152x648 --audio-driver Dummy --disable-vsync` for a rendered run and nine PNGs. Fixed simulation steps make this a functional check. For manual walking in the ordinary native Town scene, supply the same flags after `--`, without the SceneTree test script or fixed FPS. Public housing data requires a session. The automated native test supplies temporary street exteriors and a temporary license for the gated ride.

The connected field replaces the outer limits only in this opt-in build. The explicit district bake contains a permanent support mesh under the streaming Woods tiles. Keep air travel, private interiors, lessons, rafting, quests and the usual cable car flow in their own interaction contexts. The mainland trial stops at the wet bank outside the existing Woods. The ocean edge and recovery are M3b work.

## Check the host separately

The loopback host takes an explicit `mainland(DATA)` adapter from land.mjs and uses disposable accounts. The client and host must use matching data. Nearby peers are transformed into the viewer's frame for display only. The original zone and local addresses are retained for activity and permission checks. wire.mjs writes public test snapshots to DATA/packets.json for the Godot schema check. It never starts a public listener or connects to a running game.

Set WILLOWBROOK_TEST_MAINLAND to DATA when running `node game/network/browser/test_neighborhood_preview.mjs` to place an extra observer beyond Birch before, during and after growth of the fifth street. This test starts, stops and reopens its own temporary store.

Remove the mainland flag and omit the optional host adapter to use the ordinary routes. No migration or changes to package defaults.
