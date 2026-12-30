# Island travel by sea and air

The [W9 handoff](W9-integration.md) covers the shared world default in
the connected preview, rollback, Lenovo results and remaining work.

For the full game, start with the [connected preview](#i9---connected-game-preview).
The earlier milestones below describe standalone test scenes. The normal
Web export ignores this directory. The connected preview needs the staged
client and matching local host. The standard game
keeps the current activity routes. Travel recovery and progress belong
to the server. Use disposable accounts for the preview.

See the [O1 ocean survey](O1-ocean.md) for the proposed Reef crossing,
coverage, exit risks and instructions for generating the offline chart.

See the [W0 shared outdoor foundation](W0-shared-world.md) for the original opt-in
Town view, region coordinates, rollback and migration inventory.

## O8 · Passing charters and platform pets

Use the O7 ocean preview with transparent water. Stage the updated
connected voyage, voyage crew, ocean field, Reef art and surface shader.
Use the matching ocean chart on the local preview host. Keep the normal
traffic subscription on. Add `&charter-effects=0` to remove only the
overhead wash and hum while preserving the boat and reboarding.

The diver takes the velocity along the heading from the interpolated
hull segment. The short wake uses existing foam on both sides of the
surface. One looping motor follows the same envelope. Both fade from
2 to 10 m of depth and from 5 to 26 m horizontally. No new messages,
body, camera, save data or downloaded audio. A stationary, hidden,
stale or replaced boat goes quiet. Pets on the deck follow in world
space and use the existing Town gait clips. Seats and swimming reset
the follow position.

The O6 surface mask also blocked divers from reaching the observation
window. Below the floating disk, divers can now swim through with a
1.4 m ceiling. The server validates depth and seabed. The surface mask
still controls walking, paddling and rescue. Keep the disk centered
8 m north of the chart ladder if changing the platform.

Run these checks against the staged project.

- `node tools/island_i1/charter_view_checks.mjs STAGE`
- `node tools/island_i1/ocean_chart_checks.mjs STAGE`
- Copy `test_charter_wash.gd` to the stage and run
  `godot --headless --path STAGE --script res://test_charter_wash.gd`.
  Expect the PASS line and no assertions.

One instrumented Lenovo TB361FU run with one Chrome tab, disposable
accounts and a scripted desktop Chrome captain compared eastbound day
and westbound dusk with the same diver near Town (-28.9, 284.44).
The effects switch was off first, then on. The same shader ran in both.
The host jumped between noon and sunset at turns. The diver refreshed
immediately. The captain's regular clock poll lagged those forced jumps.
Use the separate paired desktop recording to check synchronized light.

| Lenovo diver | FPS | p95 ms | Worst ms | Frames over 100 ms |
|---|---:|---:|---:|---:|
| Effects off | 44.0 | 28.4 | 136.4 | 1 |
| Effects on | 44.9 | 27.1 | 35.6 | 0 |

Keep one nearby hull. No speedup claim from this short sample. The fox
resumed run, walk and idle after the swim. Audio playback and clearance
were instrumented. Speaker loudness still needs a listening check.
Before O9, review the two surfacing gaps of 209.4 and 206.9 ms with
the boat stopped and both effects silent. The trace includes first
uses of WebGL programs and shader status waits. Gear setup reached
193.6 ms and early swimming reached 199.2 ms. Track repeat memory
and recovery in O9. The crossing comparison predates the separate
glass clearance fix. A focused dusk swim on the Lenovo reached the
pane, rose to the ceiling and swam out at 41.7 FPS. Two early swim
frames of 208.2 and 202.1 ms preceded the window. Investigate these
and the surfacing frames before expanding the effects.

## Wading before O8

Use the O7 connected preview and stage the current player, Reef,
diver presentation, voyage crew, connected link and voyage, ocean field
and pickup scripts. Keep clear water on. Only a server-provided sand
exit with a valid ticket allows an automatic landing. The game uses the
same exit transaction and dry checkpoint as the previous button.
The standing rig follows the bottom while the swimming body stays
at or below the surface. Wading does not earn dive distance.

For a quick check, swim north toward open sand near Town x = -23.
Stop at waist depth, retreat until the swim animation returns, then
hold toward the beach. Check that the camera keeps its direction,
the outfit stays equipped and walking continues on the sand. Repeat
without gear. Do not expect automatic exits at piers or cliffs.

## Shared ocean surface before O8

Use the same O7 preview host and
`?island-travel=1&ocean-crossing=1&clear-water=1`. Add `&scuba-water=0`
to compare the previous look without turning off clear water. Include
`game/scuba/reef_swell.gdshaderinc` alongside `reef_surface.gdshader`
when staging the preview. The include supplies the shared wave pattern,
glints, day and night colors and viewing angle in Reef coordinates.

Town, the ferry and the beach retain their existing opaque bay mesh.
The sailing view keeps the baked shallows and fish shadows beyond a
42 m-wide moving mesh. Its clear region fades from 10 to 20 m, with
wave displacement tapered at the edge. Boats, the platform and ordinary
swimmers can use this without preparing a dive. Equipped swimmers keep
the original view below the surface and get the wider window above it.

Check the same platform walk, swim, charter, jump and descent with clear
water in both builds. Compare movement separately from boarding, suit
preparation and first water entry. Include a daylight look at the ferry
and beach piers. The sky and fog can still change on camera handoff.

## Diver shoreline · O7 follow-up

Keep the O7 clear-water flags. The full waterfront uses the boat's existing
175 m approach and 225 m release distances from the island centre. Only
the display meshes move between the camera worlds. Walking, shops and
fishing remain owned by the ferry strip. In the Reef viewport the beach
proxy has a separate visibility switch from Snowbell and Lantern Key.
The diver borrows the static charter deck separately, since the sailing
view already owns it and the shared coastline omits it.

For a short check, enter from a stopped charter south of the island.
Swim north, surface and look toward the beach pier from about 47 m.
Look for the textured shore, shops, palms and complete pier and check
that the three placeholder roofs disappear. Verify the ladder lands on the
same pier with the gear still worn. The diver camera can see up to 142 m above the surface
near the island and retains the shorter underwater range.

## O7 · Ocean missions and dive credit

Use the O6 switches and chart below with the matching browser and host code.
The shared clock, cargo, races and personal mission records remain on the server.
Stock and O4/O5 previews retain their previous movement rules.

* The host starts a dive on equipped entry. A separate identifier survives
  pickup cancellations, resurfacing and sector changes. A verified exit at
  shore, ladder, charter or rescue completes the dive once. A disconnect
  returns to the saved dry checkpoint and discards unfinished distance.
* The existing 60 m threshold counts active swimming across the chart.
  Both samples must be at least 0.5 m below the surfaced pose. Idle current,
  boarding, travel, loading, surface swimming, scooters and animal rides do
  not count. The client indicates swim input. The server checks the gear,
  position, elapsed time and speed and never accepts a distance or reward.
* Existing fish and scenery sectors unload. The turtle, Coral Kingdom and
  patrol use separate activation areas on that same stream. Their controllers
  and prepared actors remain in memory to preserve progress and avoid rebuilding
  on every pass. Keep an active escort, rescue or tow running. The shared
  wildlife clock advances even when the patrol is asleep.
* Run `node ocean_mission_checks.mjs STAGE` and
  `node ocean_peer_checks.mjs STAGE` here with a staged O6 project.
  The first exercises credit, pickups, checkpoints and repeated receipts.
  The second uses two local WebSockets and disposable server profiles to check
  equipped appearance, zone changes, restart and dry access restrictions.

## O6 · Connected ocean preview

Start from the O5 stage with clear water. Copy `ocean_field.gd` and
`ocean_grid.json` from this directory to the project root, including the
JSON in the Web pack. The host reads the same grid from the stage.
Use `islandTravel(stage,{oceanEntry:true,openOcean:true})` with
`?island-travel=1&ocean-crossing=1&clear-water=1`. Omit openOcean on
the host to return to the previous strip. Keep movingJumps separate.

* Walk toward open sand on Willowbrook Island to enter the water.
  Keep moving toward dry sand to wade and walk out automatically.
  Choose **Climb** at a ladder (touch, G or L3).
  Snowbell and Lantern Key have steep banks and
  dock entries. Stay clear of buildings and piers when wading.
* The host checks the water mask, safe coast exits, diver poses and
  last dry landing. No new activity or save file is attached to a tile.
  A stopped boat needs clear water beside it. Move inward at the outer
  edge if neither side is clear. Moving jumps remain a local trial.
* The grid stores one-metre navigation and two-metre height samples in
  the existing Town and Reef frames respectively. Leave the nine Reef
  sheets in place. The renderer budgets 9 surface or 25 underwater
  slots of 32 m each, including slots reserved for original art.
* After geometry changes run `node bake_ocean.mjs STAGE ocean_grid.json`
  here, stage that output, then run `node ocean_audit.mjs STAGE` and
  `node ocean_chart_checks.mjs STAGE`. Run Godot headless against the
  stage with `--script res://test_ocean_field.gd` after copying the test
  there. The audit samples metre centres and eight boat headings. It
  does not establish clearance for every continuous hull orientation.

## O5 · Independent pickup on the Reef trial strip

Use the O4 preview below with clear water enabled. Include
`ocean_pickup.gd` in the root of the staged project and keep
`ocean_pickup.mjs` beside the host. The ordinary game is unchanged.
The existing host flag `movingJumps:true` remains for controlled testing.

* Use **Call rescue** (K or right stick click) on the surface. Check the
  dock, confirm, then board deliberately. Cancel with the button, Escape
  or B. A missed or blocked pickup offers a separate confirmed return.
  The ladder, original charter and submerged emergency help still work.
* A passenger can take a stopped charter or tow independently. A swimmer
  gets a warning when it leaves. Another stopped captain can invite the
  nearest eligible swimmer within 6 m (K or right stick click). Use **Join
  charter** (G or left stick click) to accept within ten seconds. An
  original swimmer's seat takes priority. No automatic boarding.
* The server owns the route, checks clearance, limits one request per
  swimmer and invalidates old tickets. The returning tender has no
  charter lease. A boarding diver exits through the standard Reef cleanup.
  A disconnect cancels pickup. For 15 seconds a nearby stopped charter
  can restore a free original crew seat. Otherwise use the dry checkpoint.
  Restart discards live boats and restores server gear and safe landings.
* Run `node ocean_pickup_checks.mjs <stage>` and the O4 checks below.
  These use local fixtures for both jumps, invitation checks, a lost
  boat, cancellation, timeout, blocked water, dry restart and diver credit.

One Lenovo TB361FU run on 29 Dec 2026 used one Chrome tab, transparent
water, a charter positioned at A, injected touch and gamepad input and
a second scripted WebSocket account. The captain jumped at 2.5 m/s.
The passenger saw zero speed, took the helm and reached 4.92 m/s.
The swimmer cancelled, recalled, boarded and returned. The geared
jump used a stationary charter. The tender detoured around the anchor.
Both returned to the platform ladder. No client errors or lost gear.

| Leg | Confirm to offer | Board to ride | Ride to deck | Ride fps | Ride p95 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Surface | 758 ms | 37 ms | 837 ms | 39.4 | 48.7 ms |
| Surfaced diver | 5375 ms | 257 ms | 5044 ms | 36.3 | 67.4 ms |

Short samples include screenshots. Largest frame gaps in ms were 736.5
on admission, 144.5 launching, 153.2 on first splash, 217.6 during gear
preparation, 250.9 entering Scuba, 174.2 during the geared approach,
121.0 accepting and 117.9 returning. Reef preparation ran again on the ride.
Profile before attributing the approach spike. Check two human players,
physical controller prompts and wider coastal routes before opening moving
jumps generally. Inbound boats are shown to the caller. Other nearby deck
players see occupied tenders. O6 needs routes beyond this surveyed strip.

## O4 · Ocean entry trial

Use the O3 staged Web project with updated game scripts and
`islandTravel(stage,{oceanEntry:true})` on the host. Use `?island-travel=1`.
O4 includes the shelf. Omit the host option for the original lane.
Only add `movingJumps:true` for controlled tests with a known way back.
Use the O5 checks above for independent rescue.

* Walk off a clear side of the platform pier or use the ladder. The posts,
  docked hull, platform and limits of the surveyed strip still matter.
  Ungeared swimmers paddle on the surface with Town controls. No ropes.
* After the Dive Master introduction only the platform locker changes gear.
  Server gear persists through travel and walking. Wearing gear starts
  Scuba in the water when preparation succeeds. If the Reef is late or
  unavailable, surface controls and pickup stay live.
* Within 13 m of the trial station south of the ladder, use Jump in, J or
  LB. A still brakes at the helm. The host checks the projected path.
  A captain jumping stops the boat. A passenger can leave it moving.
  Approach your own slow charter and use X or E. In Scuba confirm with A
  or cancel with B. Surface pickup is direct.
* Run `node ocean_entry_checks.mjs <stage>` for the local host fixtures.
  Use `connected_checks.mjs` with the same argument for the original route.

One single-tab Lenovo TB361FU Web run on 29 Dec 2026 used a test charter
positioned at A after normal boarding, touch and an injected gamepad.
The ordinary swim averaged 47.2 fps over 13.5 s, p95 39.0 ms, worst
46.9 ms. The prepared jump reached Scuba in 169 ms. Cancel and reboard
worked. An immediate LB repeat turning at 3.75 m/s used surface fallback
and returned to the same boat before preparation finished. The desktop
turn reached Scuba. Host fixtures covered both seats.

Keep investigating the 758 ms admission frame, gear-up frames to 150 ms,
two initial wet frames at 150 and 144 ms, and repeat preparation after
pickup. The second job became ready 4.10 s after the first reboard.
The short wet sample includes controller activation and instrumentation.
Measure before retaining a warm scene. Recheck the pier camera, physical
pad and two live crew members during O5. Keep moving jumps gated.

### Clear water from the platform and while swimming

Add `&clear-water=1` to the connected O4 preview. The same nine shallow
meshes stay resident from deck to surface swim, ladder and window. The
patch follows the swimmer independently of the dry checkpoint. Visibility
still fades at grazing angles and outside the shallow bay. While using
clear water, the camera lifts over the pier and shortens its reach under
the striped shelter. Omit the flag for the original water and framing.

One Lenovo TB361FU run on 29 Dec 2026, with a single Chrome tab, compared
with the saved O4 swim at fe21dc0. Both follow the same four moving legs.
The tablet stopped for screenshots outside the timed legs.

| Surface swim | Seconds | FPS | p95 frame | Worst | Frames ≥100 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Earlier O4 baked | 13.50 | 47.18 | 39.0 ms | 46.9 ms | 0 |
| Clear | 13.51 | 42.62 | 40.6 ms | 54.6 ms | 0 |

The clear run kept one patch instance through the route and never prepared
or loaded the Reef scene. Two frames ≥100 ms occurred during admission
(727 and 106 ms). This short comparison includes the framing changes and
ordinary run variation. Keep the opt-in control for further comparisons.

## O3 · Open Shelf crossing

Use `?island-travel=1&ocean-crossing=1` on a staged connected preview.
Remove the second flag for the original platform-only Reef boundary.
The optional clear-water experiment is independent. No charter jumps,
ordinary ocean swimming, new rewards or server changes in this phase.

From the platform ladder swim via O1 station A to B. Stay shallow over
the Coral Kingdom ridge (about 1.1 m deep on the direct line) or pass
between the towers near Reef Z 32.75 at 3 m depth. The rock is solid.
The open strip runs along Reef X −58 down to −144 and Z 28 to 72.
It is a trial area with outer limits. The original movement and sand
edges at −58 and −64 are now passable. The city objective stays in
the actual city arm.

The shelf uses a single 1,440-triangle safety mesh. Both camera and
swimmer use the same piecewise planar heights with the original sand
clearance. This finite strip remains resident throughout the dive.
Twenty 24 m detail sectors use the existing Reef streamer, with rock
and grass at 42 m, release at 58 m. A local Blue Tang shoal follows at
28 m and releases at 42 m. No second floor or world handoff. Nearby
sand stays clear and the depth haze increases offshore. Retain only the
shelf mesh and packed Reef template between dives on the same deck.
Climbing frees the actual world. Leaving the platform clears the cache.
The hidden viewport lays out the HUD at the deck size. Subsequent
resizes, controller changes and activity updates still trigger layout.

### Focused check · 29 December 2026

One physical TB361FU pass, Chrome 159, one tab, local disposable account,
sunset, instrumented Web export. Automated touch and controller inputs,
five captures, then one step-in repeat. The desktop preflight also passed.
Use the Godot headless script `res://game/scuba/test_ocean_shelf.gd` at
`--fixed-fps 60` for a 3 m swim with detail withheld, failed tile and
recovery, floor triangle checks, portrait layout and resource release.

The Lenovo swimmer crossed the old movement limit and sand edge both ways, reached approximately 16 m twice, surfaced twice and returned to the ladder. The route averaged 40.4 FPS with a 37.6 ms p95. The worst frame near the old edge was 44.3 ms. The repeat dive took 4.59 s from selection to controls.

| Lenovo interval | Frames | FPS | p95 | Worst | ≥100 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Swim including turns and captures | 2462 | 40.4 | 37.6 ms | 131.0 ms | 3 |
| Both directions from X −55 to −68 | 262 | 41.26 | 32.7 ms | 44.3 ms | 0 |
| Beyond original sand | 1469 | 44.74 | 29.4 ms | 116.5 ms | 1 |

At most 16 of 20 detail sectors were loaded together, with
2 remaining near A on return. The whole stream registered
52 releases. Godot video memory peaked at 246.43 MiB
on the swim. The two post-climb readings were 217.8 and
217.8 MiB. This short check cannot establish long-run stability.

| Timing in ms | S5 diagnosis 1e0f9a7 | O3 |
| --- | ---: | ---: |
| First gear choice to ready | 5842 | 6186 |
| Ladder choice to controls after preparation | 1581 | 1454 |
| Repeat choice to ready | 3244 | 3184 |
| Repeat choice to controls | 4925 | 4595 |
| Activation frame, first / repeat | 333.1 / 353.9 | 136.5 / 105.0 |

Both entries prepared the HUD at 1152 × 648. No extra layout appeared at
activation. The controller hint change still triggered a layout after
admission. Two route gaps (104 and 131 ms) came on the first move toward
A, the latter overlapping that layout. The 116.5 ms gap offshore at Reef
(−82.19, −8.81, 64.48) had no change in residency counts. Cause unknown.
First preparation was 344 ms longer than the archived sample. Repeat
preparation still constructs fresh gameplay nodes. Keep both under review.

Use the older S5 trace for context only. Different route and peer setup.
The comparison includes animation and preparation on repeat. The new
test does not recreate S5's full multiplayer or jump sequence. Leave the
charter and shore rules for O3A and later. Check the waterline over
the shallow crest and review recorded frame gaps before expanding.

## O2 · Clear water over the Reef

O2 introduced `&clear-water=1` aboard a charter and at the platform
window. See O4 above for the expanded coverage. Remove it to use the
baked surface. Keep the existing traffic settings. This is a surface
experiment only. Boat physics, underwater controls, progress and host
admission stay unchanged.

Near O1 stop A, a small transparent plane fills a matching hole in the
opaque ocean. It uses the same wave phase, sunset tint and baked atlas.
The central area fades down the baked terrain and shadow schools as the
live bed appears. At grazing angles and by 20 m the old surface takes
over. Nine existing sand, rock and coral mesh pieces load one per frame.
The boat and the platform window use the same nine pieces and 12 visual
fish in one mesh. The equipped diver moves
between the portrait viewport and the main world, with one rig active.
The clear patch unloads after leaving the area. Other Reef sectors and
open ocean remain baked. No full Reef scene is required.

### Original surface comparison before the rock moved

One local Lenovo TB361FU pass per setting from f62a4cd, Chrome 159,
same instrumented pack, sunset, three disposable peers, one browser tab.
Each run used the platform window first, reversed out, crossed the
shallows twice at up to 14.5 m/s with a moving diver, stopped, swapped
the helm and sailed away. Two screenshots on the east pass, none west.
The first window includes shader setup. This short pair cannot measure
long-term memory growth or run-to-run variation.

| View | Baked FPS | Clear FPS | Baked p95 | Clear p95 | Worst baked / clear |
| --- | ---: | ---: | ---: | ---: | ---: |
| Both crossings | 42.42 | 37.7 | 37.6 ms | 41.3 ms | 46.1 / 68.5 ms |
| West without screenshots | 42.74 | 37.34 | 36.8 ms | 41.8 ms | 43.5 / 68.5 ms |
| Above 13.5 m/s | 40.55 | 37.17 | 35.6 ms | 40.7 ms | 43.6 / 59.2 ms |
| Leaving berth in reverse | 39.58 | 33.62 | 43.3 ms | 48.8 ms | 137.2 / 134.7 ms |
| Captain at rest | 40.77 | 36.95 | 38.0 ms | 42.6 ms | 45.9 / 50.4 ms |
| Passenger at rest | 43.54 | 40.3 | 39.4 ms | 39.6 ms | 54.0 / 40.3 ms |
| Sail away | 42.14 | 40.45 | 36.6 ms | 40.9 ms | 52.6 / 52.6 ms |
| First window approach | 47.52 | 39.0 | 34.4 ms | 86.8 ms | 89.0 / 111.1 ms |

Keep the clear patch optional and proceed to O3. Sailing stayed above 37 FPS on average across the passes, but the clear view cost 11% and turning slowed more. Try trimming the nearby geometry before making it the default.

The captain and passenger could see the equipped diver beside the hull. The screenshots show no obvious square seam, double swimmer or glare hiding the boat. The first rock on the Shell Cove rim obscured the diver through the platform glass on the first run. For the initial retest the window drew only sand and a small school behind the diver.

Baked frames of 100 ms or longer included admitted 202.3 ms, invite 158.3 ms, launch 137.2 ms.
Clear frames of 100 ms or longer included admitted 211.5 ms, window 111.1 ms, invite 104.6 ms, launch 134.7 ms.
That scripted peer could report a position inside solid rock, so this
comparison only checked visibility. The short cutaway retest recorded a 133.1 ms worst opening
frame and 39.4 ms p95. Only the window was retested.
Godot video memory peaked at 223.41 MiB on the clear
crossings and measured 219.71 MiB after departure. The
probe confirmed all pieces and the fish school released. Keep the
original surface as the rollback and proceed to O3 independently.

### Before O3 · Swim under the glass

Moved the first Shell Cove rim bank from Reef (−2.2, 30) to (−5.7, 32).
Its top is now 4.90 m below the surface, previously 0.67 m. Preserve the
random draw in the generator to keep the rest of the Sanctuary fixed.
The sector builds collision from the visible mesh. All four garden meshes
matched the originals byte for byte. Rebake the distant water from the
new Sanctuary and skip floating platforms when drawing coastlines.
The glass now uses the boat's full patch with no camera cutaway.

One automated swim on the physical Lenovo TB361FU, Chrome 159, one tab,
clear water enabled, sunset. A desktop player watched through the glass.
Both used the same local instrumented build based on f5ea4ad. The diver
equipped gear, entered at the ladder, swam past the pane and back and
returned to the deck. The observer saw the equipped diver with all nine
pieces loaded. At 1.72 m depth the diver came within 1.1 cm of the pane
center outbound and 5.7 cm inbound. Zero collision frames on the crossing.
One slide contact on ascent after clearing the pane did not block return.

The crossing including screenshot pauses took 4.96 s over 148 frames,
29.87 FPS, p95 43.8 ms, worst 109.0 ms on approach. Outside that interval
the largest gaps were 750.1 ms at admission, 158.4 ms equipping, 357.7 ms
entering the water, 122.0 ms starting to swim and 101.5 ms returning.
This checks reachability and visibility. It does not repeat the sailing
comparison or establish the cause of the frame gaps. Keep clear water opt-in.

## I10 status and remaining work

The five mixed Lenovo trips at `257325f` preceded the polish and controller
changes. The later checks covered two sailing loops at `4264018` and focused
boarding at `b74aaf7`. No single run covered all routes on the final revision.

- **First boarding** on the Lenovo peaked at 157.1 ms in
  Godot and 155.6 ms in Chrome, down from 250.7 and 244.4 ms. Selection
  to controls took 1.569 s. Repeat on the final build with a passenger,
  check cancellation, and watch the first draw when steering away.
  Investigate frames above 100 ms and review any at or above 200 ms.
- Reported **video memory** rose from 191.23 MiB
  to 211.25 MiB after one return and settled at 211.19 MiB after two.
  No tracked crossing nodes survived. Check longer sessions across ship,
  plane and race transitions. Seven long frames on the second return
  followed the recorder's polling interval. Collect incremental samples
  before attributing those stalls to the game.
- Keep the **Snowbell race interface** out of the walking approach.
  Profile first kart interaction and solo grid setup independently.
  The earlier Lenovo check recorded 378.5 and 685.2 ms frames respectively.
  The extra race-start wait is accepted for now. Check a manual shortcut
  lap, jump landings and the wake during tight turns.
- The physical **Xbox controller** reconnected at rest, and a
  passenger took and returned the helm. Test controller loss under power
  and a network interruption during shared docking. Verify crew recovery,
  safe ports, pets, licenses and server progress on both clients.
- Before activation, decide how the **standard export and host** will
  include the staged resources and travel adapter. Check classic routes,
  guided rides, fishing, the multiplayer rally and a mixed journey with
  entry disabled again. Keep the existing fallback and verify recovery
  with a disposable server store before changing defaults.

## S5 diagnosis and S6 preparation

**Defer the swim control optimization.** One Lenovo TB361FU route on
`1e0f9a7` recorded three full layouts per entry. The first ran in
`reef.gd` on account binding with a 2 × 2 viewport. The size change
then supplied 1152 × 648. During the first physics tick, the manta
nursery changed its remembered mode from -1 to idle and requested another
layout. No WebGL program links occurred inside the measured handoff.

| Entry | Transition | Bind | Resize | Nursery |
| --- | ---: | ---: | ---: | ---: |
| Ladder | 333.1 ms | 56.8 ms | 65.9 ms | 54.5 ms |
| Step | 353.9 ms | 76.9 ms | 73.7 ms | 78.0 ms |
| Jump | 305.5 ms | 58.4 ms | 52.3 ms | 53.4 ms |

Aim for one layout at the final size before swim input begins. Initialize
the nursery's actual control state before that pass. Preserve later
orientation, viewport, controller and activity changes. Verify the first
manta ride and multiplayer controls. The two potentially redundant passes
cost 111–155 ms together. Savings and a transition below 200 ms remain
untested. Repeat selection reached controls in 4.93 and 4.96 s, including
3.28 and 3.36 s rebuilding the world. Keep freeing each Reef on climb.

## S6a · One charter overhead

In the connected preview a diver subscribes after entering the Reef.
Append `&reef-traffic=0` to the island travel URL before loading to skip
the subscription. This leaves the shallows and normal Reef session alone.
The host sends one crewed boat within 36 m, up to 20 m deep, through
the existing session. It sends the transient craft ID, Reef X/Z and yaw
with a server tick. No crew profiles, extra saved data or collision bodies.
The client interpolates three shared meshes, hides them in caverns or
beyond 32 m and clears the view on withdrawal or after 600 ms of silence.
The retiring Reef owns the view.

Run `node tools/island_i1/charter_view_checks.mjs <staged-project>`
against the matching chart. The inverse transform uses the scene origin
and rotation from the same chart as the shallow seabed. Steer along
Town Z 284.44 across X −58.90 to 1.10 and back. The midpoint maps to
Reef (−13.23, 14.74), 10 m south of the ladder and clear of shore.

**Measured from 37acfd3 plus S6a.** One desktop run and one Lenovo
TB361FU Chrome run, one tab, disposable accounts, shared day. A scripted
desktop captain used the regular login, board, helm and tow protocol.
The diver held position during passes, surfaced through the stopped
boat, swam back and climbed. The hull cleared after both range exits
and tow. The old Reef was released. No browser or game errors logged.

| Lenovo passes | FPS | p95 | Worst | Peak draws | Peak video MiB | Hull JSON bytes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Off, east + west | 46.87 | 26.6 ms | 71.5 ms | 106 | 242.14 | 0 |
| On, east + west | 47.30 | 26.5 ms | 61.0 ms | 120 | 242.14 | 9,852 |

Each east pass included a screenshot. West without capture peaked at
31.8 ms off and 31.2 ms on. Treat these as similar in one short run.
The nearest passes were 0.17 and 0.19 m from the diver. The view agreed
within 1.7 cm and 0.024 degrees at matching ticks. At the crossing it
trailed the captain's received state by roughly 0.18 s (2.5–2.6 m at
14.5 m/s). This estimate includes buffering and sampling. It is not a
comparison of two rendered screens. Keep the delay visible in S6b checks.

