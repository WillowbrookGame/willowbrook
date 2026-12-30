# Town to Willowbrook Island

The connected ferry runs by default in the browser. Open `?ferry-stream=0` to use the original scene and travel card.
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
areas across several frames. Town uses one opaque, non-colliding
Island mesh at the same transform as the full shore. The detailed landing
replaces it on the same frame that the pier and shoreline become visible.
The distant mesh returns on the home leg or a cancelled departure. The
reverse view already uses TownStream's existing distance meshes.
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
The original unconnected Island keeps its old shape. After a coast bake,
or changes to distant landmarks, run
`godot --headless --path . --script res://game/bake_island_distance.gd`.
The distant silhouette uses the real sand geometry plus simplified shapes.
Match the palm, awning and roof positions to the foreground art when editing.
The Strand mesh includes plants and fishing gear, so adjust individual shell
positions in build_cove.py instead of moving the entire mesh. After edits to roofs
or boats run
`godot --headless --path . --script res://game/bake_island_shapes.gd` with
the imported project. This stores the original collision surfaces without
scanning the meshes on the tablet.

The shared swimmer view uses a separate south-facing mesh. After editing
shops, the charter dock, shoreline decorations, ferry pier or promenade, run
`godot --headless --path . --script res://game/bake_swim_beach.gd`
in the imported project and keep `SwimBeach.res` alongside the other assets.
The mesh takes over 38 m south of the island origin and hands back to the
original groups at 30 m on the return. Check both directions and cancellation.
The sand, water, fishing pier, ferry and collision stay live. A missing mesh
leaves the full scenery visible.

Run `godot --headless --fixed-fps 60 --script res://game/test_ferry_link.gd -- --ferry-stream --woods-full --town-stream`.
Exercise the original beach and ferry tests without flags. Test the full
Woods route with both links enabled. For Web, record the first and repeat
crossings, turn, walk, first interactions and the separate shop transition.
Check first-person boarding, retained memory, online peers, pets, reconnect
and the full Reef round trip before releasing the connected build.
