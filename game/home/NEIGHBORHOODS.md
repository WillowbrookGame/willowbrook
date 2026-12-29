# Housing neighborhoods and capacity

The six existing Town homes retain their IDs, door locations and saved state.
The hosted browser code now resolves those addresses from one catalog. No save
migration, player-cap change or extra claimable lots are enabled on the normal server.

## H5a · Four public streets

Start the local H3 preview below and visit `/?home-door=1&cedar=1&maple=1`.
Use matching client and server versions. Head west from the Library.
The same opt-in route now reaches all four neighborhoods before anyone buys a home.

| Street | Turn | Junction (world X, Z) | Public green | Address range |
| --- | --- | --- | --- | --- |
| Cedar Grove | Right | −152, −3.5 | Playground | 6–13 |
| Maple Hollow | Left | −286, −20.5 | Duck pond | 14–21 |
| Fern Meadow | Right | −420, −3.5 | Wildflowers and split rails | 22–29 |
| Birch Crossing | Left | −554, −20.5 | Creek and footbridge | 30–37 |

The six Town homes stay in place. Cedar always shows eight houses with
front-yard signs on vacancies. The next three streets start with public
ground only. No model, driveway, door, marker, number or sale sign is
installed for an unbuilt lot. A saved Maple Lot 1 still has ID 14.
Keep the grass opposite each T available for a future right-angle access
road. Leave the curb and sidewalk continuous and the site free of buildings.

A `fourStreets` client can visit blocks 0–3. The server returns exterior
rows for Cedar and each later block with stored lots. Visiting a street
does not allocate homes. The store still owns the address catalog, claims,
permissions and parking. `housingBlocks` counts existing housing destinations
for the fallback picker. Omit `maple=1` for the H3 route and picker,
keeping the neighborhood-aware store.

## H5b · First purchase on an open street

At Willow Bank, fill the six Town homes first. The neighborhood application
then takes the first available address. Filling the last vacancy does not
build the next street. With no vacancies, purchases 15, 23 and 31 put the
first owner on Lot 1 of Maple Hollow, Fern Meadow and Birch Crossing.

The existing server transaction saves eight addresses, one owner and one
mortgage together. Only after success does the server broadcast the new
exteriors. The receipt stays with the buyer. Repeating the request returns
the existing home. A failed save leaves the street, loan and previous
addresses unchanged.

For a loop already in view, the client installs one home per frame and
reads the latest occupancy for each lot. The seven vacancies get signs.
A walker inside a new wall moves to that home's front path. The road, park,
vehicles and turnaround stay in place. A late visitor uses the same
server rows and door bindings. No new save fields are required.

Run `node game/network/browser/test_neighborhood_preview.mjs` for the
disposable two-observer check, including a blocked save, concurrent
purchases at a street boundary, retries, reconnect and restart.

## H5c · Extend the road after Birch

With no vacancies, purchase 39 opens Brookside at the fifth turn, on the
right. Each later block opens on its first committed claim. The original
four public loops remain in place. With an existing save the route reaches
the last established block, including when its owners are offline.

Only the end of the road has a roundabout. Keep its pavement and benches
until the new segment has a floor, an approach, street furniture and doors.
Swap the end cap for the straight link in place. A car can drive off a
retired ring. If it was parked on the old circle, restore it on the same
street near the road edge. Only parking again changes the saved position.

The client announces a growing lane and acknowledges both ends of its
loaded stretch. Keep the current street and at most one adjacent street
on each side. Start preparing a neighbor within 158 m of its origin
(178 m by car). Release it beyond 194 m or two blocks away. Each block
owns only its own eight door bindings. A passenger can delay crossing in
either direction. Extra exterior rows cover the current and neighboring
blocks beyond Birch. The housing store and fallback picker keep using the
original block and lot IDs.

Brookside uses the creek with a mill. Later streets reuse the three shared
greens with their own arches and park accents. Continue alternating sides
and keep the grass opposite each T available for future attractions.