The Lenovo ascent peaked at 67.4 ms. Desktop ascent reached 115.6 ms
with a 95.4 ms WebGL program query. The tablet still recorded a 351.6 ms
entry and 154.3 ms initial swim before the captain joined, with visibility
off. Keep the S5 follow-up open. No release decision from this run.

## S6b · One swimmer seen from the surface

A charter occupant or an observer using the platform window can see a
single diver. The observer subscribes through the existing travel session.
The server sends the nearest fresh, shallow, connected diver within 26 m
in the same snapshot as the rider roster. On climb the roster replaces
the silhouette. A stale pose expires after 650 ms and a stalled observer
hides the mesh after 600 ms. The switch `&reef-traffic=0` disables both
S6 views in the connected preview.

The temporary swimmer uses the same mask, tank and fins for everyone.
Only the transient ID, location, heading, motion and depth cross between
views. The flat mesh follows the actual position and fades with distance,
depth, viewing angle and moonlight. The water is opaque. Deck and hull
geometry cover the swimmer. It fades out by 8 m, above the highest
Crystal Caverns ceiling at 11.5 m depth. Revisit that rule if shallow
caves are added. A future polish pass could match earned gear colors.

**Measured from bc57b7e plus S6b.** One desktop route and one Lenovo
TB361FU Chrome route with no other tabs. A second disposable account
sent scripted poses at sunset. The tablet observed the window, climb,
re-entry, boarding, two-way passes, stationary charter, disconnect and
tow. No observer loaded the full Reef. The depth cutoff was exercised
with a synthetic deep pose. Host checks cover the cavern and the atomic
handoff between swimmer and rider. No duplicate or lingering swimmer
was seen. The stopped boat had no lingering wake.

