# Firefly Woods | River Valley prototype

This is the opt-in connected Woods layout. Start a matched preview client and
server from this branch. Use the existing Web Preview build with
`?woods-full=1&town-stream=1&lazy-scene=1` or the native game with
`-- --woods-full --town-stream`. The existing standalone Woods layout is
still the default. Do not mix map versions in a playtest.

## Walkthrough

Walk east past the arch, follow the winding trail through the lanterns and
take a net from the stand. Tap **Trail map** or press **T**. Tap a name to
point the compass at a clearing. Tap again to clear it. The bearing is
straight-line guidance, and a carried paddle takes priority. **M** remains
available for multiplayer.

* West loop. Branch left for Ember Camp or take the upper path through
  the Lantern Ring. Follow the river upstream and walk through the curtain
  of water into the grotto. Return via the Pink Willow.
* Ridge loop. Cross Mill Bridge. Turn east at the willow for the treehouse,
  climb the ladder and ride the wire back across the river. The ridge lookout
  is above the treehouse. Walk back through the ford.
* Downstream loop. Follow the south bank to the raft landing. The existing
  Wildwater activity still uses its own scene. Exit to return to the new
  landing, then loop back through Firefly Meadow.

## Implementation and boundaries

* W1 and W2. The walkable rectangle is 132 by 116 metres, up from 70 by 61.
  The 32 m approach is additional. Thirty 24 m tiles include a border.
  One job runs per frame. Terrain loads nearest first, starting within 46 m
  of a tile edge. The release distance is 55 m. Trees use batched transforms.
  Five shared collision strips outlive individual tiles to keep ground under
  the player in either direction. Glades and large props can leave memory.
* W3. The first row of 18 firs stays in Town. Scripts are prepared on startup.
  The connected map has lightweight anchors. The arch has to be ready before
  the player can cross. The hunt, wildlife, campsite controller, bank shapes,
  cable, water and glows are prepared in separate steps after crossing.
* W4. The winding centreline and width in valley_layout.gd drive both bank
  heights and river UVs. The channel flows to the east past the dock at
  (50, 13.8). The last reach turns toward (69, -9). Use its tangent, width and
  water level (-0.32 m) as the proposed seam for a future Rapids link.
* W5. The bug stand, grotto, Pink Willow, treehouse, zipline and raft launch
  have moved. The camp stays registered to its seating, bed and fox data.
  Activity state stays live until the forest unloads. The detailed sights
  stream by proximity. Only active insects need species models. The chamber
  behind the falls still has a paddle.
* W6. Browser progress remains server-owned. The movement packet's riverValley
  flag selects one of two fixed server-side location tables. It carries no
  reward, location table or progress data. The same four bit positions,
  account records and insect book remain in use. A loose paddle, the selected
  map bearing and the scene cache are temporary. There is no save migration.
* W7. Keep first use separate from reentry, check warm and cold starts, use
  the same single-tab device, log frame intervals, WebGL links, tile residency
  and memory across five loops. Investigate 100 ms frames and block expansion
  at 200 ms. Verify the net mesh goes away on leaving and the map, camp, wheel,
  multiplayer, pets, return from Wildwater and account recovery still work.
* W8 remains future work. Keep the ride simulation and multiplayer authority
  separate from visual streaming. Reserve the downstream turn for a shared
  segment before attempting a continuous launch.

## Maintenance

After editing the centreline, paths, elevations, clearings or placement rules,
run Godot 4.7.2 at the project root with
`--headless --script res://game/firefly/valley_bake.gd` and commit the generated
river_valley resources. This writes static scenery only. Never bake profiles.
Keep the visible path, map, interaction thresholds and server data in sync.
The resource pack is still delivered as one file. Streaming here controls
construction and residency, with no new installer, asset cache or download.

Run `--headless --fixed-fps 60 --script res://game/firefly/test_full_stream.gd -- --woods-full --town-stream`.
Also run the standalone Woods, camp, bug and Rapids checks plus the matching
Node tests in game/network/browser. Use disposable accounts on an isolated
local preview. The terrain bake should be inspected visually after changes.