Willow Bend Lot 8 has ID 109. The 13-block catalog and six Town addresses
allow a synthetic check of 110 slots. The real 100-profile and default
16-connection limits are unchanged. This is not a capacity test.

### H5 integration and remaining work

The opt-in route passed five Town–Brookside round trips on `a98ce38`.
One foreground Chrome tab on a Lenovo TB361FU drove with a desktop
passenger on an isolated server. Automated steering used normal vehicle
inputs through all 50 crossings. The test positioned players for boarding,
door visits and quest stops. Keep the H5 switches off by default pending
a separate rollout decision.

| Measurement | Result |
| --- | --- |
| Navigation to Town controls, including local transfer and sign-in | 21.63 s, uncontrolled cache |
| Ten drives, 48,464 frame intervals | 58.6 FPS, p95 22.3 ms, worst 66.6 ms |
| Brookside Lot 1 guest request to full swing | 1.43 s first, 1.01 s repeat |
| Worst guest opening frame | 111 ms first, 33.4 ms repeat |
| Chrome PSS in MiB after each Town dismount | 1,427 / 1,439 / 1,460 / 1,474 / 1,454 |

Every return released all streets. No orphan nodes appeared. The same
player, camera and fox persisted. Chrome started at 1,440 MiB, peaked at
1,479 MiB in samples and fell to 1,381 MiB while idle before clearing
the recording arrays. The recorder disconnected during export after the
final measurement. The trace was recovered in chunks. The 878 ms export
pause occurred outside gameplay.

The passenger disconnected after trip three and rejoined without a
duplicate. Both guest visits returned to the correct doorstep. A restarted
copy of the disposable store preserved the Café delivery step. Completing
the Library quest paid three stars once. Replaying the receipt paid zero.
Switching the desktop owner to the fallback picker and back preserved
Brookside Lot 1. The reopened store retained 39 owner and loan pairs
across 46 plots. Keep neighborhood storage enabled during route rollback.

#### Checks before enabling housing by default or increasing capacity

- Profile the first guest opening separately from the stocked furniture
  editor. The 111 ms gap overlapped 72 ms of `home/room.gd` preparation.
  Check full wait and time to walk through as well as the longest frame.
- Repeat the purchase and visit through the packaged Bank UI, then test
  reconnecting inside a home and on the far side of a crossing. Confirm
  locks, deliveries, furniture and parking survive a restart.