| Lenovo segment | FPS | p95 | Worst | Peak video MiB | Added swimmer JSON |
| --- | ---: | ---: | ---: | ---: | ---: |
| Hidden, both directions | 43.61 | 38.5 ms | 47.5 ms | 218.61 | 0 B |
| Enabled, both directions | 42.83 | 38.2 ms | 70.8 ms | 218.61 | 12,400 B |
| Visible frames within those passes | 43.36 | 38.0 ms | 45.3 ms | 218.61 | — |
| Shallow window sample | 51.99 | 26.3 ms | 47.7 ms | 202.58 | — |

Near the diver the median rose by one draw in each direction. The
70.8 ms frame was during the turn before the swimmer appeared. Both
eastbound passes included a screenshot. The westbound peaks without
capture were 47.5 ms hidden and 41.9 ms enabled. The fixed swimmer
aligned within 1 cm. On the moving approach to the window the estimated
delay from pose send to sampled display was 117–182 ms. The view cleared
about 120 ms after the disconnect request. This was a scripted partner,
with no second rendered screen. One short run cannot establish long-term
memory behavior or the combined cost of two rendered clients.

Track the 149.3 and 145.2 ms launch frames separately. Both occurred
with visibility off. The first included WebGL shader checks. The second
is unattributed. S5 entry remains open. Keep the five-trip run for S7.

## S6b.1 · Animated swimmer

The connected preview uses the multiplayer diver model, fitted with
the public character and equipped look verified by the host. A single
256 × 256 transparent viewport renders the idle or swim animation.
The result is projected onto the surface with the S6b fade and hull
occlusion. The water remains opaque. No second Reef or save is created.
The last model stays in memory for reuse while the voyage is alive.
Out of sight, its animation and render target stop. A different character
or kit replaces it. This trial covers one swimmer without a mount.

Add `&reef-traffic=flat` for the S6b silhouette or `&reef-traffic=0` to
disable both surface and overhead views. A host without appearance
fields also gets the silhouette.

One desktop route and one Lenovo TB361FU Chrome run with all other tabs
closed, from 11dd207. A scripted second account supplied the moving
diver at sunset. The matched east and west legs used the temporary
swimmer first and the animated rig second. The window showed the
animated kit first, so both sailing passes used a warmed voyage.

| Lenovo | FPS | p95 | Worst | Swimmer JSON |
| --- | ---: | ---: | ---: | ---: |
| Temporary, both directions | 43.74 | 39.2 ms | 48.6 ms | 12,577 B |
| Animated, both directions | 42.21 | 38.7 ms | 73.2 ms | 19,104 B |
| Temporary in sight | 43.24 | 39.8 ms | 48.6 ms | |
| Animated in sight | 40.93 | 36.8 ms | 73.2 ms | |

Keep one animated diver for the preview. The tank, fins and swim clips
were visible through the window. Median draw calls near the swimmer
increased by 13 on each heading. Video memory rose from 202.66 to
209.60 MiB across first appearance and peaked at 225.63 MiB on both
legs with the model retained. Check first sight at sea separately.
The first visible window frame took 103.1 ms. A later 90.9 ms frame
included shader checks. The 234.7 ms admission frame preceded the
swimmer, and 148.0 and 136.2 ms launch frames occurred with the rig
paused. Keep these logged. The westbound no-capture peak was 48.9 ms
animated. Climb, depth fade, range exits, disconnect and tow passed.
No full Reef was loaded. This check does not establish the cost of
transparent water, rideable creatures or multiple visible rigs.

Desktop browser frames were recovered in batches after recording
stalled. The separate desktop wire log was lost. Byte counts above
use the complete tablet recording and exclude transport overhead.

**Next, S6c.** Add a short wake and depth-dependent engine sound to the
diver's view. Compare sailing and swimming separately and check idle,
disconnection and range cleanup before expanding to more boats.

## S5 follow-up · Waterline hitches and connected horizon

Keep the gear-up animation and the three entry styles. The connected
Reef skips the two standalone island backdrops. The independent boat
ride keeps them. The charter chart and the real islands are unchanged.

One matched sunset route per build on a Lenovo TB361FU. Baseline is
the saved S5 run at `985fae9`. The follow-up ran once with one Chrome tab,
a disposable server account and a second simulated diver. Times below
are milliseconds. Transition is the Godot frame ending at swim activation.
Early swim is the longest subsequent frame through the first move and turn.

| Entry | Transition before → after | Early swim before → after | Dive to controls before → after | Dive to move and turn before → after |
| --- | ---: | ---: | ---: | ---: |
| Ladder | 1092.9 → 338.5 | 368.4 → 223.3 | 2371 → 1593 | 3809 → 2673 |
| Step | 509.4 → 305.6 | 150.4 → 151.1 | 5060 → 5119 | 5852 → 5916 |
| Jump | 519.3 → 299.2 | 144.1 → 142.8 | 5028 → 4896 | 5821 → 5723 |

**What changed.** Desktop markers isolated 192 ms in the first bubble
audio start, 31–33 ms on each Reef activation and two HUD layout passes.
The Web build now streams the bubbles and waves. Static bodies enter
the private physics world in batches during preparation. Dynamic bodies,
scripts and input stay asleep. Binding the account sizes the HUD once.
The Lenovo measured 0.4–2.1 ms to start bubbles and 1.0–1.2 ms to enable
the viewport after the change. The older tablet trace lacks operation
markers, so the amounts saved per change on the tablet are unknown.

**Earlier measurements.** The measured handoff code took 87–98 ms, including
55–58 ms in layout. Another 206–239 ms elapsed before the next Godot
sample, spanning rendering and the next engine update. Browser frame
gaps peaked at 233, 200 and 211 ms through the first turn. No shader
links were captured during the three handoff gaps. Ten followed during
the first swim, none during repeat swims through the first turn. The later
diagnosis above accounts for two additional layout passes. Repeat selection still
rebuilds the private world for 3.54 and 3.32 s before descent. The
number of entry frames over 100 ms was unchanged overall at 17.

**Checks.** One automated touch entry and two simulated gamepad entries.
All three moved, turned and climbed back, then the player changed at the
locker. No browser errors or unexpected credit. The connected probe found
neither legacy coast on any entry. Headless tests exercised camera height
changes in the connected world and the full standalone return. The latter
needed an obsolete test reference to AVATARS updated to avatars_script.
No physical controller, audio listening session or extended swim was
included. This is a short comparison with visibly different frame peaks,
not a long-run benchmark.

## S5 · Reef Platform round trips

Keep the S4 gear-up animation. The connected preview follows the equipped
character down the ladder, off the side or off the board. Cycle entries with
R or Y at the ladder. Dive with E or X. The underwater view reuses the
platform meshes and the original Reef, including the shared clock and
server account. The old Dive Shop route stays available.

Use **Ladder** to get sonar guidance. A second request after staying within
about 1.5 m for just over three seconds offers **I'm stuck**. Confirm to
return to the deck. This tests lack of progress, not physical entrapment.
The server checks proximity or the stationary request before releasing the
diver. Quick dips earn no credit. Change clothes at the locker.

One Lenovo TB361FU Chrome tab, one sunset route with a second socket,
a cancelled descent, then three short swims and a change back into clothes.
The ladder used automated touch. Step and jump used simulated gamepad input.
All three reached the same Reef, moved, turned and climbed back. Zero
captured browser errors. Each prior private world was freed after climbing.
All returns had 3,335 nodes and zero orphan nodes at the sampled frame.

| Entry | Swim active | Moved and turned | Confirm to deck | Peak entry frame |
| --- | ---: | ---: | ---: | ---: |
| Ladder | 2.37 s | 3.81 s | 1.33 s | 1,093 ms |
| Step | 5.06 s | 5.85 s | 1.37 s | 509 ms |
| Jump | 5.03 s | 5.82 s | 1.38 s | 519 ms |

Times start with Dive. The first Reef was prepared during gear-up. Repeat
selections include 3.31 and 3.26 s rebuilding the private world. Movement
and turn include the probe's input delays. Gear to walk was 6.88 s and
gear to ladder was 7.85 s. Gear to first turn was 13.85 s including the
intentional cancellation, clock switch and screenshot waits.

**Original S5 performance hold at 985fae9.** The first handoff coincided with a
989 ms browser frame gap. No shader links were recorded in that long
interval. Nine links followed during initial swimming, with 368 and 349 ms
Godot frames. Check viewport resizing, layout, account binding and the
first full Reef draw separately before attributing the delay to shaders.
Check the 402 ms first HUD draw and 14 gear frames over 100 ms too.
Repeat climbs peaked below 100 ms. First climb peaked at 106 ms.
The view into the ladder can include a canopy post at the right edge.

Run the connected host checks against the staged project for paired
returns, a repeated receipt, a qualifying trip, blocked entry, a distant
climb, stationary rescue and disconnect recovery. These passed locally.
Still verify a physical controller, live cargo and race invitations across
a clock change, item reconciliation and longer memory behavior. The short
route used a fixed sunset and disposable accounts. No production saves.

## S4 follow-up · Keep the deck animation

The accepted version at `9f475cd` supersedes the earlier S4 holds below.
The locker starts a skippable gear check after the server confirms the
outfit. Skipping releases movement while preparation continues. Cancelling
releases the private world and keeps the server-confirmed outfit.

One Lenovo TB361FU pass per version, archived Coral Kingdom and gear-up.
These are short single-tab observations. Town controls changed between them.

| Measure | Coral Kingdom | Gear up |
| --- | ---: | ---: |
| Longest controller frame | 196.5 ms | 149.7 ms |
| Longest interface frame | 193.3 ms | 110.9 ms |
| Longest material frame | 180.2 ms | 151.1 ms |
| Preparation frames over 100 ms | 12 | 10 |
| Walk to ladder | 15.62 FPS | 47.16 FPS |
| Walk p95 / peak | 106.8 / 106.8 ms | 35.7 / 38.0 ms |
| Gear selection to ladder check | 6.12 s | 7.49 s |

The animation covered the full preparation on this run. It delayed the walk
until 6.50 s after selection. Investigate the material frame with four shader
links, controller compilation, canyon setup (141 ms) and interface layout.
There were separate 185 and 134 ms frames boarding and leaving. Reported
video memory at readiness rose from 227 to 235 MiB. Recheck memory over
repeated trips in S7. Raw results are under `outputs/S4-gear-up` in the
local testing workspace.

## S4 · Coral Kingdom on deck

Keep the change. The longest Coral Kingdom frame fell from 191.0 to
47.8 ms. The six frames together took 196.0 ms. The deck stayed responsive
through that work, with essentially the same total wait at the ladder.

| Lenovo TB361FU | 9aa761a | Staged |
| --- | ---: | ---: |
| Coral Kingdom peak, first preparation | 191.0 ms | 47.8 ms |
| Coral Kingdom peak, retry | 151.4 ms | 34.2 ms |
| Time inside Kingdom setup calls, first | 143.5 ms | 83.1 ms |
| Gear selection to deck readiness | 6.110 s | 6.120 s |
| Wait after reaching the ladder | 4.872 s | 4.857 s |
| Retry to ready | 3.217 s | 3.237 s |
| First preparation FPS / p95 | 18.23 / 137.2 ms | 19.14 / 122.8 ms |
| Preparation frames over 100 ms | 14 | 12 |
| Walk to ladder FPS | 15.45 | 15.62 |
| Reported video memory at gear selection | 200.28 MiB | 206.37 MiB |
| Reported video memory at readiness | 222.05 MiB | 227.16 MiB |

