# Willowbrook player models

The [roster](../player_roster.json) groups the 20 existing server IDs into six player looks. The first ID in each group is the value Family Desk submits for new players. The [account test](../../network/browser/test_player_roster.mjs) checks the Family Desk copy against this roster and the server allowlist. Keep the list of accepted IDs intact.

Use `instantiate_player` in [the avatar catalog](../catalog.gd) for player views. Each model keeps the original `avatar_id` for scene transitions and gets a separate `player_look` for rendering. The [resident cast](../neighbors/README.md) has its own models. Legacy characters remain available through `instantiate`. No player profile or network payload changes are needed. See the [rollout notes](ROLLOUT.md) for the assignments and release checks.

## Art and animation

The six fixed outfits follow the [loading artwork](../../../browser-preview/loading.webp). [Kenney Mini Characters 2.0](../Kenney-Mini-Characters-LICENSE.txt) supplies the original CC0 skeleton and motion library. The new models have 15 bones, including elbows, wrists, knees and ankles. Each land model has the 32 original clip names and durations. All six use a single skinned mesh, one material and a packed 64 × 64 palette.

The skate variants extend the arms and sleeves to reach the board during grabs. Dive variants leave backpacks ashore for tank clearance. The skate controller and Reef animation library supply the activity poses. The resident builder uses the same walking skeleton, including for Sam.

## Walking and running

Light stick input selects `walk`. Full stick or keyboard movement selects `sprint`. [Ground motion](ground_motion.gd) uses horizontal speed after collisions and accounts for model scale. It changes animation timing only. At Town scale the walker starts running at 2.25 m/s and returns to walking below 1.875 m/s.

The Blender builder moves a planted shoe backward 18 mm per walking sample or 32 mm per running sample. During a run, the first 0.10 s of each 0.25 s half-cycle is ground contact. Godot retimes that portion to match travel and keeps the airborne interval steady. Update both files if the contact distances or timing change. The test below checks world-space foot placement at light and full input.

## Rebuilding and testing

From the project root with Blender 5.3 and Node 22 or later on PATH, run the following commands. The builder takes geometry and animation from the two Blender Python modules, reads the same default looks as Character Studio from [kit.mjs](source/preview/kit.mjs), and renders the six transparent Family Desk portraits. The editor and wardrobe are separate from the shipped game.

```sh
blender --background --factory-startup --python-exit-code 1 --python game/avatars/trail/source/build_players.py
godot --headless --path . --import
godot --headless --path . --script res://game/avatars/trail/test_trail_walker.gd
node game/network/browser/test_player_roster.mjs
```

Keep the GLB import settings for embedded textures. The [Blender sources](source) are excluded from Godot by `.gdignore`. The server test creates temporary households and checks login, visible peers, restart, session resume, profile data and fallback behavior.
