# Firefly Woods | River Valley prototype

This is the opt-in connected Woods layout. Start a matched preview client and
server from this branch. Use the existing Web Preview build with
`?woods-full=1&town-stream=1&lazy-scene=1` or the native game with
`-- --woods-full --town-stream`. The existing standalone Woods layout is
still the default. Do not mix map versions in a playtest.

## Walkthrough

The two Woods shortcuts are **Woods** (F or gamepad Y) and **Trail map** (T).
Open **Woods** for your backpack, lantern, animal tracking and chorus.
Near the fire, the same menu adds camping activities. Net and camp controls
appear when you can use them.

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
* Downstream loop. Follow the south bank past the lookout to Wildwater.
  Walk inside the raft shop for equipment or the river lodge for the field
  guide. A loop south of the cabins passes twelve wildlife habitats. Pick a
  rescue, then walk under the arch to the yellow raft. Interact there to
  launch a rescue, a solo ride or a family crew. Leave to resume at the dock.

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
* W8 prototype. The landing, shells and deck stream in separate steps. Room
  fittings enter within 12 m of a door and release beyond 17 m. Habitat
  models use 20 m and 26 m. The server's existing Wildwater logbook supplies
  rescued animals, care and equipment. The selected rescue is temporary.
  The ride screen owns a temporary camera and leaves the Woods session and
  walking player in place. The server checks boarding at (50, 9.5). Legacy
  standalone scenes still work independently. A continuous boat ride into
  the downstream turn remains future work.

## Wildwater checkpoint

One short single-tab Lenovo TB361FU run with disposable accounts. Position
shortcuts between sites, ordinary movement through the doors and to the
raft, touch selections on the menus. The two rooms streamed independently.
The Frost ram mission started, then leaving restored the same player,
camera and spot on the dock. The landing released on departure.

The combined walking sample had 271 frames at 52.1 fps, p95 33.3 ms and a
66.6 ms maximum. The first menu (shop) had a 1677.8 ms frame coinciding with
ten new WebGL links. The later raft menu took 273 ms to accept input and
boarding included a 277.8 ms frame. These exceed the W7 expansion threshold.
Profile first use of the shared preview and ride setup before expanding.
No full race, extended loops or live family session on the tablet this pass.
Native and server regression tests cover crew logic, completion and saves.

## Raft shop first-open investigation

Local experiment off Wildwater commit `7997874`. The Web river screen tries
`AudioServer.PLAYBACK_TYPE_STREAM` on its own wave player. The wave recording,
volume, outfit, sky and game assets stay the same. This setting changes how
Godot mixes the audio already in the pack. It applies to the shared embedded
river screen, including its raft menu and ride. The separate standalone lodge
and global audio settings are unchanged.

Two short single-tab sessions on one Lenovo TB361FU with an isolated local
server, one first open and one reopen each. Both used the same WebAssembly
binary and the same route. The second session added outfit and audio markers.
These are individual observations. The original 1,677.8 ms frame and these
new runs had different WebGL timings. Use the paired rows below to compare.

| Time in ms | Default first | Stream first | Default repeat | Stream repeat |
| --- | ---: | ---: | ---: | ---: |
| Longest browser frame | 1322.3 | 888.7 | 166.8 | 122.2 |
| Request to first observed buttons | 1444.1 | 1021.6 | 260.4 | 232.3 |
| Screen script and dependencies | 351.9 | 340.9 | 0.1 | 0.1 |
| Wave play call | 349.9 | 0.3 | 28.4 | 0.2 |
| Rider and equipment | 169.7 | 111.5 | 3.3 | 3.4 |
| First render | 304.6 | 317.0 | 62.2 | 62.1 |

The first screen loads synchronously in `village.gd`. The Web sample path
in this Godot template mixes the full recording before registering it.
Streaming removes most of the wait at `waves.play()`. Ten WebGL links still
occur in each first draw and none on either reopen. Five first-use programs
have depth fog enabled. The extra rider markers put 108.1 ms in the outfit
step on first use. Furniture was already resident before each interaction.

Keep the experiment separate. On the first stream open the player reported
playing, but both position samples read 0.003 s about 0.38 s apart.
Playback advanced on reopen after a touch. Check first-tap sound, looping and
ride audio by ear before adoption. Next, split the shared preview setup so
the controls can open without waiting for all the scripts, rider and first
draw in one frame. Verify movement and first boarding to catch displaced work.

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