Build the eight tangs, course and crown in separate steps, then place one
hermit per frame. Reuse the matching arch, crab and shell meshes. The loose
shells retain separate materials so they do not glow. Restore progress only
after all three crabs exist. The original shop still runs the steps together.

One new single-tab run against the archived run on the same Lenovo, using
Chrome 159, the same Web engine, noon start, platform route and local
disposable accounts. The retry followed an injected missing resource.
Both attempts produced all 37 launch sectors, eight fish, four markers,
three crabs and three shells. Cancellation, refreshed lighting and release
passed. Desktop tests also covered mid-build cancellation, herding, shell
delivery, rewards and saved progress. This measures readiness on deck.
Swimming from the platform is still S5.

Hold before S5. The main controller (196.5 ms), HUD (193.3 ms) and material
draws (180.2 ms) still interrupt movement. Aim for 30 FPS while moving.
A single comparison cannot establish a sustained FPS or memory change.

## S4 follow-up · Shorter deck preparation · hold before S5

One new Lenovo TB361FU run with one Chrome tab, compared with the archived
S4 deck run. The earlier measurement predates the HUD order correction in
929fcc5. Same on-demand Web engine, fixed noon start, platform route and
disposable server fixture. These numbers end at readiness on deck.

| Metric | S4 | Follow-up |
| --- | ---: | ---: |
| Gear to ready | 7.834 s | 6.110 s |
| Wait after reaching ladder | 6.491 s | 4.872 s |
| Retry after simulated failure | 4.353 s | 3.217 s |
| First preparation FPS / p95 | 17.32 / 165.4 ms | 18.23 / 137.2 ms |
| Walk to ladder FPS | 14.43 | 15.45 |
| Gaps over 100 ms / at least 200 ms | 22 / 3 | 14 / 0 |
| Controller load frame | 359.7 ms | 196.8 ms |
| Camera and HUD peak | 292.2 ms | 178.8 ms |
| Material reveal peak | 196.8 ms | 183.2 ms |
| Turtle setup peak including garden | 247.9 ms | 110.7 ms |
| Peak reported video allocation | 221.0 MiB | 222.1 MiB |

Keep activity scripts as scene resources. Splitting the controller into
inherited scripts made desktop loading worse. The scene keeps the activity
references after the original shop releases its staging array. Draw sky and
HUD separately, gather launch sectors before revealing materials, and prime
effects in their own viewports. Pebble's family shares geometry while each
turtle keeps its own pose. No geography or server changes.

Preparation still misses 30 FPS. Investigate the controller, Coral Kingdom
(191 ms), materials and HUD next. Consider staging distant activities later.
If the remaining wait needs cover, animate the character fitting the suit
and tanks in view of friends on deck, like ferry boarding. Leave cancel
available and keep readiness independent of animation timing.

The tablet verified 37 launch sectors, retry, night refresh, release and
departure. Away from preparation, admission peaked at 636 ms and sailing
away at 144 ms. Desktop verified both original dives and returns, turtle
rescue, night progression and cancellation. The native gameplay tests
still report two MP3 objects at shutdown. The Web runs reported no errors.

## S4 · Prepare the Reef on deck · performance hold

The connected preview keeps the existing shop trip playable. After an
introduced visitor docks, the locker finishes preparing first. The deck then
reads a limited set of shared files. Only a successful **Put on gear** reply
starts building the Reef. **Check dive** (R or Y) tests readiness and samples
the current light. A premature request stays on deck while movement continues.
**Cancel dive** (Escape or B) releases the prepared scene. A failed load
offers **Retry**. Reboarding and disconnecting also discard the job.

S4 stops before water entry. The tiny private viewport has disabled processing
and input. It prepares the existing layout, activities, materials and launch
sectors without changing the active camera, audio or server zone. S5 will
need to own the actual handoff and return path. To roll back the prototype
as a unit, use the preceding revision `0ffbcbc` in a separate checkout.

One TB361FU run per build, with one Chrome tab and a disposable local account.
Door interaction to passable took 1.787 s on the original connected Island.
The first return went to the standalone shop, so there was no second door.

| Original Web trip with Skip | First | Repeat |
| --- | ---: | ---: |
| Resource preparation across frames | 2.167 s | 0.397 s |
| Time inside the 27 dependency loads | 1.255 s | 0.023 s |
| Reef setup to input binding | 1.823 s | 1.537 s |
| Input binding to observed controls, including first draw | 2.428 s | 0.523 s |
| Choose Dive to movement and turn | 8.269 s | 3.531 s |
| Largest gap during departure | 4432 ms | 2091 ms |
| Return to shop | 2.402 s | 0.202 s |

The prototype took 7.834 s from gear selection to readiness, including 6.491 s
after walking to the ladder. Retry after an injected missing file took 4.353 s.
These times exclude water entry. The first preparation averaged 17.3 FPS
with 165.4 ms p95. Of 22 gaps above 100 ms, three exceeded 200 ms. Start with
`reef.gd` (360 ms), final layout and first draw (292 ms, four WebGL links)
and turtle setup (248 ms). Keep those off the path for casual visitors.
Target at least 30 FPS while moving before starting S5.

Both paths preserved the seeded catch, pet and dive count. The original
dives saw a scripted friend. The deck check verified daylight to night,
37 launch sectors, retry, cancellation, release and sailing away. The final
HUD ordering change to avoid drawing before the submarine exists passed on
desktop only. From the project root run
`godot --headless --path . --script res://game/scuba/test_reef_preparation.gd`
for the isolated lifecycle check.

## D3 · One shared Reef

The connected preview has one Dive button. The shop shows the time until
night or reminds a returning diver about an unfinished moon jelly circle.
The server opens new circles only at Night. After a diver swims 0.2 radians
around a colony the server saves eligibility for that colony privately.
The diver can finish after sunrise while the sky brightens for everyone.
Reconnects preserve eligibility but require a fresh lap. Completion clears
the pending site and saves the reward together. Use `--clock=off` to restore
the original trip choices. The platform entry change is still ahead.

Run `node game/network/browser/test_reef_night.mjs` from the project root.
Coverage includes daytime claims, a friend arriving near dawn, a restart,
daytime completion, duplicate credit and the original clock-off rules.
Separate local checks covered clock schedules, invitations, cargo, races,
photos, rescue and the native dive. A fresh desktop noon visit showed a
seven-hour wait with ordinary swimming available.

One TB361FU Web run used one visible Chrome tab, disposable accounts, a
scripted second client and time jumps on the test host. The Reef and diver
instances survived sunset through noon. A friend joined at night and stayed
through dawn and daytime. The diver earned five Stars once during sunrise.

- Existing shop Dive to controls with Skip took 10.17 s, including a 6.35 s
  gap. Scripted relocation to the colony then had 224, 299 and 330 ms gaps.
- Completing the circle with a friend averaged 29.96 FPS over 205 intervals.
  P95 was 48.2 ms with 120, 155 and 131 ms stalls. Peak reported video
  allocation was 201.63 MiB. This is a short scripted check.
- Forced night and noon changes had 134 and 247 ms gaps. No 100 ms gap
  occurred during the sunrise change. See the follow-up below. Profile entry
  separately for S4.

### D3 · Diver lamp at sunrise

The first removal of the diver's point light at the end of sunrise triggered
four WebGL program links. Delaying removal of that light alone moved the stall
with it. With the shared clock, the lamp now follows the diver and fades to
zero energy while the beacon and other night effects hide.

One paired TB361FU check against `ea60cf2` used a single Chrome tab per run,
a scripted friend and a storm at Moonbell. The last six seconds of sunrise
ran at normal speed. Two nine-second laps used the touch motion vector.

| Godot measurement | Original | Zero energy |
| --- | ---: | ---: |
| Peak at end of sunrise | 217.1 ms | 48.2 ms |
| New programs at transition | 4 | 0 |
| Swimming FPS / p95 | 32.66 / 40.3 ms | 31.55 / 41.0 ms |
| First lap peak | 51.0 ms | 116.5 ms |
| Second lap peak | 56.6 ms | 46.2 ms |

Two first-lap program links had shader lengths and defines matching the
original no-omni variants. Track the 116.5 ms first-use frame and check
daytime speed on a longer route during S4. One pair cannot establish a
steady FPS cost. The second lap had no new program links.

## D2 · Blue moonlight and warm windows

The D1 clock now drives the Town sky, fog, ambient color and directional
light, the Woods trail and fireflies, island sand and trees, charter water,
deck and lighthouse. The Town light reaches the streamed runway and live
doorway views. Night uses the existing lighting rig with shadows off.
Window glow uses material overrides on named glass surfaces. Single-palette
art, distant building proxies and street furniture do not have separate
glowing panes. Existing interiors keep their own lighting.

Start the connected preview as in D1. Use `--clock=off` to disable both
the clock and its outdoor lighting. The screenshot time offsets belong to
the disposable test host only. The server still defaults to its local day.
Dive selection, wildlife eligibility, camping progress and saves are unchanged.

For the curve regression, copy `test_world_light.gd` into the root of a
connected stage and run Godot there with
`--headless --script res://test_world_light.gd`. The check covers both
hour-long fades at 100 ms resolution, the exact endpoints, sand tint,
window isolation, released references and the daylight fallback.

### D2 Lenovo comparison

On top of `99c9cd1`, two one-tab TB361FU runs used the same Web pack,
separate local origins and disposable test accounts. The host started the
enabled route at 18:20 and ran at normal speed through the start of the
window fade. The probe positioned the player at the pier, then used the
real ferry interaction. Each setting has one sample.

| Lenovo | Clock off | Sunset |
| --- | ---: | ---: |
| Navigation to Town admission | 31.48 s | 30.93 s |
| Pack resource duration | 19.57 s | 19.22 s |
| Interaction to grounded beach | 12.46 s | 12.45 s |
| Ferry FPS / p95 | 51.62 / 29.5 ms | 51.64 / 30.6 ms |
| Longest ferry frame | 129.9 ms | 136.4 ms |
| Godot ferry frames over 100 ms | 3 | 2 |
| Coast video memory | 191.00 MiB | 191.25 MiB |
| Chrome PSS at coast | 1510 MiB | 1523 MiB |

The recurring crossing and landing gaps remain. The sunset run also
had a 196.1 ms frame at the scripted move to the ferry landing. The
first lamp sample above zero occurred before that move. Keep an eye on
this transition. The single pair cannot establish a load-time improvement.

Desktop checks covered the four café views, both sides of the open door,
the runway and the Woods. After the timed crossing, the Lenovo captured
the same four phases from the beach and through the platform glass.
Night sailing averaged 39.96 FPS with a 41.1 ms p95 and a 128.5 ms turn
frame. The final approach peaked at 43.7 ms, docking at 56.5 ms and deck
walking at 40.1 ms. The full Reef stays separate.

### D2 · Original first charter draw

Two Godot frames exceeded the 200 ms review threshold during first
boarding at night. Chrome recorded two 222.2 ms gaps. The extra off run
extended the control through the helm and stopped there. It used the same
game code, with a shorter probe and no four-phase screenshot sequence.

| First boarding | Clock off, last run | Night | Earlier S3 |
| --- | ---: | ---: | ---: |
| Selection to controls | 1363 ms | 1894 ms | 1636 ms |
| Voyage attached | 184.4 ms | 191.6 ms | 181.4 ms |
| Water visible | 29.8 ms | 125.9 ms | 42.6 ms |
| Boat layers visible | 70.2 ms | 226.6 ms | 116.1 ms |
| Detailed beach, first frame at 304 draws | 72.8 ms | 227.3 ms | 88.3 ms |

These are whole frames at preparation counters 8, 11, 12 and 14.
Draw counts match across all three captures. Both 200 ms frames occur
after resource count stabilizes. The clock was steady at night. The
data do not separate shader compilation, GPU work and cache order.

### Before D3 · First boarding trace, 29 December 2026

At `af7fefe`, a temporary instrumented export ran twice on the TB361FU.
One visible Chrome tab, disposable local profiles, same pack and route
through the ferry to a 1152 × 648 charter view. Clock off first, then
steady 22:00 with blue moonlight and warm windows. No phase jumps or
screenshots during boarding. Existing browser and driver caches stayed
in place. Both runs reached a safe boat with helm controls available.

| First boarding, ms | Off | Night |
| --- | ---: | ---: |
| Selection to controls | 1390.9 | 1431.1 |
| Attach frame | 180.4 | 203.8 |
| First sky frame | 68.0 | 28.6 |
| Water | 28.5 | 31.0 |
| Boat layers, 123 draws | 74.5 | 79.5 |
| Detailed beach, 304 draws | 75.4 | 76.5 |
| Largest Chrome animation gap | 177.8 | 200.0 |

The two 227 ms frames did not repeat. Each draw group linked four
programs with identical vertex and fragment source hashes across settings.
The off path linked four more programs on the sky frame. The lit path
uses the Town sky with reflections disabled. It linked none on that frame.
At night, departure setup took 1.5 and 1.4 ms on the boat and beach
frames. Rendering took 70.8 and 69.1 ms, including 33.3 and 30.1 ms in
WebGL compile and link status checks.

A fresh desktop Chrome profile hit those same shader groups. Link status
checks alone took 163.5 of 200.1 ms and 129.1 of 166.0 ms. This supports
a first-use shader or driver wait as a possible cause. The original
Lenovo capture lacked WebGL timings, and the new pair shares device caches.
Neither establishes the original cause or a permanent fix.

Keep D2 lighting. **Attachment still needs follow-up.** The 203.8 ms
night frame included 150.3 ms attaching the scene, then a separate
29.0 ms texture upload call before drawing. Sky assignment and tint
inside attachment took 0.3 ms combined. There were no program links
on that frame. The earlier S1 trace also found an upload after attachment.
Identify the texture and split that work across preparation frames
before changing the artwork. Keep measuring total wait and cancellation.
The local D2-boarding data bundle contains the raw traces, hashes,
frame breakdowns, screenshots and probe sources.

