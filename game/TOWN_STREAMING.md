# Visual streaming across Town

Browser launches stream Town detail by default. Use `?town-stream=0` for all original placement models, or `?classic=1` to restore all classic routes. Native Godot still needs `-- --woods-full --town-stream` for the connected Woods and Town detail streaming.

## What changes

- The editor shows original models at the 52 placement nodes in `town_scenery.tscn`. Keep the script and model path on each placement when moving it. Only use unanimated, opaque visual models without collision or interaction nodes.
- At launch, detailed placements within 30 m of the default spawn are built first. The camera then requests detail within 34 m. Detail remains until 43 m to avoid repeated work around the boundary. Each frame can load one closest placement and release one distant placement. The lower-cost mesh stays available during a swap.
- The six starter homes, community garden and nursery switch fixed trim visibility. House paint, nursery windows, interactions and physics stay live. Other active systems and the skyline stay resident. Smaller labels use a 42 m range with a 3 m margin.
- The standard Web pack includes both the original models and the distance cache. Local instantiation uses synchronous Godot loads. Very fast travel can briefly show distance art up close. This does not implement network streaming or guarantee lower graphics memory.

## Rebuild and verify

Use the same Godot version as the project. After changing a model, run the bake in the imported project, check for errors, then commit the rebuilt resource with the model. The bake preserves model coordinates and normals, combines opaque colors, and omits small garden faces. Runtime roof collision continues to use the existing roof cache. Missing distance or roof caches fall back to full art.

```sh
godot --headless --script res://game/bake_town_distance.gd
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

Gaps are intervals between game samples from one pass. Investigate the Museum lobby scene, Vet and Bank room loads and the separate Vet crossing hitch before expanding. The default and classic URLs were checked separately in desktop Chrome at `5547673`.

## Connected browser milestone and follow-up work

The [browser launch settings](../README.md#browser-launch-and-rollback) now enable the connected routes by default. Use matching client and server revisions. Open `/?classic=1` to compare the previous travel routes without editing accounts or site data. A source merge does not update the running game.

### Before a release

- Verify the [Web template](../browser-preview/shader-experiment/README.md) on the build machine. Without the local template, the build keeps the connected map but falls back to eager compilation. Check both links on the actual packaged build.
- Repeat five round trips on the expanded map with disposable server accounts. Check retained memory after leaving each area, a second player's position and room visibility, reconnects on both sides of a crossing, pet continuity and exactly one quest payout after signing back in. The earlier five-trip campsite check predates River Valley and the public doors.
- Check City Hall denial and re-entry in the browser, the Bank elevator, one playable Arcade cabinet and a Museum garden visit. A successful doorway crossing covers only the threshold and room handoff.
- Recheck the separate Reef entry and return with a saved catch and a pet. Investigate the known entry glitch during the Scuba pass. The connected Dive Shop ends at the dive interaction.

### Performance and future routes

- Compare the first Wildwater activity menu with repeat opens. Separate first-use audio and menu preparation from walking. For the Town door outliers above, capture script and scene loading separately from camera movement. Recheck the Vet walk and investigate pauses over 100 ms, prioritizing stalls of 200 ms or more before expanding.
- Keep the current startup tradeoff for now. Follow the [Airfield comparison](airfield/README.md) to distinguish transfer time from engine and Town preparation, and preserve the smooth gate crossing.
- Start residential streaming with one home and verify owner and guest access on the server. Keep the overflow Neighborhood separate until instance assignment, full destinations and reconnect routing are handled. Air Mail Dash, flights, raft rides and Scuba retain their activity transitions.
