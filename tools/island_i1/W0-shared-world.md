# W0 · Shared outdoor foundation

Use the existing connected preview and add `&shared-world=1` to its URL before signing in.
For Town alone, `?shared-world=1` is sufficient. Remove it or set it to 0 to return to
the original hierarchy on the next launch. Classic mode, disabled Town streaming
and a missing Town stream all leave the foundation off. The native equivalent
is `-- --town-stream --shared-world`. There is no new saved preference or server
permission. Keep the host, chart and water options unchanged for both paths.

## Ownership and lifetime

Town keeps the existing viewport, physics world, player, walking logic and session.
Its SharedWorld child owns the gameplay lens, sky and sun for the life of that Town
instance. Weather and the Woods still update the same lighting resources.
TownStream reads the current gameplay eye through the shared root. It keeps
its own one-site load and release limits. Door transitions can still suspend it.
A temporary camera on the same viewport can take over. A camera drawing a
door or mirror in another viewport cannot change the streaming focus.

For a streamed region, mount a local Node3D using a Town-space transform.
Use the anchor's to_global and to_local for positions and its basis for
directions. Use stream_eye(anchor) for local residency and check is_finite
before advancing. Free the region on retirement. Keep the lens, player,
clock, permissions and server-owned state outside the region subtree.

## Migration inventory

| Current path | State owner and return | Next check |
| --- | --- | --- |
| Town, streets, Green, connected Woods and Airfield on foot | Town player, camera and HUD. Zone-specific logic and the server still govern interactions. | W6 checks lighting blends, local collision, houses and returning on foot. |
| Ferry and Willowbrook Island on foot | FerryLink drives the Town camera and player during the ride and returns them at a landing. | W2 keeps that view through wading. W4 covers occupied berths. |
| Charter, platform, ordinary swimming and distant ports | ConnectedLink disables Town processing and renders the voyage through another viewport. Server confirms occupied seats, swim and walk-out state. | W1 checks the survey. W2 tries one beach. W4 migrates boats, docks and rescue. |
| Reef and shared activities | ReefPreparation creates a private physics and rendering world. The server owns diver state, mission receipts, gear and exit. | W3 anchors local sectors, replaces duplicate diver representations and tests first appearance. |
| Manual and guided flight, Snowbell, Lantern Key | Voyage handles travel, remote riders and destination views. Server confirms landings. | W4–W5 cover shores, approaches, runway and mixed return routes. |
| Public rooms, Dive Shop, Wildwater buildings and homes | Door views can use a second camera. Interiors own entry and return placement. The server authorizes home access. | W7 checks room lifetime, preview isolation, audio and permissions. |
| Standalone levels, minigames, menus and previews | Individual scenes or overlays retain their controls. Preserve the validated return point and server checkpoint. | W8 decides which activity views to retain or move, including racing, rafting, Air Mail Dash, paintball and Balloon Climb. |

W0 deliberately leaves the existing travel and diving handoffs in service.
It cannot yet fix the O9 shoreline, shader or transition issues. W1 and W2
are separate changes. Keep the current positions of the Reef and Snowbell.

## Checks

Run `node browser-preview/test-world-launch.mjs` from the checkout.
In an imported test project run `game/test_shared_world.gd` headless with
`--town-stream`, once with and once without `--shared-world`. Use the existing
Town stream test and ferry link test for residency and return behavior.
For the connected ferry test also pass `--ferry-stream --woods-full`.
Use disposable accounts for the Web walk from the Green to the ferry and back.
Record navigation, admission, unlocked controls, first motion, both walking
legs, camera and environment continuity, peak frames and scenery retirement.
Keep O9 at c9840b8 as historical reference. Its platform route does not
supply matching walking timings for this Town route.