### Before D3 · Breaking down the attachment hitch

On `2fe00b0`, one TB361FU run repeated the lit ferry-to-helm route at
22:00 with one visible Chrome tab, disposable local accounts and the
same 1152 × 648 charter viewport. Selection to controls took **1386 ms**.
The attachment frame repeated at **199.1 ms** (previously 203.8 ms).
Chrome's longest boarding gap was 200.0 ms. The boat and detailed beach
frames were 87.0 and 75.6 ms. No WebGL program linked on attachment.

| Inside attachment frame | Lenovo ms |
| --- | ---: |
| Construct voyage, including 25.2 ms reading and parsing routes | 30.0 |
| Add to scene tree and run ready methods | 117.5 |
| Other work inside the attachment call | 0.3 |
| After attachment until pre-draw | 36.9 |
| Pre-draw to post-draw | 9.8 |
| Remaining frame work (rounded) | 4.7 |

The attachment call took 147.8 ms including setup around construction
and tree entry. Inside tree entry, the environment took 35.6 ms including
25.6 ms loading and binding the seabed and 1.4 ms for fish. Beach, pier
and boats took 31.2 ms. Air travel setup took 34.0 ms including 21.8 ms
for two pilots. Assigning the shared sky material and applying sea light
took 0.4 ms together. These timings overlap their parent rows.

**The late uploads are from the Sky Pilot signs.** After attachment and
before pre-draw, the Lenovo sent 24 small 256 × 256 and nine 512 × 512
luminance-alpha images. The seventh larger call took 24.2 ms. In two
desktop runs of the same diagnostic pack, skipping just the two
`Label3D` nodes in `voyage_cross.gd::_pilot` removed all nine larger
uploads and left all 24 smaller ones. This identifies the trigger.
WebGL call time can include earlier queued work. The desktop comparison
does not predict how many milliseconds deferral would save on the Lenovo.

**Next experiment.** Give the connected client a compact route resource.
The 1,523,603-byte `routes.json` costs 9.1 ms to read and 16.1 ms to
parse. Removing only the replay paths leaves 383 bytes of compact JSON.
Keep the full file for the host, replay viewer and tests. Then stage the
pilot signs separately during preparation, before they can come into view.
Keep the pilots, lettering, lighting and seat checks. Compare full wait,
peak frame and cancellation, and check that the stall has not moved to
the airfield or Snowbell. No gameplay changes were made in this trace.
The local D2-attachment bundle includes the probes, raw data and timings.

### Before D3 · Compact route chart and staged Sky Pilot signs

Keep both changes. One new first boarding on the Lenovo TB361FU used
the same 22:00 ferry-to-helm route as the attachment trace at `3a08a3f`.
Both ran with one visible Chrome tab, disposable local accounts, existing
caches and a 1152 × 648 charter view. Lighting and sign styling are unchanged.

| First boarding, ms | Previous trace | Compact chart and staged signs |
| --- | ---: | ---: |
| Selection to controls | 1386.0 | 1386.6 |
| Route read and parse | 25.2 | 0.3 |
| Attach call | 147.8 | 128.2 |
| Attach frame, also the worst frame | 199.1 | 172.2 |
| Sign frame | Included in attachment | 30.8 |
| Largest Chrome animation gap | 200.0 | 166.7 |
| First boat draw | 87.0 | 78.1 |
| First detailed beach draw | 75.6 | 76.6 |

The peak fell 26.9 ms. The full wait was effectively unchanged. Both
captures had five Godot frames above 100 ms. The nine 512 × 512 glyph
uploads moved to the sign frame. No individual one took longer than
0.2 ms there. During attachment a WebGL `getParameter` call took 27.5 ms
instead of the earlier 5.1 ms. Queued work may be surfacing at a different
call. Keep this and the earlier first-draw spikes on the watch list.
One paired comparison cannot establish a cold-cache guarantee.

The connected Web pack shrank from 100,597,116 to 99,075,112 bytes
in the instrumented builds. The chart is 383 bytes. The full replay file
remained byte-identical. The desktop probe cancelled between attachment
and signs, returned to walking with no retained voyage nodes, then boarded
successfully. Native checks verified one original label at each gate in
both staged and direct entry. The connected host checks passed. No new
Lenovo flight or Snowbell trip was run. Local traces are in D2-compact.

## D1 · Shared server clock

The connected preview defaults to the host's local civil day. Sunrise runs
from 06:00 to 07:00, day until 18:00, sunset until 19:00 and night until
06:00. These are provisional local times. The schedule follows the calendar
through daylight saving changes. It needs no saved epoch or external service.

Use the I9 preview command below. Append `--clock=fast` for the 36-minute
test day (3 minutes of sunrise, 18 of day, 3 of sunset, 12 of night) or
`--clock=off` to disable D1. The ordinary host stays unchanged. Run
`node tools/island_i1/test_connected_clock.mjs` from the checkout root.

The host sends the current interval and the following boundary on welcome
and in response to a periodic time check. Clients use monotonic ticks,
compensate for round-trip delay and ease small adjustments. The HUD shows
the phase and time remaining along the Town-to-beach route. The original
optional Town weather display has priority if enabled. D2 will handle
lighting. D3 needs a short-visit policy before restricting activities.
Quests, fishing timers, player saves and existing dive choices stay separate.

For a later installer, let a parent choose one reference city on the host.
Use its coordinates and IANA time zone to supply a solar schedule in
`connected_clock.mjs`. Keep city details server-side and weather optional.
The phase boundaries on the wire remain UTC milliseconds.

### D1 checks

On base `3f9729d` plus D1, one TB361FU pass per setting used the same
instrumented Web pack, a single Chrome tab, separate local origins, a
desktop protocol peer and disposable profiles. The probe positioned the
player at the landing and used the normal ferry interaction.

| Lenovo | Clock off | Server local |
| --- | ---: | ---: |
| Navigation to Town admission | 30.29 s | 34.01 s |
| PCK resource duration | 18.89 s | 22.06 s |
| Ferry to grounded beach arrival | 12.45 s | 12.46 s |
| Ferry FPS / p95 | 51.49 / 30.9 ms | 51.27 / 30.8 ms |
| Godot frames over 100 ms | 125.7, 102.1 ms | 129.0, 112.8 ms |
| Coast video memory | 191.02 MiB | 191.32 MiB |

Most of the startup difference tracked pack resource timing. Recheck with
more samples before attributing a startup cost. Both runs hit long frames
at about 5.2 seconds (+6 resources) and landing (+58 nodes). The enabled
run also had a browser-only 111.1 ms gap at 3.39 seconds. No Lenovo frame
reached 200 ms after admission. Keep these in the D2 comparison.

All 44 tablet samples and 24 peer observations agreed on the daytime
interval. A separate desktop accelerated check crossed sunrise after an
actual tab suspension and reconnect, with 43 matching browser samples.
Track the 548 ms desktop frame around reconnect and screenshot capture
separately. Isolated socket checks covered a simulated empty ten minutes,
restart, late join, disabled mode and unchanged profiles.

## S3 · Share the deck

In the connected preview, talk to the Dive Master in the Dive Shop once,
even with a saved dive log. The server checks a recent shop pose near the
counter before recording the conversation. The shop keeps its original
dives, rewards, aquarium and gear menu. There is still no waypoint.

Use the action button (E, A or X) near the glass, a free bench, the
lockers or the south ladder. The window looks directly through the
deck at the moving S1 shallows. The shaded seats are shared. Anyone
can swim inside the ropes and climb back out without a dive or a
reward. Use the north pier to leave independently. The existing
rescue action also works from the water.

Preview an outfit in the existing locker. Cancel discards the draft.
**Put on gear** saves the complete look only after the host verifies
the introduction, on-foot position at the locker and earned tiers.
Restart returns a geared player to the safe deck landing. Boarding
puts the equipment away and preserves the saved look and dive count.
The seat and swimming position are temporary. The server stores all
progress. No save migration or browser storage is required.

Run `node tools/island_i1/connected_checks.mjs <stage>` against a
disposable connected stage. The two-client check includes a new and
a returning account, denied changes, a host restart, seat contention,
surface swimming, independent boarding and rescue. The clock experiment
comes next. Full platform dives and live diver silhouettes remain S4
and S6 respectively.

### S3 · Lenovo check

One TB361FU trip on 29 December 2026 with a single Chrome tab, local
server and disposable account. The route used automated steering and
button input. It started with the introduction complete and five dives.
The driver cancelled one preview, saved Tiger reef and Sunburst together,
swam to the ropes, returned to the ladder and called a new charter in
133 ms. Tow returned to the platform. Rescue restored beach movement.
The account still had five dives and the saved look. The Reef scene and
script were absent from Godot's resource cache at the post-tow check.

| Segment | FPS | p95 | Longest frame |
| --- | ---: | ---: | ---: |
| Approach | 46.4 | 33.3 ms | 36.6 ms |
| Dock alongside in 4.60 s | 48.0 | 36.7 ms | 73.2 ms |
| Turn and walk to stations | 48.3 | 32.8 ms | 42.5 ms |
| Window and shaded seating | 54.5 | 24.7 ms | 45.3 ms |
| Surface swim and ladder | 50.7 | 32.4 ms | 47.0 ms |

Follow up on the locker before underwater entry. Opening had a 392.3 ms
frame. The first changed preview had a 450.5 ms frame during the screenshot
window and another at 110.3 ms. Reopening and changing two items in one
scripted step took a 363.0 ms frame. Saving to visible gear took 298 ms
including a 221.2 ms frame. Separate preview creation, first draw and
capture cost in a focused check. The ferry also had one 133.1 ms frame.
First boarding took 1.637 s with eight gaps above 100 ms, worst 181.4 ms.
Keep that previously tracked issue separate. No further tablet runs.

### S3 · Locker follow-up before D1

One instrumented TB361FU session at `0c67586`, one Chrome tab, local
checkpoint on the platform, no screenshots. Separate each button press
by at least one second. Start with five dives and outfit `00001`. Try
Tiger reef, switch back to stock, repeat Tiger reef and cancel. Reopen,
select Tiger reef and Sunburst fins and equip. The saved outfit was
`11001` with the same five dives. Timing probes stayed in a disposable
export. These are individual samples with instrumentation overhead.

| Action | Longest frame | Handler | WebGL programs linked |
| --- | ---: | ---: | ---: |
| First opening | 425.3 ms | 351.1 ms | 5 |
| First Tiger reef preview | 158.5 ms | 102.7 ms | 1 |
| Repeat Tiger reef preview | 125.5 ms | 86.4 ms | 0 |
| Reopen | 137.3 ms | 118.7 ms | 0 |
| Switch tabs without changing gear | 111.9 ms | 75.0 ms | 0 |
| Equip and redraw on deck | 141.4 ms | 38.6 ms | 2 |

The first script load and its dependencies took 171.4 ms. Viewport
setup took 33.3 ms, creating controls through initial layout took
64.8 ms and preview setup took 77.4 ms. The following frame took
116.7 ms with 106.6 ms between draw signals. The earlier 450.5 ms
sample mixed opening, a suit change and a capture window. Its exact
breakdown remains unknown.

The repeat suit handler rebuilt and posed a diver in 50.5 ms and
refreshed the menu in 34.0 ms. Within the rebuild, `suit()`
in `game/scuba/dive_look.gd` spent 18.8 ms reading mesh arrays.
Holding the model resource reduced its load to 0–0.2 ms but the held
preview and tab changes still hit 107–119 ms. The equip reply arrived
by 98.4 ms. The later 141.4 ms frame included 37.3 ms building the
deck avatar and 92.5 ms drawing. Draw intervals include CPU time
and driver waits. Link counts do not establish shader compile time.

### S3 · Staged locker and reusable diver

After the server confirms the player is on deck and has met the Dive
Master, wait 12 frames and prepare the locker in steps four frames apart.
The preview draws individual warm-up frames out of sight. Opening early
shows a cancellable preparation message. Closing disables processing and
rendering. Reopening reads the server-backed outfit again. Leaving the
deck or losing the connection drops the entire locker.

Keep one preview diver and one prepared patterned mesh per locker. Change
only the relevant gear and control styles. The confirmed deck figure can
reuse the same geometry for the same character. The shop shares the
preview changes. Aquarium art loads on demand. No server rules changed.

One new Lenovo TB361FU trip on 29 December 2026, compared with the
previous instrumented run above. Same platform checkpoint, one Chrome
tab, disposable account and spaced button actions. No screenshot capture.
These are worst frame gaps in each action window, in milliseconds.

| Action | Before | After |
| --- | ---: | ---: |
| First opening | 425.3 | 79.2 |
| First Tiger reef preview | 158.5 | 36.4 |
| Repeat Tiger reef preview | 125.5 | 53.1 |
| Reopen | 137.3 | 55.5 |
| Fins tab | 111.9 | 47.4 |
| Choose fins | 98.5 | 37.5 |
| Confirm and show gear | 141.4 | 128.1 |

Across ten matched actions, frames over 100 ms fell from eight to one.
GPU buffer reads in those windows fell from 36 to zero. The mesh now
needs six reads once during preparation. Walking averaged 51.4 FPS with
a 33.9 ms p95 and 40.5 ms maximum. Renderer memory while waiting by
the locker rose from 197.9 to 201.8 MiB. Peak readings were 210.7 and
209.6 MiB respectively. These samples do not measure long-term memory.

Keep the changes. Log the 104.5 ms frame while fitting and first drawing
the gear during preparation, and the 128.1 ms frame after confirmation
including 97.0 ms between draw signals. Preparation spanned 957 ms and
finished before interaction. The 649 ms checkpoint restore preceded
locker work, similar to 651 ms before. This route excludes docking.
First Aquarium selection timing and physical controller use remain
unmeasured. Desktop checks covered all tiers, portrait sizing, reusing
the preview and restoring stock gear. The Lenovo verified cancel, save,
locked preview, reopen, unchanged dive count and disabled hidden drawing.

