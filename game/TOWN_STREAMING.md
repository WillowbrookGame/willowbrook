# Visual streaming across Town

Browser launches stream Town detail by default. Use `?town-stream=0` for all original placement models, or `?classic=1` to restore all classic routes. Native Godot still needs `-- --woods-full --town-stream` for the connected Woods and Town detail streaming.

## What changes

- The editor shows original models at the 52 placement nodes in `town_scenery.tscn`. Keep the script and model path on each placement when moving it. Only use unanimated, opaque visual models without collision or interaction nodes.
- At launch, detailed placements within 30 m of the default spawn are built first. The camera then requests detail within 34 m. Detail remains until 43 m to avoid repeated work around the boundary. Each frame can load one closest placement and release one distant placement. The lower-cost mesh stays available during a swap.
- All three styles of the six Town homes, the walk-in Library, community garden and nursery switch fixed trim visibility. House paint, the Library door, nursery windows, interactions and physics stay live. Other active systems and the skyline stay resident. Smaller labels use a 42 m range with a 3 m margin.
- The standard Web pack includes both the original models and the distance cache. Local instantiation uses synchronous Godot loads. Very fast travel can briefly show distance art up close. This does not implement network streaming or guarantee lower graphics memory.

### Western neighborhood skyline

On the connected streets with Town detail streaming and the walk-in Library, the first crossing west of x = −128 m loads one opaque skyline mesh. Full scenery returns east of −117 m or when leaving the route. The different thresholds prevent repeated swaps while turning. The mesh uses the existing Town material and adds about 356 KB to the pack. Homes and their paint, wind ribbons, balloons, roads, hills and physics stay live. Some tiny objects, including street furniture and birds, disappear in the distance. The original nodes remain in memory.

Rebuild the skyline after changing the distance meshes, scenery placement or festival trees. The bake samples western views at two heights. Inspect the Maple arch, both ends of the block and the eastbound switch after baking. Without the resource or either streaming feature, the original scenery stays visible.

### Southern skyline from the shared island beach

The opt-in W2 beach uses a second opaque mesh, `town_ocean_skyline.res`. The bake samples 16 views across the south side from just below water to a raised camera. It includes the inland groups, roads and hills. Town's waterfront, ferry and gangway, the island, player homes, balloons and physics stay live. Tiny inland props, distant birds and Town NPCs drop out. Window and other transparent materials on the baked buildings may look different. The mesh uses the Town distance material and adds about 547 KiB of stored data.

The island link owns this view independently of the smaller beach water patch. While on the island, the camera activates the mesh beyond Town Z 96 m. Full scenery returns below Z 86 m during the return ferry ride. Leaving the island releases the proxy. Use the camera because the player body stays at the pier during the crossing. The western view uses its own cache. A missing cache, missing scenery group or disabled streaming feature keeps the full view. Rebuild both resources when the landscape changes. The southern bake also uses the nursery and Village Green art swaps. Inspect the west swim and the pier swim facing Town, then check the return to full detail.

### W3 shared Reef trial

Use `?shared-world=1&island-travel=1&ocean-crossing=1&clear-water=1&shared-reef=1` on the streamed Town build. With gear on, swim south from the beach at x = 6 m. The existing sand and sector anchors mount in the beach's chart frame at z = 154 m. Streaming starts the next tick. Rocks use physics layer 20 for the swim sweep. The original Reef keeps its default collision layer. Walking ashore releases the Reef. Omit `shared-reef` for the W2 beach.

On the W3 route, preparation begins at z = 150 m for an equipped swimmer. The script, sand and remaining layout load on separate ticks. Returning to land clears partial preparation. The shelf, Reef sand and coral use three material modes of `shared_floor.gdshader` to reuse one WebGL program. Sand retains moving light patterns with a fixed diffuse tint and clock-driven night colors. The shared and original coral shaders use the same glow calculation.

The equipped swim now extends 18 m beyond the Reef ladder. The shared and standalone routes use `reef_lanes.gd` for the eight authored schools, two solitary fish and the west shelf shoal. The shared route reads the lane markers before discarding unused branches of the layout. Positions are in Reef metres. The school meshes and Swim animations exist only while their sector is active.

Four additional clownfish circle the outer Sanctuary rocks in the shared trial. Their lane loads its asset within 34 m of the lane bounds, starts swimming at 28 m and retires past 42 m. They do not add photo targets or new rewards. The original mission animals, including the whale patrol and turtle rescue, still belong to their respective activities.

