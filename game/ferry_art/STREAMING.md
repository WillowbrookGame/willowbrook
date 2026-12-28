# Town to Willowbrook Island

Use a disposable local preview account with
`?woods-full=1&town-stream=1&lazy-scene=1&ferry-stream=1`.
The original scene and travel card remain available without the ferry flag.
The prototype retains the Web package, the server save format and the Woods settings.

## Playing

Walk south from Town and board at the signed pier. The shuttle sails for
6.5 seconds, in addition to the walks and ramp animation. It slows to turn,
then backs into the other berth. Walk along the promenade to the fishing pole,
Finn's pier or the charter dock. Try Marina's kiosk and the slide. Entering
the Dive Shop still uses its own scene. Leaving the shop restores the Island
at the door. Head back to the gangway for the ferry home.

## Streaming

Town keeps its camera, player, water and session. The boat carries the visible
avatar while the player body stays at the departure dock. On the outward leg
the client builds the pier, mounts the pre-baked sand and prepares activity
areas across several frames. The ferry removes the distant postcard when
Town starts. The curved shore draws before the piers and horizon.
A missing ground check holds the boat for up to a second before returning
control at the origin. The return trip releases the Island and fishing HUD.

The Island root is rotated by half a turn. Player presence, fishing state and
activity definitions use the original beach coordinates. Camera, physics rays
and the actor pose use world coordinates. The main walking surfaces stay
resident ashore. Charter boats and their walkable hulls load within 39 m of
the marina basin and retire beyond 50 m. The charter is scenery as before.
The separate shop discards Town, so its covered exit rebuilds both shores.

## Regeneration and checks

From the project root run `python game/ferry_art/slice_landing.py` after
editing beach scenery. The streamed shore has its own outline. After changing
the outline, sand material or ferry berth, regenerate IslandSand.scn with
`godot --headless --path . --script res://game/bake_island_coast.gd`.
It bakes the visible surface, waterline distance, floor and perimeter guard.
The original unconnected Island keeps its old shape. After edits to roofs
or boats run
`godot --headless --path . --script res://game/bake_island_shapes.gd` with
the imported project. This stores the original collision surfaces without
scanning the meshes on the tablet.

Run `godot --headless --fixed-fps 60 --script res://game/test_ferry_link.gd -- --ferry-stream --woods-full --town-stream`.
Exercise the original beach and ferry tests without flags. Test the full
Woods route with both links enabled. For Web, record the first and repeat
crossings, turn, walk, first interactions and the separate shop transition.
Check first-person boarding, retained memory, online peers, pets, reconnect
and the full Reef round trip before enabling this by default.