## S2 · Discover the Reef Platform

The Dive Master mentions the platform only in the connected travel
preview. There is no waypoint or minimap pin. Watch for the striped
shelter and dive flag from a charter. The existing Reef and Snowbell
placements stay fixed. The deck center is at (−28.896, 266.444) in Town
metres, 71 m from the nearest outbound route sample. The swimming ladder
on its south side matches the surveyed return launch. The north berth
keeps arrivals and departing boats away from the ladder.

Slow below 2 m/s at the end of the jetty and use Dock. A passenger can
choose **Stay and take helm** (Y) on approach or during docking. The
default is to go ashore together. Both clients must report a checked
landing. A remaining rider takes the real charter under the existing
launch lease. Once empty, the server frees the berth immediately. Nearby
clients show an eight-second departure that has no seats or collisions.
Call a fresh charter from the pier, tow to the last safe port or use
Rescue home. The server checkpoints the port, never the moving hull.
The shelter and ladder mark space for later work. Use the shop for actual
dives until the deck activities and water transition are ready.

From this directory run Node with `voyage_platform_checks.mjs <stage>`,
`voyage_islands_checks.mjs <stage>`, `voyage_fleet_checks.mjs <stage>`
and `connected_checks.mjs <stage>` against an updated connected preview
stage. The fixtures cover an overshoot, docking from the side, two crews,
passenger choice, captain loss, cancellation, evacuation, reconnect,
restart and a fresh charter while the empty one is still leaving.

### S2 · Dock alongside

Use the beach charter as the reference. At the Reef Platform and Lantern
Key, `dock` remains the fixed jetty origin, `berth` is the boat center
relative to it and `spawn` is the walker's position on the planks.
The server uses the same berth for assisted arrival, launch, occupied
seats and pier reservations. The Reef departure pauses in that spot
and backs clear before turning. The ladder and Reef have not moved.

Snowbell keeps the existing heading and mooring. A 10 m timber walkway
along the west side connects to the marina. Its walking floor, boundaries
and collision checks use `finger` in `voyage_basin.json`. A longer
walkway on the other side crossed the recorded marina reversal and
return route. The west landing preserves both routes.

Run `node voyage_docking_checks.mjs <stage>` in addition to the checks
above. It checks hull orientation, overlap along the jetty and clearance,
then runs 294 legal starting poses through assisted arrival and at least
18 m of reverse travel. All three changes leave roughly 0.41 m between
the surveyed hull envelope and the planks.

One solo Lenovo pass on 29 December 2026 with one Chrome tab. The
driver steered from the beach to the platform. The local fixture skipped
the next two open-water transits, placing the charter outside each pier.
Normal server docking, reboarding and reverse controls ran at each stop.

| Landing | Dock to deck | Dock FPS | p95 | Longest frame |
| --- | ---: | ---: | ---: | ---: |
| Reef Platform | 4.757 s | 49.4 | 35.5 ms | 55.6 ms |
| Lantern Key | 5.013 s | 47.3 | 36.4 ms | 41.2 ms |
| Snowbell | 4.234 s | 43.5 | 37.6 ms | 53.3 ms |

No docking or reverse exit exceeded 100 ms. The longer platform maneuver
includes pulling alongside. The previous 181 ms gap did not recur on
this pass. Keep monitoring it. The first boarding peak was 189.1 ms.
Other long frames occurred during the ferry (127.8 ms) and the test
jump to Snowbell (153.6 and 117.1 ms). Tow and rescue both passed.

### S2 Lenovo check before side docking · 29 December 2026

One solo connected run with one visible Chrome tab on a TB361FU. An
automated driver used the normal touch controls and the 1152 × 648
voyage view. The host moved the boat. The driver knew where to steer,
so human discovery and a live two-device arrival still need a playtest.
Desktop server checks used temporary profiles and simulated crews.

| Section | FPS | p95 | Worst frame |
| --- | ---: | ---: | ---: |
| Reverse and line up | 39.0 | 38.8 ms | 116.0 ms |
| Approach and brake | 46.4 | 34.3 ms | 38.9 ms |
| Dock and step ashore | 46.7 | 36.7 ms | 181.2 ms |
| Turn and walk on deck | 52.5 | 31.6 ms | 37.6 ms |
| Reverse away on a fresh charter | 45.8 | 35.5 ms | 39.6 ms |

The helm took 1.604 s with a 194.3 ms attachment frame. Assisted docking
took 3.619 s from 9.7 m out. The 181.2 ms gap coincided with the camera
turning back toward the beach and the empty charter appearing. Draw
calls rose from 142 to 283 and resources from 3423 to 3455. The landing
floor was already verified during approach. Separate these costs before
attributing the hitch. Also track the 116 ms first turn and 134.7 ms
ferry gap. None reached 200 ms. The replacement charter took 104 ms to
hand over controls. Tow returned to the deck, rescue restored the beach
walker and the server recorded the pier. No live Reef scene or script
was cached at the end of the voyage.

## S1 · Visible shallows

The opt-in voyage stage includes a single mipmapped seabed texture.
The existing opaque ocean shader samples it in Town coordinates, with
less detail at grazing angles and a slight distortion from the waves.
Only the charter world uses this material. No dive session, extra camera,
underwater physics, live fish, platform, clock or changes to saves.

The northern portion of the texture projects the shallow Reef's sand,
bay rocks, shoals and garden meshes at three pixels per metre. The
southern portion uses 0.75 pixels per metre for larger coastal shelves.
The boundary is in deep water at Town Z 368. The island aprons are
visual estimates from the coast, Key radius and Snowbell survey. They
do not affect the server's steering limits or mark safe docking spots.

To rebuild after changing the geography, use an imported voyage stage
containing the I1 survey and routes. Run Godot 4.7.2 headlessly with
`--path <stage> --script <absolute-path-to-tools/island_i1/bake_shallows.gd>`.
Copy the resulting `voyage_shallows.res` from the stage back here. Keep
the texture dimensions and transforms in sync with `model.gd`. Removing
the texture from a disposable stage before export selects the original
ocean shader. The I1 survey and I2 helm remain usable without the bake.

### S1 comparison · 29 December 2026

One Chrome tab on Lenovo TB361FU. One run per build, with caches intact
and a temporary local account. Both used the same Web template, route
probe and 1152 × 648 charter viewport. Boarding, reverse and tow used
the real controls. The five timed sailing legs replayed matched display
poses while the server held the captain offshore. Screenshot pauses are
separate. Passenger and free-steering checks remain open.

| Measurement | c5e116d | 540416d |
| --- | ---: | ---: |
| Navigation to Town admission, including sign-in | 28.83 s | 25.86 s |
| Take the helm to controls | 1.478 s | 1.674 s |
| Longest boarding frame | 143.6 ms | 186.6 ms |
| Five sailing legs | 45.46 FPS | 45.08 FPS |
| Sailing p95 | 35.1 ms | 35.2 ms |
| Reef turn peak | 38.9 ms | 37.4 ms |
| Snowbell approach peak | 148.4 ms | 151.5 ms |
| Video memory at boarding | 209.8 MiB | 217.8 MiB |
| Video memory after tow | 211.23 MiB | 211.25 MiB |

Keep the static version for review. The two sailing frames over 100 ms
in each build came on the Snowbell leg at the same point in scenery
preparation. Neither build loaded the Reef scene or script. The first
boarding peak falls in the frame that attaches the voyage and loads
the texture. Profile that work separately before adding animated fish.
Single runs cannot establish a startup improvement or isolate the
196 ms boarding difference. The test pack grew by 2,109,052 bytes.

After the comparison, feathered 96 base texels at the transition to the
southern shelf. Headless verification found zero coverage on the shared
edge and no other base texels changed. No further tablet pass.

### S1 first boarding investigation · 29 December 2026

At `8a5b662`, a disposable Web export instrumented the same charter
path with the shallow texture enabled and disabled. One first boarding
per setting on the Lenovo, starting with shallows enabled. One visible Chrome tab,
1152 × 648 charter viewport, existing device caches and disposable
server profiles. Both reversed, towed and returned to walking.

| Measurement | Off | On |
| --- | ---: | ---: |
| Helm selection to controls | 1.540 s | 1.455 s |
| Worst Godot frame | 146.0 ms | 190.7 ms |
| Worst Chrome animation frame gap | 144.5 ms | 188.9 ms |
| Voyage attachment call | 110.2 ms | 140.2 ms |
| Seabed load inside attachment | — | 24.1 ms |
| Six travel script loads | 545.8 ms | 558.9 ms |
| First water draw frame | 53.0 ms | 34.9 ms |
| First boat draw frame | 138.0 ms | 70.4 ms |

The **total** increase of 196 ms did not repeat. The attachment frame
was 44.7 ms longer with shallows, close to the earlier 43.0 ms difference.
The synchronous 1024 × 1536 texture load accounted for 24.1 ms within
that frame. A separate 512 × 512 upload after attachment took 28.4 ms
with shallows. The latter could include queued GPU work. Its cause is
unresolved. Both runs linked 14 WebGL programs, including two water
variants. The trace measures browser call durations, not GPU execution.

Keep the artwork. The next focused experiment should put the texture
load on a separate preparation frame after the player chooses a charter.
Retain it only while needed, release it on cancellation and measure both
the worst frame and the full wait. Keep fish shadows out of that check.

### S1 · Passing fish

The voyage water shader moves schools in both directions over the
visible seabed. A repeating 32 m square holds eight groups of silhouettes
in four lanes. The lanes drift at different speeds. Waves distort the
shadows and surface glints cover them. Depth and viewing angle fade them
out with the shallows. They are local scenery with no wildlife simulation,
collision, network traffic or save state.

To regenerate the 512 × 512 single-channel mask, run Godot 4.7.2 with
`--headless --path <scratch-project> --script <absolute-path-to-tools/island_i1/bake_fish.gd>`.
Copy `voyage_fish.res` back here. The seeded bake needs no game imports.
Keep the lane width, tile scale and directions in sync with `model.gd`.
For static shallows, omit only `voyage_fish.res` from the staged project
before export. The boarding investigation above remains open.

One matched Lenovo TB361FU pass per build on 29 December 2026. Static
shallows at `f97b3b1` first, then fish. Each run had one visible Chrome
tab, a temporary local account and a 1152 × 648 charter viewport. Both
boarded, reversed over 20 m, towed home and resumed walking. Between
reverse and tow the captain camera replayed five matched legs while the
server held the charter offshore. No passenger or free steering check.

| Measurement | Static | Fish |
| --- | ---: | ---: |
| Navigation to Town admission including sign-in | 27.72 s | 28.78 s |
| Helm selection to controls | 1.543 s | 1.687 s |
| Longest boarding frame | 181.5 ms | 187.9 ms |
| Sailing FPS / p95 | 45.17 / 34.9 ms | 44.03 / 36.4 ms |
| Reef crossing FPS / p95 | 48.25 / 32.7 ms | 46.94 / 33.5 ms |
| Reef median draw calls | 82 | 82 |
| Video memory at controls | 217.7 MiB | 218.1 MiB |
| Snowbell frames above 100 ms | 148.7, 114.1 | 150.9, 124.2 |

Keep the shadows for the prototype. No other sailing legs had a frame
over 100 ms. The two Snowbell gaps followed a jump to the marina in
both runs. Neither run loaded the live Reef scene or script. The pack
grew by 10,088 bytes. First boarding took 144 ms longer in this pair.
The two largest increases were at preparation steps 12 and 14, with
only 6.4 ms added at attachment. A single pair cannot establish cause.
Track this with the earlier first-use issue.

### Follow-up checks

After the platform and shared clock work, S4 should reproduce the
intermittent Reef entry stall on the original dive.
Measure the Dive Shop door, ride, scene initialization, usable controls
and first turn separately on first and repeat dives. Compare memory
after returning and verify the catch inventory, pet, other player and
return point. Then test nearby boat silhouettes and depth-faded engine
sound with the effect on and off. Hide boats in caverns and at distance.
Keep divers and boats non-colliding and test surfacing and sharing the
ladder before choosing a streaming design.

## I1 · Snowbell geography survey

Desktop only. Run the survey in an empty folder outside the checkout. It creates a standalone
Godot project without Willowbrook autoloads, networking, account data or progress writes.
The game's root project ignores this tool directory. No generated meshes or Godot imports
belong in the checkout.

## Reproduce

Use Python 3 with NumPy and the Godot 4.7.2 console executable on PATH as godot.
From the repository root, choose an empty scratch folder in place of ../i1-survey.

```sh
python tools/island_i1/stage.py ../i1-survey
cd ../i1-survey
godot --headless --import
godot --headless --script res://survey.gd
python trial.py
godot --headless -- --test
godot --audio-driver Dummy -- --profile
godot --audio-driver Dummy -- --capture
godot
```

The last command replays the charter. Left and right change traces, up and down change playback speed,
Space pauses and Escape exits. The viewer follows prescribed paths. Helm controls, docking on foot,
passengers, rescue and shared network state belong to later milestones.

## Which coordinates to use

Keep the two original scene transforms in geography.json. X is east and Z south. Convert the map angles
to negative Godot Y rotations. The runway is the Snowbell origin. The selected reef center is the
transformed point (58, −81) in local XZ. The boundary belongs to surface boats only.
Town water is at −0.16 m. Translate Snowbell by +4.34 m and the reef by −0.16 m vertically.
Only procedural survey meshes and a charter pier, ferry and two existing boat models appear.
The underlying game scenes and course are unchanged.

The two excluded backdrops are zero-based peaks 1 and 2, skipped after the original random sequence.
The candidate dock center is (−35, −136) in Snowbell XZ, outside the circuit. Its short approach deck is
a marker. The connection to the plaza still needs design. The ferry crosses without blocking traffic.
The real blocked-off flight lesson, the race and the dive scene never run in this project.

## Reading the results