### Nearby swimmers on the W3 beach

The shared Reef flag opts the browser into nearby swimmer poses. Start two players with the flags above, walk south off the beach with different suits and return at different times. Check a dry observer, a surface swimmer and two divers. The lobby, ticket, pickup and progress protocols keep their original roles.

- The host maps agreed beach, paddle and open-ocean positions into Town metres for a 48 m horizontal range check. It sends public beach or Reef poses only when at least one person is wet. The landing keeps the approved waterline pose for up to 350 ms while the first wading step arrives. No server-side zone, position or credit is inferred from this display pose.
- The client uses the existing visitor ID and converts the poses once into the shared scene. Retire the old visual before changing rigs. Build at most one new swimmer per frame. Keep outfits and motion nearby. Drop bubbles at 12 m, hide labels at 16 m and animate skeletons at 10 Hz beyond 20 m. The shared visitor uses smaller tinted bubbles with a standard instanced material. The standalone diver retains the original film effect.
- Run `node tools/island_i1/ocean_peer_checks.mjs STAGE` with the prepared open-ocean stage. It starts its own temporary server. Check public and private fields, range, opt-in, gear, disconnect and reconnect.

30 Dec 2026 · One Lenovo TB361FU and a desktop diver completed the night corridor with a separate observer. Both saved one dive each. The full swim averaged 43.8 FPS offshore, 49.1 near the rocks and 26.9 returning to Town. The initial 344.1 ms wade included 258.3 ms of graphics checks. Using smaller tinted bubbles and Town’s standard instanced shader removed the extra program on both devices. On the Lenovo, the worst wading frame fell from 344.1 to 30.6 ms. The shorter follow-up had no movement frames at or above 100 ms. The forced beach setup still took a 428.3 ms frame. The full swim credited both players once and the short swim credited neither.

### Reef Platform in the shared view

With gear on, pass the outer rocks and swim around to the south ladder. Rise within reach and use Climb ladder. Walk toward the centre of the deck and choose Look through glass. Choose Look up or walk away to return to the normal camera. Return to the ladder, choose Dive again and swim back to the beach.

The existing platform silhouette streams within 85 m of the deck centre. Detail follows at 45 m. Both retire beyond 103 m. The ladder uses the existing server landing and descent rules. Only an approved foot pose becomes a nearby deck walker. Use the ticket from the current exit offer after descending again. The first ticket expired when the player climbed out.

Run `node tools/island_i1/ocean_mission_checks.mjs STAGE` for the ladder, dive accounting and mission checks. In two browsers, leave one diver in the water below the window. Check one body and camera per player, one public visitor, two qualifying dives for the climber and one for the partner after both return to shore.

30 Dec 2026 · One Lenovo TB361FU Chrome tab and a desktop partner completed the night round trip. The server credited two qualifying dives to the climber and one to the partner. The outbound swim averaged 43.2 FPS and the long return toward Town averaged 26.8 FPS. The window view held 53.6 FPS. Investigate the first platform frame (167.4 ms) and final ladder approach (118.6 ms). Neither ladder animation crossed 100 ms. The separate forced beach setup peaked at 468.3 ms.

### W3 cooperative gear hunt

The equipped corridor continues south to Town z = 317.44 m. During the server’s gear visit, follow Pockets in the Sunbeam Shallows beyond the ladder. Watch her paws and repeat the sequence using the on-screen buttons, Q/E or B/X. Players can split a call. Follow the bubble and use Catch gear, E or X when close enough. The server keeps the existing item order, contributor rules, three finds and prize case.

The shared client stays in Town. It estimates event time from the latest server Reef clock and transforms the approved swimmer into Reef metres. Within 46 m of the event centre it attaches the hunt. Beyond 58 m or on leaving the water it frees the otter, gear and controls. The next sighting uses the current server slot. A catch sends a swim pose before the play request. Only the server may update Stars and the equipment log. Normal play retains the event rotation, so Pockets is not always there.

Run the Godot scripts `game/scuba/test_shared_hunt.gd` and `game/scuba/test_scuba_gear.gd` in a prepared stage, plus `node game/network/browser/test_reef_gear.mjs` for the existing server checks. For a two-client test, select the gear slot with the existing test server random source, start both divers at the beach and take one paw each. Check the same catch reward on both accounts, swim out of range and back, then walk ashore.