- Run the [simulated-player checks](#release-test-simulated-players)
  on disposable data. Two connected players and a synthetic last address
  give no evidence for higher concurrency. Check longer-session memory
  separately.

### Street geometry

The origin for block i is (−144 − 134i, 0, −12). The first seam at
x = −213.2 corresponds to local x = −53.2 and +64.8 on either side.


Both sides of each loop have 94 m of straight curb between bends
(local x = -52 to +42 in the rendered scene). Keep the entire driveway
flare on this straight. The nearest edge is 5.26 m from the bend.
The connected route has longer approaches than standalone blocks.
The western walking limit at Willow Bend is -1822 m. Keep the browser packet limits for
players, cars and dismounts in sync when extending the road again.
The connector centre is local x = -8. Each common is offset 58 m from the
block axis, at world z = -70 in Cedar and Fern, +46 in Maple and Birch. At a depth of
26 m from the axis, players and vehicles switch to residential coordinates.
The flag distinguishes an address from the same x and z on the through
road. Keep it with the car when parking or changing seats. The original
standalone map omits this flag. No home record or lot number changes.

In the loop, expand the central 12 m of the original block to 36 m,
leaving the outer yards at their original scale. The two rows of doors
and parking spaces move 12 m outward from the common. The through road
bends by 8.5 m and levels out for each junction. Both frames insert
16 m between the two middle plots, stretching only the centre 3 m of
the address grid. Convert both movement and seat offsets in world metres.
Keep these three implementations in sync.

- The Blender generator bends Town paving, sidewalks and driveway aprons.
- In `home/neighborhood/cedar_grove.gd`, the game places houses, mailboxes
  and parking markers. It sends walking positions back through `street_position`.
- In `network/browser/cedar_lane.mjs`, `worldPoint` positions people and cars
  for connected viewers. Vehicle steering uses world metres and converts
  back to block coordinates before checking the permitted lanes and parking.

Run the matching local server and Web pack together. Stored lots, standalone
blocks and the fallback picker use the existing coordinates. Run
`node game/network/browser/test_cedar_lane.mjs` from the project root to
check the former island, gates, inverse mapping and steering with a
passenger in both directions.

Run H3's checks below, including `test_neighborhood_preview.mjs` for
simultaneous claims, owner reconnect and the late observer. Rebuild the
four roads and their greens in `town_assets/town-road-art` after any change
to the shared survey or neighborhood driveway model. Leave off the flags
only for the Town grid.

~~~sh
blender --background --python build_town_road_art.py -- --cedar
blender --background --python build_town_road_art.py -- --maple
blender --background --python build_town_road_art.py -- --fern
blender --background --python build_town_road_art.py -- --birch
~~~

One earlier H4 Lenovo TB361FU pass on the winding layout measured 52.3 FPS
walking west through Cedar, 57.9 driving into Maple with a passenger and
37.1 walking back toward Cedar. No movement frame exceeded 50 ms. The
first guest opening at Cedar Lot 3 took 1.43 s with two intervals above
100 ms, peaking at 109.7 ms. The route and camera differ from the earlier
straight street checks. All 16 doors, 16 mailboxes and 16 driveway markers
matched their projected server positions to within 1 mm.

### Earlier two-street measurements

One Lenovo run showed 57.1 FPS walking west through the new gate, 55.6
driving west with a passenger and 25.4 walking east toward Town. The
eastbound median was 1,135 draws compared with 425 westbound. First guest
opening took 1.53 s and peaked at 149 ms, including 113 ms loading `home/room.gd`. Separate
that first use from repeat entry in future tests.

The western [skyline](../TOWN_STREAMING.md) improved the short eastbound
walk from 24.9 to 34.5 FPS on the Lenovo. On that build, separating the
[owner tools](README.md) reduced the first Maple guest opening from
1,572 to 1,383 ms and the time to pass from 1,472 to 1,262 ms. The worst
interval fell from 155 to 109 ms. One first and one repeat per version
give a spot check only. Repeat opening took 972 and 1,007 ms respectively.

Remaining work includes the first room script and setup (109 and 101 ms
intervals) and rebuilding a stocked editor (124 ms interval on reopening
with no script loads). Separate UI creation from rendering before changing
either. See the [H5 integration results](#h5-integration-and-remaining-work)
for the later route, memory and passenger reconnect checks.

## H3 · Walk or drive to Cedar Grove

Use a local preview with disposable server accounts, `--enable-home-visits`
and `--enable-neighborhoods`. Open `/?home-door=1&cedar=1` with streaming
Town interiors. Follow the west road past the Library and turn right
under the Cedar Grove sign. Lot 1 is on the northwest side of the loop. The two rows
use the original doors and share one streamed room with the six Town homes.

The browser draws block 0 at (-144, 0, -12) in Town. Walkers cross at
x = -79.2. The server switches occupied cars and both seats together only
when everyone in the car supports the route. Crossing peers see the same
public positions on both sides of the arch. The overlap ends at 40 metres.
Private rooms and other blocks stay separate. Only block 0 streams in H3.

The first visit displays eight numbered front-yard signs without writing
homes. The first eligible claim at the Bank when Town is full creates the
block and assigns the first empty lot. The server retains its original
block-local coordinates for door checks, yard upgrades, mailbox pickup and
parking. The public lot rows carry occupancy and exterior appearance only.

Omit `cedar=1` to use the original entrance and neighborhood scenes again.
Keep neighborhood support enabled on any server with expanded saves.
No migration or change to the default launch is required.

For regression checks, run `node test_cedar_lane.mjs` in
`game/network/browser`, the existing neighborhood store, preview and car
travel tests there, and the Godot script `test_neighborhood_packets.gd`.

## H2 · Walk into all six Town homes

Use a matching local browser build and account server with `--enable-home-visits`
and disposable profiles. Open `/?home-door=1` with connected Town interiors.
Omit the query to restore the previous route. No new lots or save migration
are required. Both rows use the same streamed room, with a separate hinged
door and numbered front-yard sign for each address. Only one door can hold
a pending request, grant or room at a time. Switching addresses cancels the
previous request. The connected route requires the server's plot in the private
homeScene message and ignores updates for any other address.

The door uses a fresh request ID for each tap. The server checks ownership
or visitor access at the original door location. The latch can move while
waiting, but the room stays unloaded until approval. Only an unfurnished
shell appears across the open threshold. The owner uses the account snapshot
on entry. Visitors receive the server's saved display after crossing into
private presence. The outside sign reads For Sale only for a confirmed vacant
plot. Crossing back, losing access and cancelling must all discard the room.

### Original house doors

The original front door opens at the recessed stoop on each tier. Keep the
server address and yard interaction radius fixed when upgrading a house.
The hinge, gate and narrow recess belong to the current facade. The sign
belongs to the yard. The matching interior leaf uses the same proportions.
The public doors still use the wider opening.

Run the headless Godot script `res://browser-preview/test-house-exteriors.gd`
after changing house art. It checks the imported panes, knob, hinge motion,
return to the closed pose, fixed trim and collision shape isolation.

One Lenovo TB361FU circuit with one foreground Chrome tab checked the
owner at Lot 6 and visits to Lots 2, 4, 3, 5 and 1. All six opened and
returned to the right path. Lot 1 first refused entry while locked. The
test placed the player near each door and walked through both ways.
Time from approved swing to passage was 1473 ms on first use and 669–700 ms
afterwards. The largest opening gap was 166 ms loading the home script.
The largest walking gap across twelve crossings was 80 ms.

### H2 recheck

- Seed a starter, cottage and family home on each side. Give the homes distinct
  wallpaper, furniture, pets and aquarium contents. Visit one locked home as
  owner and the other five as guest. Try a locked guest entry before unlocking.
  Verify the return path, released room, owner editor and read-only visit.
- Delay permission at one house and select another. Check that a late reply
  cannot open the new door. Walk away and check release. Confirm numbered
  signs in vacant yards and no signs at occupied doors on a mixed street.
- Run the socket test below for committed edits, restart and guest isolation.
  Check the browser quest buttons and Town touch controls hide during editing
  and aquarium viewing, then come back when closed.

### H2 Lenovo checkpoint

One foreground Chrome tab on a TB361FU. A short scripted check placed the
player near each threshold and walked through both ways. All 12 crossings
passed, including the visit after unlocking Lot 1. Timing starts at the
approved swing. Gaps are between game samples, in milliseconds.

| Lot in test order | Layout and role | Passable | Peak opening gap | Peak walking gap |
| --- | --- | ---: | ---: | ---: |
| 6 | Family owner | 1460 | 176.2 | 222.2 |
| 3 | Family guest | 694 | 30.2 | 70.2 |
| 4 | Starter guest | 702 | 25.0 | 59.3 |
| 2 | Cottage guest | 687 | 36.8 | 28.1 |
| 5 | Cottage guest | 670 | 33.5 | 29.9 |
| 1 | Starter guest | 677 | 23.9 | 27.2 |

The first aquarium panel had a separate 421 ms gap. Shader queries overlapped
that gap and the first furnished crossing. After hiding Town touch controls,
a single owner recheck measured 1694 ms to pass, 216 ms peak opening gap
(including 146 ms preparing reef_tank.gd) and 139 ms peak walking gap.
The browser launcher visibility change was checked separately on desktop.

### H2 first-use follow-up

On connected Web builds the first approved home door draws a stock fish,
water and glass over several frames in a temporary 16 × 16 viewport.
It uses no saved decor. Releasing the room also releases the sample.
The independent aquarium preview shares the sky and fog shader options,
with zero haze, and uses a smaller gradient. Its first layout runs after
viewport creation. Live visitor updates take priority over the initial view.

One short Lot 6 owner route per candidate on the same Lenovo, one foreground
Chrome tab. Compare the largest sample gaps below in milliseconds. The two
original H2 captures show the range before the change.

| Capture | Door opening | Crossing | Aquarium | Editor | Swing to pass | Tap to pass |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| H2 circuit | 176 | 222 | 421 | 115 | 1460 | 1819 |
| H2 owner recheck | 216 | 139 | 204 | 107 | 1694 | 2028 |
| Shader preparation | 153 | 80 | 230 | 114 | 1608 | 1954 |
| Staged panel | 173 | 68 | 121 | 140 | 1570 | 1950 |

The close-up linked zero new WebGL programs, down from five. The first
candidate still built the controls and viewport together. Splitting that
work and batching theme updates brought both target gaps below 200 ms.
The door's full wait remains within the two earlier readings. Watch the
first home/room.gd load (116 ms of a 173 ms gap), editor and aquarium on
the next combined route. These single runs are a prototype check only.

Recheck a furnished family home first after a fresh launch. Open its tank,
return to the editor, exit and verify the yard. Use the home aquarium
regression script for editing, feeding and guest updates and the socket
test for server persistence and permissions.

### H1 reference checks

- Run `node browser-preview/test-world-launch.mjs` and
  `node game/network/browser/test_home_visits_preview.mjs` from the repository root.
- Give the first account the starter house with saved decor. Lock the door.
  Check owner cancellation, entry, lock changes and the return to Town.
- Verify that the second account stays outside while locked. Unlock, visit,
  check read-only decor and same-house presence, leave, re-enter and relock
  from the owner account. The visitor should return to the front path.
- Delay a reply, walk away and try the same door again. Only the current
  request may open it. Wait out the grant and reconnect from inside.
  Require fresh approval. Verify the sign separately with an empty plot.

### H1 Lenovo checkpoint

One foreground tab on a TB361FU, separate local owner and visitor runs.
The owner cancelled a partial load before retrying. Lock changes used the
account action directly. In the visitor run a second socket played the owner.
Gaps are between game samples. Wait starts when the approved swing begins.

| Entry | Passable (ms) | Peak opening gap (ms) | Peak walking gap (ms) |
| --- | ---: | ---: | ---: |
| Owner retry | 1133 | 162.7 | 49.8 |
| First guest visit | 1331 | 176.6 | 50.7 |
| Repeat guest visit | 672 | 25.8 | 26.7 |

Watch the first loads of reef_tank.gd and home/room.gd. A short door
check does not cover all upgrades, editor actions, or all six plots.
See H2 above for the furnished family layout and switching doors while
awaiting a reply. Keep guest data out of outdoor previews.

## Walkthrough preview

Open `game/home/neighborhood/neighborhood_preview.tscn` and press F6 after
importing the project. Use WASD or the arrows to walk and right-drag to look.
Edit `neighborhood_block.tscn` for the green and layout, or `neighborhood_lot.tscn`
for the shared starter lot. Do not renumber the eight lot IDs. This preview does
not claim homes, connect to the server, or write saves.

## Store milestone: seventh home

Cedar Grove is visitable on day one without creating housing records.
The opt-in store allocates its eight lots when Town is full, then
fills its empty lots before opening another block. This is exercised by
disposable store and WebSocket tests. Neighborhoods are off by default.
An authenticated private HTTPS Family Desk deployment can opt in explicitly
with --enable-neighborhoods (or WILLOWBROOK_NEIGHBORHOODS=1 for Compose).
In an opted-in world, the Bank offers an application once the six Town homes
are claimed and lets players travel to an open block. Once a block opens, there is also a
signed Neighborhood Lane at the west end of Town, on the street by the
library intersection. Each block gets a stable name and uses the same
editable layout. The lane offers a destination picker when two or more
neighborhoods are open and preselects the owner's home block.
Travel on foot or stop an owned car under the sign and interact.
Passengers go with the driver in the same seat on both legs. At the west end,
turn around the little park; its benches work like the other seats. Every
lot has a driveway that supports the owner's Park at Home and Call Car Home
actions. Returning on
foot goes back to the entrance you used; cars return to the west street.
The original six homes and their mortgages survive loading and adding blocks.
An expanded save requires the opt-in store; restore the backup if rolling back
to a build without neighborhood support.

Run: `node game/network/browser/test_neighborhood_store.mjs` and
`node game/network/browser/test_neighborhood_preview.mjs`.

## Playable preview and remaining release checks

- Reuse the editable Godot neighborhood block: two rows of four lots around a
  small green, each with named door, safe exit, mailbox and yard markers.
- Keep the home ID separate from its address (zone, block, lot). Add the server-side
  assignment to the Bank UI only when the scene and home routes are ready. Keep existing
  home IDs, owners, mortgages, furniture, locks, yards, pets and pending deliveries.
- Make the Bank, My Home and Visit a Friend use server-provided addresses. Load
  only the block being visited. Scope outdoor presence to the specific block,
  and return players to the correct door after an interior visit.
- Verify the real game entry path: claim from the Bank UI, walk to the seventh
  door with a friend, visit, exit to the safe marker, and log in after restart.
  The socket test covers simultaneous claims, block isolation, owner and guest
  authorization, exit packets and persistent addresses.

## Release test: simulated players

Run capacity and stress benchmarks against a disposable server and save directory, never the live family instance.
Drive the regular browser WebSocket protocol using distinct test accounts.
Start with 6, 12 and 16 concurrent players; also try 24 and 32 after the original cap passes. The server still defaults to 16; the preview cap can be overridden for tests. Use a crowded Town run plus a run spread across Town and
multiple neighborhood blocks. Include movement, zone changes, housing visits,
save acknowledgements and reconnects. Record CPU, memory, update delay, outbound
traffic and save/reconnect errors. Compare the same player count in Town alone and with an active Paintball match; record per-process CPU, median and p95 world-update gaps, and save acknowledgment times. Set the recommended cap from measured results
with headroom; these counts are test targets, not capacity promises.

Run one real tablet alongside the simulated players for FPS, input responsiveness
and reconnect checks. Keep account limits and minigame room sizes separate from
the server concurrency setting.

## Post-deploy smoke test: Wi-Fi tablet and cellular phone

- [ ] Pass the disposable laptop benchmark first. Check the family build and its
      backup before running a short live test at a load already verified.
- [ ] Sign into separate accounts: a tablet on home Wi-Fi and a phone on cellular
      with Wi-Fi disabled. Stand in the same spot in Town at the same time. Record
      whether the tablet uses a direct LAN URL or the family tunnel; Wi-Fi alone
      does not mean the tunnel was bypassed.
- [ ] During the same bounded bot run, compare visible movement smoothness,
      input responsiveness, and reconnect behavior on both devices. Note any
      stutter timestamps alongside server CPU and world-update gaps. If only
      the phone stutters, check the cellular path and device before blaming
      the server.
- [ ] Stop if regular players see disruption. Use tagged temporary bot accounts
      that do not claim lots. Disconnect them, remove only their test accounts
      and data, and verify existing family saves are unaffected.

The Godot route test covers safe exits from both rows and the return to Town:
`godot --headless --path . --script res://game/home/neighborhood/test_neighborhood_routes.gd`.

For the isolated Town-only baseline, run:

```sh
node game/network/browser/benchmark_world_preview.mjs 16 30
node game/network/browser/benchmark_world_preview.mjs 32 30
```

The harness starts its own loopback server and disposable accounts in a
separate process. It has no option to target the family server. Run the mixed
Paintball and actual device tests before a live capacity decision. For the
matching mixed baseline, add `--paintball /absolute/godot /absolute/project`.
The last two simulated accounts enter an actual worker-backed match. Linux
reports the worker CPU and memory separately from Node.