* inputs.json records source hashes and checkout HEAD. survey.json holds transforms, measured hull bounds,
  the original course frame samples and the submarine track. Original scene constants in model.gd,
  survey.gd and trial.py describe main 16baa78. Review those proxies if any inputs change.
* results.json and the CSVs record conservative distances on linear segments sampled at most 0.4 m apart.
  The open-water test wraps the hull in a circle, subtracts 0.2 m for interpolation and checks the straight
  berth against a box. The first two attempted turns were discarded. Use the third, turning farther inside.
* physics.json reports Godot Jolt overlap tests with the scaled offshore hull bounding box against fixed
  geometry, plus a camera ray at every pose. No dynamic simulation of speed, buoyancy or player input.
  A clear ray does not guarantee an unobstructed field of view. Sea-level obstacles still need real art checks.
* profile.json records four accelerated legs of 90 frames, after ten warm-up frames. Frame intervals use
  frame_post_draw. The regional build counter measures synchronous construction, excluding the first draw.
  Screenshots from --capture use a separate run. Restart in an empty staging directory for cold imports.
* Boat speeds are trial assumptions. The repeated stunt time integrates the current speed law in isolation
  at 120 Hz. The peak-speed constant gives an optimistic lower bound only. Takeoff, turns and docking add time.

## I2 · Take the helm

Complete staging through trial.py above, then run from the checkout root with Node 24 on PATH.
Replace GODOT_EXE with the path to the console executable. Use a fresh scratch directory for
each revision. The original survey remains the default scene.

```sh
node tools/island_i1/test_helm.mjs ../i1-survey
python tools/island_i1/play.py ../i1-survey GODOT_EXE
python tools/island_i1/play.py ../i1-survey GODOT_EXE --pair --smoke
python tools/island_i1/play.py ../i1-survey GODOT_EXE --channel
node game/network/browser/test_fishing_progress_preview.mjs game/network/browser/standalone-runtime
```

The launcher starts a temporary loopback host and stops it on exit. It uses no accounts.
Use --pair alone to play with a second window at the pier. Each captain starts on the
charter pier. Press E to board, hold S to reverse into open water, Space to brake, A/D to
turn and W to go ahead. The small chart points north.
Return to the water 11–25 m south of the berth, within 10 m either side, slow below 2 m/s
and press E for dock assist. T calls a tow. F at the pier tests the berth cast or retrieves
the line. Esc closes the client. The screen controls also accept simultaneous touches.

Only the host advances the world. The client displays its poses, boundary response and
fishing state. The other charter streams out at 50 m and returns within 39 m. The ferry
is a visual crossing on the survey path. Boats, swimmers and the underwater launch are
outside the solid obstacle list. Test the real ladder, oxygen, divers, game ferry and
reconnect behavior again when connecting these systems. Only one crew can hold this helm.
The provisional I4 design lends one charter per crew, with an optional passenger.
Only launch and docking use a shared berth. Snowbell landing belongs to I3.

The deterministic tests drive discrete controls from local fixture positions and write
trials.json and helm.csv. The paired smoke test presses the client's touch regions and
writes captain.csv and angler.csv. The channel test starts at the pier and drives through
the ferry lane using live input messages. Its channel.csv includes ferry distance.
Use consecutive usec values for desktop frame intervals. Screenshot readbacks can stall
these traces. Add --timing to a trial for a separate CSV without screenshot readbacks.
No browser, tablet performance or live save conclusions follow from them.

## I3 · Snowbell village by sea

Use a separate empty scratch directory outside the checkout and the same Godot version.
The staged project starts at the charter pier and imports the tracked game assets without
the normal login or profile autoloads. The host creates an in-memory test family with a
fox, garage settings, badges, records and medals. Nothing survives stopping the host.
The ordinary game still starts in Town with the existing guided flight.

From the checkout root, with GODOT_EXE replaced by the absolute console executable path,
run these steps. Use the scratch directory as the working directory for trial.py.

```sh
python tools/island_i1/stage_voyage.py ../voyage
GODOT_EXE --headless --path ../voyage --import
GODOT_EXE --headless --path ../voyage --script res://survey.gd
cd ../voyage
python trial.py
cd -
node tools/island_i1/voyage_checks.mjs ../voyage
GODOT_EXE --headless --fixed-fps 60 --path ../voyage res://voyage_sweep.tscn
python tools/island_i1/play.py ../voyage GODOT_EXE --voyage
```

Look for the opening between the snowy peaks and brake before the dock.
Press E below 2 m/s when Dock appears. Walk with W/S, turn with A/D and use E at
the gate, practice school, garage, trophy hall or pier. The side streets loop back
to the main path. The new village buildings are exterior scenery. Leave an activity
to return to the plaza. Back the boat out before turning around for Willowbrook.

Add --roundtrip to drive the normal trial or --roundtrip --fault to hold the
landing until retry. Add --timing to skip native screenshots. A shortened native
test uses --voyage --roundtrip --headless --pier --quick-walk. It starts at the
Snowbell dock and ends before the return crossing. The regular trial logs the
round trip in voyage_frames.json. Column order is phase, microsecond timestamp,
frame interval in microseconds, host tick, load stage, Snowbell and home readiness,
boat X, Z, speed, node count, static and video memory in bytes, then optional
player X, Y, Z and route index. Web builds can report zero for static memory.

For the browser test, export the staged Web Preview pack as index.pck into a
scratch folder with the matching index.js, index.wasm and audio worklets.
Install Python websockets 15 in the testing environment. Use
`python tools/island_i1/voyage_web.py ../voyage WEB_FOLDER RUN.ndjson`.
The HTTP and socket listeners bind only to 127.0.0.1 on ports 18343 and 18344.
Open http://127.0.0.1:18343/ locally. On an authorized Android device reverse
those two ports for the trial. Use /?trial for timings or /?trial&fault for
recovery. Creating RUN.stop next to the log shuts the listeners down.

The handoff keeps the rally, garage and Cup controllers separate from the
village. The real account service, passenger seats, multiplayer race lobby,
reconnect and the full Town walk to the charter pier are outside this fixture.
The host checks boat position, speed and ownership. The client checks collision
and reports port readiness. Move walking and boarding proximity checks to the
shared server before using this flow with real players.

## I4 · Shared charters (optional Web prototype)

Use the I3 staging and import steps above with `--fleet` appended to
`stage_voyage.py ../voyage`. Run `node tools/island_i1/voyage_fleet_checks.mjs ../voyage`
after generating the route data. Export that staged project with Web Preview.
Launch `python tools/island_i1/voyage_web.py ../voyage WEB_FOLDER RUN.ndjson --fleet`.
Use the same loopback URL in two independent tabs or profiles. For the automated
pair open `/?mate` first and `/?lead` second. Both should log pass. Each trace
row ends with the client role. The script steers through the existing I3 route,
exercises the same touch buttons as the player, closes and reopens sockets and
deliberately withholds the passenger's landing acknowledgement for 1.2 seconds.
The checks for a simultaneous second boat, takeover, leases, cancellation and
save deduplication also run without rendering in voyage_fleet_checks.mjs.

At either pier, take a free charter and use Invite rider while stationary.
The second player can join the open seat or wait for a separate charter.
Reverse to depart. Pass helm stops the boat and exchanges control. When the
captain disappears the passenger can take the helm or tow independently to
their last safe port. Rescue home works from Snowbell even with a busy pier.
Each seat has a 15-second reconnect window. Taking over releases the former
captain to shore. The berth clears after 16 metres or a 25-second lease.
Docking waits for fresh landing reports from every rider. Cancel docking or
request a tow if a rider cannot finish loading.

Only the server holds the temporary profiles, ports, boats and seats. The tab
keeps an opaque resume key in sessionStorage if available. Restarting the local
host discards the test data. Full accounts, persistent saves across restarts,
multiplayer racing, boat-to-boat collisions and the full Town connection are
outside this fixture. The host checks embarkation distance and bounds reported
travel on foot. The local Godot client still resolves ground and walls.

### First pier frame on the Lenovo

The I4 trace at 8e6061d recorded 347.6 ms after the first home snapshot.
A short instrumented reproduction measured 308.4 ms, including 103.5 ms
setting up three players and pets, 45.8 ms drawing controls and 131.5 ms
between render callbacks. Six WebGL programs linked in that render window.

Start the camera at the pier, prepare chart and helm lettering while joining,
and spread new bystanders over frames. At initial pier entry, draw the local
rig one frame after creation. Occupied seats always take priority. Keep
checking the first two intervals together when changing this path.

With one Chrome tab on the TB361FU, one departure per variant, the worst
interval went from 308.4 to 203.8 to 132.4 ms. The following interval took
111.1 ms. Navigation to the first controls draw was 9.03 s before and 8.95 s
after. The character draw finished at 9.06 s. Some rendering moved into
engine startup. Recheck the two adjacent pauses during integrated travel.

## I5 - Bay flight (optional Web prototype)

Follow the I3 staging, import, survey and route steps above in a new folder.
Append `--bay` to both `stage_voyage.py` and `voyage_web.py` commands. Use the
same custom Web template as the charter. Run the offline checks with
`node tools/island_i1/voyage_bay_checks.mjs ../voyage`. The test covers both
circuits with each seat count, stale readiness, clearance, pilot permissions,
turnback, disconnect and recovery. Each local host has one Courier.

Open the root URL in a new profile for manual play. The first disposable
server profile has the existing three Air Mail stamps. Other profiles have
none. Choose Fly the bay, optionally invite a rider at the field, then Take
off. A guest can accept from a separate profile. A third player can watch
the plane from the field. The host checks stamps, seats, readiness and input,
then advances one pose for all viewers at 60 Hz. Only an opaque ticket lives
in the tab. Reloading recovers the profile while the local host is alive.
The trial never reads or writes real accounts.

Use the touch controls or A/D to turn, W/S to climb and descend, Space to
boost, H to look back and E for boarding, launch or landing. Flight starts
northbound. Follow the home hint to the north side of the runway, turn south
below 48 m and select Land at home. Line up within 14 m of the centerline
64 to 125 m north of the field center. Both clients must report a solid
runway. Return now recovers a rider or ends a pilot's trip. Pilot loss sends
both seats home. A new pilot request can use the aircraft again.

For Web timings, open `/?loops` first, then `/?watch` and `/?guest&mate` in
two independent browser profiles before the first landing. The trial sends
flight inputs through the normal control protocol and taps the touch targets.
The second circuit reverses direction with a guest. For the boosted Snowbell
flyover use `/?fast` on a fresh host. Count the elapsed time from snow_ready
to strip_crossing as the conservative margin to the 47.5 m radius. The
aircraft stays high. I6 will need a separate descent and exit-path check.
The trial uses the shared geography, batched aerial proxies and the Town
distance meshes. Gameplay interiors and the Reef remain unloaded.

On the TB361FU, a single Chrome tab ran the two circuits at 61.9 FPS each
from takeoff through rollout. The 95th percentiles were 27.2 and 27.1 ms.
Worst frames were 89.1 and 39.9 ms. Peak reported video memory was 39.1 MiB.
The desktop flyover gave 18.31 s of margin after the strip collision checks.
The tablet run used the refined storefronts and braking. The final export
also fixes the degree glyph. There is no matching flight route in the I4
parent. Full Town integration, production profiles and Snowbell landing
are outside this prototype.

## I6 mixed travel to Snowbell

Use the I3 disposable Web setup with `--cross` on both commands. Run the
survey, chart and import steps as for the earlier builds. Use a fresh folder.

```
python tools/island_i1/stage_voyage.py ../voyage --cross
# After the geography and Web export steps
node tools/island_i1/voyage_cross_checks.mjs ../voyage
python tools/island_i1/voyage_web.py ../voyage WEB_FOLDER RUN.ndjson --cross
```

At the field, use Ask Sky Pilot for a guided flight or Charter pier to
start by sea. The first disposable profile also has the Air Mail license.
Choose Fly the plane to pilot, invite an optional second player, then take off.
A second browser can accept at the same port without a license. Use the
touch controls or A/D, W/S and Space. Hints point at the approach. Fly
north of the mountain opening, then turn toward the twin gold lights.
Aim down the runway from 265 to 380 m out, within 46 m of center and
68 to 116 m high. Choose Land at Snowbell for assistance or keep flying
to go around. Approach home from the north as in I5. Landing requires
fresh ground checks from everyone aboard. Return now cancels to the
departure port. A passenger can reconnect during the seat grace period.
Pilot loss returns the crew to safety. The pilot and the pier in the village
let you switch transport for the way back. A shortcut connects the two
home terminals in this fixture.

Use `/?airfirst` and `/?seafirst` on separate fresh hosts for scripted
round trips. Each trial walks to the kart gate, drives an accelerated
solo race with the race simulation's own AI, changes vehicles, returns,
disconnects and confirms one improved garage record on the server. Only
the session ticket is stored in the tab. These are temporary server
profiles, lost when the loopback process stops. No production menus,
accounts, lesson routes or save formats change.

One Lenovo TB361FU pass with a single Chrome tab measured 61.1 FPS in
flight, 65.1 walking and 53.4 sailing back. No travel frame exceeded
71.8 ms. The first solo race start took a 535.4 ms frame when the script
opened the menu and immediately requested the five-kart grid. Investigate
this before I7. The earlier I3 practice test only spawned one kart.
The tablet pass predates the camera and label adjustment, offset blimp,
late chairlift go-around guard and separate grid timing markers.

## I7 / Optional dock-only islands

Use the I3 disposable Web setup, passing `--islands` to both
`stage_voyage.py` and `voyage_web.py`. Run the survey, route generation
and import steps as before. The `--cross` fixture still loads the I6
chart with no extra stops. Nothing is enabled in the live game.

```sh
node tools/island_i1/test_helm.mjs ../voyage --islands
node tools/island_i1/voyage_islands_checks.mjs ../voyage
```

Choose Charter pier, take the helm and reverse clear. Head southeast
for the striped lighthouse at (94,453). Approach its pier from the north
and brake within 19 m of (94,409). Dock when the button appears. Walk
down the jetty with your pet. Return to the end to board again or use
Rescue home. A second player can join an open seat at either end.