30 Dec 2026 · One Chrome tab on the Lenovo TB361FU and a desktop partner split the call. Each received one dive slate, 6 Stars and one credited dive on shore. The 183 call and chase frames averaged 45.4 FPS with a 32.7 ms p95. Two consecutive approach frames took 138.4 and 100.3 ms. The otter reappeared on a 111.9 ms frame. Investigate script loading and procedural mesh creation separately before closing W3.

Keep the flag off by default. Revisit the Town-facing swim later. Follow up on forced beach setup, natural arrival, larger groups, dawn, live reconnect and the other standalone activities. Charter docking belongs to W4.

Run `godot --headless --script res://game/scuba/test_shared_reef.gd` in the imported project to check placement, collision, lighting inputs, wildlife movement, eviction and camera continuity. Check the original route with `godot --headless --fixed-fps 60 --script res://game/scuba/test_scuba_stream.gd`.

## Rebuild and verify

Use the same Godot version as the project. After changing a model, run the bake in the imported project, check for errors, then commit the rebuilt resource with the model. The bake preserves model coordinates and normals, combines opaque colors, and omits small garden faces. For selected buildings the offline bake also removes small triangles with no exposed sample from 26 directions. Check the distant facades from both sides after rebaking, especially recessed details. Runtime roof collision continues to use the existing roof cache. Missing distance or roof caches fall back to full art.

```sh
godot --headless --script res://game/bake_town_distance.gd
godot --headless --script res://game/bake_town_skyline.gd -- --town-stream --library-stream --cedar-grove
godot --headless --script res://game/bake_town_skyline.gd -- --town-stream --library-stream --cedar-grove --ocean-skyline
godot --headless --fixed-fps 60 --script res://game/test_town_stream.gd -- --town-stream --library-stream
godot --headless --fixed-fps 60 --script res://game/test_town_stream.gd -- --town-stream
godot --headless --fixed-fps 60 --script res://game/test_town_editor.gd -- --town-stream
godot --headless --fixed-fps 60 --script res://game/trees/test_world_trees.gd -- --town-stream
godot --headless --fixed-fps 60 --delay-msec 3 --script res://game/firefly/test_crossing.gd -- --town-stream --woods-trail
```

The crossing check allows time for audio playback to finish during accelerated simulation. Check both flags together using a disposable local player. Visit the ferry, Green, both residential streets, arcade and playground. Walk through the arch, turn left to Ember Camp and return facing Town. Check roof edges, signs and tree crowns when reversing. Recheck painted houses, flight, driving, multiplayer and peak process memory before considering release.

## Public doors