`voyage_ports.json` holds the extended eastern rim and small island
descriptions in Town metres. Each needs a unique ID, center, radius,
north-side dock, local arrival, distant shape, colors, boat access and
home fallback. The simple template uses a flat disc and a pier pointing
north. Only the existing major fields support landing. Check against
the ocean limits, Reef and shipping routes before adding another stop.
The host can retire a stop with `Fleet.retire(id)`. This is a server
method only. Re-export matching client and server data when editing
the registry. Removing the optional switch returns to the original chart.

For a short fresh-host trip use `/?keytrip`. The driver first approaches
Snowbell, then changes course. It checks unloading and reconnects at
home. For five trips use `/?circuit` and open `/?guest&mate` in a second
browser profile when the fifth start event appears. The two visits to
the key use different outbound routes. Two guided flights follow. The
crew then sails to Snowbell, walks to the field and flies back. These
diagnostics use the ordinary input and socket paths with temporary
server profiles. The separate Node test uses seeded server fixtures for
late readiness, route retirement and replay of an existing quest receipt.

### I7 follow-up log

The single-tab TB361FU visit averaged 49.4 FPS, p95 29.1 ms. Review the
104.4 ms frame at 6.788 s as the home pier appeared before boarding.
At 33.263 s the Snowbell approach reached 59.2 ms. At 36.604 to
36.739 s the festival setup produced 63.7, 70.9 and 63.7 ms frames
near Town coordinates (-146,449). The key dock was ready 16.42 s
before docking. Its approach, landing and walk had no 100 ms frames.
The 900.1 ms interruption at the end was a deliberate socket reconnect.
The earlier solo race startup remains a separate accepted delay.

Desktop used a 2.5x host clock for functional and memory checks. Both
key returns settled at 310 nodes and 38.42 MiB reported video memory.
Both solo flights settled at 297 nodes and 37.79 MiB. The shared flight
left one camera, both players, no boats and no island detail. Desktop
timings are not a Lenovo performance comparison. The initial desktop
lead had a pier-visibility bug that hid the boat offshore. The passenger
and Lenovo used the corrected build.

## I8 / Snowbell and Moonrise Park

Use the I7 staging and host switches with the updated scripts. The Web
preview retains the I7 window title. Choose the guided ride or land the
Courier manually. From the Sky Pilot, follow the path south around the end
of the strip. Follow the lights to the pond and the two underpasses to
the far cabins. Take the western lane north through the village for the
charter. The train is on the west side and the chairlift crosses the park.
The village and cabins are scenery pending future attractions.

The server and renderer share voyage_basin.json. The land polygon leaves
a cutout for the low marina and its ramp. Collision for the walk and the
track banks is ready before touchdown. Park details load on final or when
a walker approaches and unload beyond the park radius. A visible idle
hull represents availability at the local dock. The server creates a
crew boat only on boarding. If the pier is occupied, show the crew's
boat and offer an invitation or wait for the berth to clear.

Run voyage_checks.mjs, voyage_cross_checks.mjs, voyage_fleet_checks.mjs
and voyage_islands_checks.mjs with the staged project as the argument.
Use /?parktrip on a fresh --islands host for a solo flight, walk past the
rally gate, park circuit, charter return and reconnect. It checks the
unoccupied boat is visible in the camera before boarding and that no
garage changes were written. It uses a temporary server profile.

One TB361FU visit with Chrome at one tab covered 494 m on foot. The flight
averaged 61.0 FPS, walking 67.1 FPS and boating 46.2 FPS. Investigate the
110.7 ms first approach frame at 43.055 s. Terrain took 83.2 ms, followed
by 72.5 ms for slopes and track barriers. Split these tasks before
changing the park art. The longest walking frame was 39.8 ms.
The earlier solo race start and home pier hitches remain follow-ups.

## I9 - Connected game preview

Use a new, empty scratch directory outside the checkout. Follow the I3 steps
through trial.py with --connected passed to stage_voyage.py. This restores
the real Town start scene, Web shell and account autoloads. Run the current
`trial.py` to generate both the full `routes.json` for the host and replays
and the matching `connected_routes.json` for the client. The connected Web
preset excludes the full file. Build from the
scratch project's browser-preview/build.ps1 with matching Godot templates
and a separate empty Web output directory. From the checkout root run

```sh
node tools/island_i1/connected_checks.mjs ../voyage
node tools/island_i1/connected_preview.mjs ../voyage ../voyage-web
```

Open the printed loopback URL with the temporary accounts shown in the
console. Each launch uses a fresh local server store. The Sky Pilot stands
by the Airfield runway. Ask for a guided ride or complete the three Air Mail
courses for manual flight. Take the ferry and walk to the offshore end of
the charter pier for the boat. Walk away to use normal fishing. The W9 connected preview opens the shared world at the plain URL.
It enables the shared Reef, transparent water, residential streets and
interiors. The host enables open ocean, surveyed jumps and home visits.
The original Dive Shop option remains available.

For rollback, finish any dive, settle rewards, leave the crew and return to
Town. Reload the same origin with `?shared-world=0` alone to restore the
earlier streamed Town defaults. Remove the query to switch back. Keep the
same host running to retain disposable progress. The switch changes the
client route and leaves server capabilities available for other players.
The separate `?classic=1` option bypasses streaming entirely. This is a
local preview procedure. The stock package does not stage the island files.

The preview uses one authenticated /play connection. The normal account
store owns the last safe port, license, pet, quests and garage. A short
disconnect may restore a charter seat. Restarting the host with the same
test store restores a safe dock abroad instead of a moving vehicle.
The map stays resident and paused during the trip, with a separate 3D
viewport for the crossing. There is no home terminal transfer button.
See [I10 status and remaining work](#i10-status-and-remaining-work)
for the later measurements and remaining checks.

The polish pass replaced the separate wake marks with a continuous trail.
Check that benches and trees stay clear of corners and the space beside
the player for a companion. Preserve park landmarks.
Drive the full Snowbell circuit, including shortcuts, with the race camera.
Move trees and other scenery out of the driving line and keep sightlines
clear on bends and landings. Check both the visible mesh and collision.
Keep intentional race obstacles, rails, pickups and timing gates intact.


### I9 Sky Pilot follow-up

The home Airfield now displays a small departure panel as soon as the
signed-in server confirms access. Choosing a ride starts preparation.
Walk away cancels before the seat request. The hidden viewport draws
sky, distant terrain and the runway on separate frames. Only request a
seat after the home strip has passed its existing floor checks. Server
license, invitation, passenger, takeoff and rescue rules stay in effect.
Reconnecting aboard or recovering at an away port still opens travel directly.

One TB361FU Chrome tab measured 112 ms to first choices and 68 ms on
reopening, previously 1,415 and 312 ms on f13dc73. The first flight took
1,219 ms from observed selection to Take off. The progress bar measures
completed preparation steps, not elapsed time. Five preparation frames
exceeded 100 ms, up to 131.7 ms, while loading scripts and attaching the
scene. Takeoff through initial steering averaged 58.5 FPS with 27.3 ms
p95 and 34.6 ms worst. A canceled second preparation returned to the
Airfield. No frame over 200 ms in this short Lenovo check.

The first guided arrival on 1d245c5 showed a 161.9 ms desktop hitch.
On the TB361FU the festival script took 516.3 ms in a 587.6 ms frame.

### I9 Snowbell race split

The walkable festival now builds its own player, pet, camera and course.
At the first kart, workshop, practice or trophy interaction, show a
preparation panel and load the HUD, effects, music and race controller
on separate frames. The controller borrows the island art, driver and
session. It stays available for the rest of that island visit. The
standalone race still creates its own course by default.

One guided flight per build on the same Lenovo with one Chrome tab
reduced the peak from 587.6 to 129.7 ms. The remaining peak included
102.7 ms building the island art. The final walk peaked at 39.0 ms.
The first gate interaction took 815 ms to reach a drawn Solo button.
The controller load used 332.9 ms of a 378.5 ms frame. A separate
685.2 ms frame included 608 ms setting up the five-kart solo grid.
The previous guided baseline stopped at landing, so only the flight
has a direct comparison.

The test used normal simulation through the countdown and initial drive,
then accelerated the remaining laps. The disposable server stored the
lap record and the player returned to the plaza with the pet. The
standalone Snowbell regression suite passed. Keep race entry, charter
departure, multiplayer and repeated-trip memory on the I10 checklist.

### I10 charter pier follow-up

Show the charter panel on the walking beach. Take the helm or accept a
current invitation to start staged preparation. Keep Walk away available
until requesting the seat. Recheck the invitation or berth during loading
and require a safe pier before sending the request.

One TB361FU tab took 47-76 ms to show the choices. The earlier full
opening took 318-320 ms after other trips. The endpoints differ. The new
wait from selection to usable controls was 1,424 ms first and 530-563 ms
on repeats. Preparation peaked at 192.7 ms first and 133.4 ms on repeats.
Desktop first preparation still exceeded 200 ms for captain and guest.

Three short departures with tow home and one mid-load cancellation left
no tracked travel instances or orphan nodes. Idle resources rose by ten
on first use. Reported idle video memory went from 191.14 to 206.81 MiB,
level over the last return and cancel. Recheck on longer mixed routes.

### Island polish

The connected preview draws the charted Snowbell peaks from the walking
beach. Keep Strand, Pennants and Shade. The four offshore cove sectors
and old Gannet Point model conflict with navigable water. The chart stays
available, but the route buoys, toggle and H shortcut are gone. The
two tapered foam ribbons use one mesh and at most 22 stern samples.

Begin borrowing static beach meshes and materials within 175 m of the
island center. Keep the proxy until the last slice and drop the detailed
view beyond 225 m. Neither fishing logic nor collisions move to the boat.
The charter pier keeps its own shell, hull and floor checks. For a visual
check, look southwest from the pier, reverse out, turn, sail to Snowbell
and come home. Circle the shore or reverse the approach to check the swap.

Walk the marina path and park loop both ways with a pet. Check the pond
benches, lamps, signs and spruce clearance. The two northeast peaks keep
their tidal shelves while their upper slopes clear the track. The race
moves to world zero, so hide Town, the airfield, ferry and beach for the
same interval. Check the shortcut, return to the plaza and board again.

One TB361FU Chrome tab completed the sailing loop. The menu appeared in
67 ms, then selection to controls took 1,724 ms. The 259.4 ms peak at
preparation step 11 needs review against the previous 192.7 ms peak.
The second large frame was 194.7 ms when the detailed shore was ready.
Outbound averaged 44.3 FPS with 35.3 ms p95. Festival setup coincided
with 118.9 and 148.2 ms frames. Return averaged 44.9 FPS with 34.4 ms
p95 and 82.7 ms worst. The shore was detailed 128 m from the pier.
No tracked travel nodes survived. Check the roughly 20 MiB retained
video memory on a longer run. Desktop exercised the race with accelerated
simulation, the park and both directions around the island. Check the
tight-turn wake and a manual lap with the shortcut on the next playtest.

### Connected gamepad controls

Use X at the charter pier or Sky Pilot. Move focus with the D-pad or
left stick. A or X accepts the focused choice. B walks away before a seat
request. Release the stick and triggers after changing control contexts.

* Steer with the left stick or D-pad. RT goes ahead, LT reverses, and A
  brakes. Reverse clear of the dock before turning. X docks when offered.
* Y opens or closes an invitation or passes the helm. X joins an offered
  ride or takes control if the captain leaves. B cancels pending docking.
  Hold B for a second for the displayed tow or rescue.
* Walk Snowbell with the left stick and look with the right. X interacts.
  At the snowy runway, X selects manual flight when licensed and A asks
  for a guided ride. At Lantern Key, steer and walk as on the touch pad.
* X launches or accepts assisted touchdown when available. RT climbs,
  LT descends, A boosts and RB toggles flight hints.
* The rally owns controller input from its menu until return to the plaza.
  Use A to confirm and RT for gas. Touch and keyboard remain available.

Isolated desktop Chrome checks simulated a standard browser controller.
They covered the departure menu, cancellation, invitation, docking,
steering, reverse, throttle, brake, short B, held B, Snowbell walking,
camera, kart menu and gas, and the licensed takeoff roll.

### I10 charter follow-up at 44dbf74

The Lenovo playtester reported improved steering with the Xbox controller.
The stick now gives proportional steering. Hull, seats and wake share the
same interpolated pose. The server still controls navigation and docking.
The runway approach no longer collides with two removed mountains. Aim for
the marina between the visible rocks, brake with A and press X to dock.

Desktop Chrome sailed from Lantern Key to Snowbell with a simulated pad.
The avatar walked before boarding and stayed idle in all 8,559 onboard
samples across the crossing and pier checks. The host checks cover four
approaches that continue right up to the solid edge before requesting
docking. The earlier five Lenovo round trips were on 257325f.

At 4264018 the Lenovo passed the helm exchange and physical Xbox reconnect
at rest. Two sailing loops settled at 211.25 and 211.19 MiB of reported
video memory. The first boarding frame peaked at 250.7 ms in Godot.

### I10 first boarding

Keep the desk visible while drawing sky, water, boats and then the pier
with its visitors. Skip the distant beach until needed offshore. Check
that the camera mask is restored and the detailed beach and rider are
visible at handoff. The pilot desk keeps its previous sequence.

A short one-tab Lenovo check with water separated peaked at 193.8 ms
in Godot and 200.0 ms in Chrome. With the pier visitors staged too, a
fresh session peaked at 157.1 ms and 155.6 ms respectively. Selection to
controls took 1.569 s against 1.664 s previously. Reverse and tow passed.
These were first launches in separate sessions with device caches intact.
Only desktop repeated the final version and cancelled during preparation.
Retain first boarding on the regression list. Keep the prototype opt-in.
S1 tests visible shallows from ordinary charters. First and repeat Reef
entry timings move to S4 and underwater boat silhouettes to S6.