Open the Web preview without query parameters. For the full rollback and individual overrides, see [Browser launch and rollback](../README.md#browser-launch-and-rollback). The on-demand Web shader experiment also requires the [custom export template](../browser-preview/shader-experiment/README.md).

The [Library](library/README.md) uses a physical doorway. Sunny Cafe, General Store, Salon, Vet, Bank, City Hall, Arcade and Bug Museum use linked doorways. Walking past selects an interaction target. Tapping Open starts room preparation from the existing game pack. The first part of the swing follows preparation progress and the threshold stays solid until the room is ready. The camera follows the walker through the frame. Manual first person remains available. City Hall requires a new server authorization on re-entry.

Run both checks from the imported project root.

```sh
godot --headless --fixed-fps 60 --path . --script res://game/library/test_entrance.gd -- --town-stream --woods-full --ferry-stream --airfield-stream --library-stream --interiors-stream
godot --headless --fixed-fps 60 --path . --script res://game/interiors/test_town_interiors.gd -- --town-stream --woods-full --ferry-stream --airfield-stream --library-stream --interiors-stream
```

### Lenovo checkpoint at `4343ddd`

One Chrome tab on a Lenovo TB361FU with a disposable local account and a following pet. The test placed the player at each approach and inside exit, tapped Open, then walked through. Sunny Cafe had its own earlier round trip. All 16 crossings at the other eight doors passed with a steady camera during the swing. From the accepted request to an open passage took 730–1,029 ms entering and 298–333 ms exiting. Shared resources could be reused across visits.

| Building | Entry passable (ms) | Longest gap opening (ms) | Longest gap walking in (ms) |
| --- | ---: | ---: | ---: |
| Library | 1029 | 93 | 35 |
| General Store | 757 | 164 | 50 |
| Salon | 775 | 186 | 30 |
| Vet | 802 | 224 | 103 |
| Bank | 780 | 204 | 40 |
| City Hall | 730 | 96 | 34 |
| Arcade | 736 | 176 | 36 |
| Bug Museum | 839 | 257 | 44 |

Gaps are intervals between game samples from one pass. The default and classic URLs were checked separately in desktop Chrome at 5547673.

### Three-door follow-up against 119f007

One matched pass per build on the Lenovo TB361FU with one foreground Chrome tab, a disposable local account and a fox. Visit order was Vet, Bank, Bug Museum. Each run started in a fresh game instance. The Vet paid the shared room costs first, unlike the earlier route. The test positioned the player near each entrance and exit, tapped Open, walked through and checked the zone, HUD, camera, avatar and pet. All six crossings passed on each build.

| First entry | Peak opening gap (ms) | Request to passable (ms) | Peak walking gap (ms) |
| --- | ---: | ---: | ---: |
| Vet | 255.9 → 121.3 | 1082 → 1200 | 211.8 → 79.6 |
| Bank | 210.3 → 123.8 | 796 → 743 | 35.4 → 60.7 |
| Bug Museum | 259.2 → 115.4 | 846 → 713 | 48.1 → 68.0 |

The Vet now prepares the three visit scripts in inheritance order. The Bank prepares coin work before the teller room. Both use the existing one-load-per-frame door queue. The full trail prepares the Museum lobby script with Woods and Valley at startup. The lobby scene and atrium model still wait for Open. The lobby scene load fell from 217.7 to 0.4 ms and the separate atrium load took 66.9 ms. This comparison does not isolate the startup cost of preparing the lobby script.

Opening gaps cover the accepted request through full swing. Passable means the threshold first allows walking. The Vet traded 118 ms of extra waiting for a smaller peak. Its earlier crossing gap coincided with first-use shader work and needs a separate cold check. The Bank and Museum walking peaks increased but stayed below 70 ms. These are individual observations.

## Connected browser milestone and follow-up work

The [browser launch settings](../README.md#browser-launch-and-rollback) now enable the connected routes by default. Use matching client and server revisions. Open `/?classic=1` to compare the previous travel routes without editing accounts or site data. A source merge does not update the running game.

The [island travel preview](../tools/island_i1/README.md#i10-status-and-remaining-work) remains opt-in. Its charter pier, Lantern Key, Sky Pilot and connected Snowbell routes need a staged client and matching host. The standard Web game still uses the existing travel activities.

### Before a release

- Verify the [Web template](../browser-preview/shader-experiment/README.md) on the build machine. Without the local template, the build keeps the connected map but falls back to eager compilation. Check both links on the actual packaged build.
- The [H5 integration check](home/NEIGHBORHOODS.md#h5-integration-and-remaining-work) covered five Town–Brookside round trips, passenger reconnect, guest visits, pets, one quest payout and fallback routing. Repeat the wider route through River Valley, public interiors and the Island on the packaged build. Track retained memory, room visibility and reconnects on both sides of each crossing.
- Check City Hall denial and re-entry in the browser, the Bank elevator, one playable Arcade cabinet and a Museum garden visit. A successful doorway crossing covers only the threshold and room handoff.
- Recheck the separate Reef entry and return with a saved catch and a pet. Investigate the known entry glitch during the Scuba pass. The connected Dive Shop ends at the dive interaction.

### Performance and future routes

- Compare the first Wildwater activity menu with repeat opens. Separate first-use audio and menu preparation from walking. Recheck the Vet as the first room, especially time to pass and shader work when walking inside. Remaining opening gaps over 100 ms include the varied Vet visit, Bank coin work and Museum atrium. Prioritize stalls of 200 ms or more.
- Keep the current startup tradeoff for now. Follow the [Airfield comparison](airfield/README.md) to distinguish transfer time from engine and Town preparation, and preserve the smooth gate crossing.
- The six Town houses and growing neighborhoods remain opt-in. Follow the [housing checks](home/NEIGHBORHOODS.md#h5-integration-and-remaining-work) before changing defaults or player limits. Keep the land opposite each residential junction available for future attractions.
- Recheck the first Dive Shop door wait. Loading on interaction reduced the worst approach frame from 144.4 to 33.4 ms in the paired Lenovo run. The wait to walk through rose from 0.30 to 1.75 s. Measure that wait separately from entering the Reef.
- For [S1](../tools/island_i1/README.md#s1-follows-island-travel), reproduce the Reef entry glitch on the current activity transition first. Record first and repeat entry to usable controls, first-turn frame gaps, retained memory and return to the correct Island location. Verify the server's catch inventory, pet and multiplayer state before choosing a streaming design. Air Mail Dash, flights and raft rides also retain activity transitions.
