# Editing the Reef

Open `game/scuba/reef_layout.tscn`. The group folders organize coral, the arch, reef walls, the wreck, and rocks. Move named fixture roots, not just their imported Model children. Collision on the arch, solid reef walls and cockpit moves with its fixture. The arch must have two supports and an open gap under its lintel.

Expand **Activities** to move the placement markers in the 3D viewport. Their marker gizmos are editor-only; the actual rings, bubbles, pickups and swimming fish appear when you run the reef.

- **DiverSpawn** sets the entry point.
- **MusicalRings** sets each ring's position and facing. Translate or rotate the whole marker and the hoop and its swim-through trigger follow it. Scene order defines the gold guide. Players can still pass rings in any order. Keep the opening hoop reachable by swimming straight ahead. Aim for less than 3 m of depth change between hoops so the gentle depth assist can follow the course.
- **BubbleGeysers** uses a base marker plus a `Top` child. Keep the base on the seabed and move `Top` vertically to set the end of the lift column. Keep the 2.15 m lift radius clear of the melody route.
- **TreasurePools** groups the candidate pickups by reef zone. Move a named candidate marker; the number chosen per zone and random selection still apply. Keep each candidate within its named zone and reachable.
- **WildlifeLanes** sets each species' swim-lane center. Leave room around that center for the fish to circle; the name identifies the species and its Photo Book entry. Repeat schools set the original name in `metadata/species`.

Fish movement, swim controls, depth-based lighting, effects and the return trip remain runtime behavior. Before moving major landmarks, check that they do not block the swimming route or overlap a fish lane. Keep the sand surfaces aligned with the depth calculation in `reef_art.gd` unless you update and test both together.

After importing the project:

```sh
godot --headless --path . --script res://game/scuba/test_scuba_route.gd
godot --headless --path . --script res://game/scuba/test_scuba_editor_layout.gd
godot --headless --path . --script res://game/scuba/test_scuba_guidance.gd
godot --headless --path . --script res://game/scuba/test_scuba_departure.gd
godot --headless --path . --script res://game/scuba/test_scuba_mouse_look.gd
godot --headless --path . --script res://game/scuba/test_scuba_controller.gd
```

## Streaming the reef

[reef_stream.gd](reef_stream.gd) looks up the 64 m grid cell around the local diver, then measures horizontal distance to each nearby footprint. Every client has its own set of loaded sectors. A player across the map can keep working on a rescue without forcing their friends to load that scenery.

| Group | Prefetch within | Build within | Release beyond |
| --- | ---: | ---: | ---: |
| Landmarks and solid rocks | 102 m | 84 m | 116 m |
| Gardens, crystals and the bubble lift | 78 m | 62 m | 92 m |
| Fish lanes and puzzle rooms | 56 m | 44 m | 68 m |

The wider release radius keeps a U-turn from repeatedly rebuilding the same scene. At spawn the nearest 40 m load immediately. A jump loads anything within 18 m before movement. Normal travel schedules one nonurgent job per rendered frame. Native builds can have two background reads outstanding. The single-threaded web build loads individual resources from the downloaded game package. This reduces the live scene size but the browser still downloads the package at startup.

To add scenery, use a [reef_sector.gd](reef_sector.gd) group in the editable layout. Its pieces map unique kit filenames to local X/Z rectangles. The editor shows every model. Runtime creates the model and optional triangle collision together. Include the full extent of each object, especially overhangs. The Sunken City registers its skyline in the outer band, the beacon in the garden band and the three moving carvings in the nearest band.

Keep persistent state on the reef controller. Register interactive scenery using `stream.add` with a constructor and an optional cleanup callback. Release every reference from the HUD before a room disappears. On return, build the room from the current account state. Fish resume at their place on the dive clock. The boat, continuous seabed, cargo, races and encounter controllers stay present.

Rebuild the Blender tiles after editing the bay, shoals or outer gardens. The generator preserves connected pieces. Rebuild the Godot meshes after editing canyon cliffs, large crystal gardens or the mirror kits. Include the generated scenes, models and import settings when committing. Run from the project root.

```sh
blender -b -P game/scuba/reef_kit/build_reef.py -- --stream-only
godot --headless --path . --import
godot --headless --path . --script res://game/scuba/reef_kit/bake_sectors.gd
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_stream.gd
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_prisms.gd
```

Check `reef.art.stream.stats()` for active, prefetched and released sectors. On a physical tablet, compare a first visit and a return trip, including the slowest frames. Turn a mirror, cross to Shark Canyon and come back before ending the dive.

## Current Valley and underwater scooters

Current Valley spans X +58 to +116 and Z −52 to +24. Shark Canyon extends the same strip north to Z −108. The swim boundary follows the eastern extension in [reef_bounds.gd](reef_bounds.gd). Keep the browser ping check in [reef_cargo.mjs](../network/browser/reef_cargo.mjs) in step with that outline.

- **Activities/ScooterDocks** places three loaners. The launch position is 22 cm above each cradle. A straight run from the Shallows should clear Pebble's coral post. Sonar shows the closest dock.
- **Activities/CurrentValley** sets the gates in scene order. The two end hoops face the approaches. The course uses neighboring markers to orient each gate and drive the current. Keep a clear lane under both bridges and a calm path through the inner garden.
- **Controls** — E or controller X borrows and dismounts. W/S drives forward and reverses. A/D turns. Use Space/Shift for depth and hold Q while driving to boost. On controller use the left stick, A/RT and B. Touch uses the same sticks and depth buttons as swimming, plus Ride scooter, Boost and Dismount.
- **Practice** — Cross from the outside at either end and follow the gold hoop. The best time lasts until the dive ends. Peers share the rider and boost appearance. Each diver has independent gates, charge and timing.

Regenerate the eastern cliffs, plants and sand with the first command. Reimport the models in Godot before running the second. The drive test uses the reef's real colliders and both directions.

```sh
blender -b -P game/scuba/reef_kit/build_reef.py -- --valley-only
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_scooter.gd
```

### Official scooter races

Mount near the checkered buoy at the shallow entrance, then press T, controller Y or **Scooter race**. Solo trials can run alongside one group of up to six riders. Once two riders join, the first rider can start the three-second countdown. Use Esc or controller B to leave before the start. Dismounting mid-race cancels that entry and keeps the diver in the reef.

The round trip counts gates 1–10 outbound, then 9–1 inbound. The far hoop counts once. It starts the powered pivot and records the split. The three-minute limit applies only to racers. Keep the positions in [reef_race.json](../network/browser/reef_race.json) aligned with **Activities/CurrentValley**. The drive test compares every gate transform. Keep rocks out of the launch grid, buoy approach and bay turnaround.

- [scooter_heat.gd](scooter_heat.gd) runs standalone and LAN timing. [reef_race.mjs](../network/browser/reef_race.mjs) handles browser clients. Each host measures times and checks ordered crossings against position samples. The next guide can light locally before the next host update.
- The first finish pays 5 Stars and later finishes pay 1. Improving an existing best adds 2. Winning against another rider who crossed the starting gate adds 3. Finishing, breaking 35 seconds, setting a faster time and winning unlock four models in [race_art.gd](race_art.gd).
- Browser accounts store both best laps, the best complete run, wins, finishes, trophy flags and Stars together on the server. Native games use the active Willowbrook profile. The shop roster shares trophy flags without sharing saved times or Stars.
- The first command tests the buoy, controls, countdown, both laps, cancellation, rewards and case. For LAN use the two-process host and guest arguments described below with the same script at normal speed. The second command checks two WebSocket clients, finish order after an early departure, failed saves and account recovery after a restart.

```sh
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_race.gd
node game/network/browser/test_reef_race.mjs
```

### Shark Canyon and Echo

The northeastern extension adds 3,248 m². The original seabed ends at Z −84. [canyon_art.gd](canyon_art.gd) continues it at the same depth and builds the collidable towers, kelp beds, net and rescue arches. Leave both entrances clear at 7 m. The protected route follows X 70. Patrols only engage below 11.75 m, east of X 76 and north of Z −60.

[reef_canyon.json](../network/browser/reef_canyon.json) is shared by Godot and the account server. Keep the sites in order when editing. The first seven are the net, two anchors, release and three arches. The last three are independent relics. Each player has a personal rescue. Others can see the mount in the water and inspect earned prizes in the shop. The server checks proximity and order, requires a visit before the timed cuts and saves each award with its unlock. Timing and pursuit run on the client.

Run both checks from the project root.

```sh
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_canyon.gd
node game/network/browser/test_reef_canyon.mjs
```

## Lantern Sound and Kestrel

The eastern passage at X 116, Z −34 connects Current Valley to 9,280 m² of new water. Stay near 5 m depth through the opening. Swim to the side of the submarine facing positive Z at the berth. The vessel uses local +X for the bow and local +Z for the hatch. The bridge is a first-person space inside that same moving vessel. Its console faces the survey arch at X 183. The two moorings and the gate share positions between the artwork and the collision shapes in [Lantern Sound](lantern_sound.gd).

[Kestrel's timetable](../network/browser/reef_events.json) uses seconds since the current encounter started. [Godot](reef_events.gd) and the [account server](../network/browser/reef_events.mjs) wrap the 142-second course once to finish the approach back to the berth. The hatch stays closed to new passengers during the return. The course rows give time, X, Z and horizontal velocity in X and Z. Check both position and velocity at the loop boundary when moving the arch or the berth. Keep the docking segment stationary during repairs.

The crew mask lasts for one visit. Returning contributors bring saved repairs into range at the berth. The server checks station proximity, timing, crew coverage, boarding and the scan window. The four low bits of `subLog` represent the drive, battery, sonar and survey. Stars and the corresponding models are awarded once per account. The crew can enter together while each diver still has a personal shelf. Individual pings at the bridge are optional and cosmetic. The [golden shoal](golden_shoal.gd) streams separately from Kestrel. Its members drift around reef coordinates. Pings raise the three nearest jellies at the berth, and the scan lights the passing groups in a wave.

Two browser peers split the repairs and both boarded. A separate exported-game run across three Chrome profiles and two account server restarts restored the survey pack and all 40 Stars. At the berth, Chrome on the TB361FU tablet displayed 1,509 frames in 30.6 seconds, averaging 49.2 fps. The median interval was 22.22 ms, the 95th percentile was 33.29 ms and the slowest was 100 ms. This sample covers the berth only.

The [visit controller](sub_visit.gd) stays alive when the ship leaves streaming range. Static terrain, coral, the moving hull and the bridge use separate meshes. After editing [the ship](kestrel_art.gd) or [the basin](lantern_sound.gd), run the bake script and keep the six resulting resources in `reef_kit`. Run the clearance test after baking or changing the course. It samples the moving legs at 60 Hz with padded hull sections against the baked scenery and the full horizontal drift of each jelly. Check the passage, arch clearance, hatch reach, joystick and camera inside the cabin, a return trip, and a late join during a shared repair.

```sh
godot --headless --path . --script res://game/scuba/bake_sound.gd
godot --headless --path . --script res://game/scuba/test_kestrel_clearance.gd
godot --headless --path . --script res://game/scuba/test_scuba_sub.gd --fixed-fps 60
node game/network/browser/test_reef_events.mjs
```

## Falling cargo and event rotation

[The host](reef_rotation.gd) or [account server](../network/browser/reef_events.mjs) chooses one encounter on first entry. `rotation.duration` gives the active time for each encounter. The next start is sampled between `min` and `max` in seconds from the previous start, excluding the last encounter from the draw. The snapshot carries the start and next start, cycle, lane, load states and crew mask. Joining late, opening the book or leaving the bay keeps the clock running. An empty reef clears it.

The `storm.lanes` rows in [reef_events.json](../network/browser/reef_events.json) hold Z, first X and final X. The middle load lands halfway between. Check every drop from surface to bed for clearance and keep the freighter on the negative Z side. The three loads hit the water at 14, 21 and 28 seconds. Adjust `sink` and `capacity` per load. [The scene](storm_scene.gd) releases the ship and cargo when the diver leaves the area. [The controller](falling_cargo.gd) reconstructs their poses on return.

Each load tracks left and right pressure, launch time in milliseconds, the intercept bonus and a revision. The first stroke on each side attaches the bag. Further strokes fill it. Pumping two levels ahead vents one level from the previous fill. Both bags at capacity launch the load once. The server checks the dive, pose, cooldown, side and revision. It saves the contributors’ awards together. The four low bits of `stormLog` unlock the four [models](storm_art.gd) in the case and aquarium. Each entry in `loot` is equally likely, giving the bell one chance in ten.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_storm.gd --fixed-fps 60
node game/network/browser/test_reef_storm.mjs
```

Run `test_scuba_storm_lan.gd` in two native processes with `-- host <invite-file> <port>` and `-- guest <invite-file> <port>`. Use the same new file path and port for both.

## Stolen equipment

[The otter game](otter_game.gd) and [account server](../network/browser/reef_events.mjs) use the same `gear` settings in [reef_events.json](../network/browser/reef_events.json). Each 210-second visit has a seed for swimming direction, depth and paw patterns. The host draws three different items without replacement from `gear.weights` and broadcasts the ordered `items` array. Regular items have weight 3, rare items have weight 1, and the trophy has weight 0. All participants see the same items, including late arrivals. Missing a bubble does not reroll the item. Keep the circuit clear around X −16, Z +5. [Pockets](pockets.gd) and the [gear models](otter_art.gd) unload away from the shallows. The [event controller](stolen_equipment.gd) reconstructs them on return.

A call begins every nine seconds. While Pockets demonstrates it, the left and right shells correspond to 0 and 1. Swimmers repeat the sequence in range. A wrong answer locks that diver out until the next call. Teammates can finish the sequence. Once the last paw is matched, the bubble follows the same curve with a temporary lead. It rejoins the otter after 12 seconds. Input carries the visit, item count, turn, step and action. The host checks these against the clock and swimmer position before advancing. The contributors to the successful call and the catcher each receive the same recovery. Spectators receive no reward.

The 16 bits of `gearLog` match the four rows of the case in [otter_game.gd](otter_game.gd). Keep the compass, dive light, camera and Pockets at bits 0–3 for compatibility. Bit 3 unlocks at three distinct gear finds and does not count toward the 15. Bits 13–15 are the gold helm, pearl lamp and sun sextant. Repeat recoveries still pay Stars. Visitors see only the public `gearPrizes` mask. The Dive Shop opens on Gear after a recovery or when the diver has gear and an empty Coral shelf.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_gear.gd --fixed-fps 60
node game/network/browser/test_reef_gear.mjs
```

For a handoff, run `test_scuba_gear_lan.gd` twice with the same host and guest arguments as the storm test. The host answers and the guest catches. The solo test includes a simulated portrait touch check. Repeat on a physical tablet when available.

## Phase 6 tablet playtest

The Lenovo TB361FU ran Android 16 and Chrome 159.0.8154.112 in landscape over wireless debugging. The game canvas measured 2560 × 1210 at device pixel ratio 2. A disposable account server on the PC also hosted a second Chrome client. A temporary test driver used the web export with the regular game scenes, mobile textures and no app installation. Both divers were scripted.

Two five-trip runs covered an older account with six photo assignments, a storm find, recovered gear and no dive log. Each run alternated day and night, used both return options and ended with exactly five recorded dives. On the optimized build all 44 checks passed. The second client saw the equipped looks. The shop returned to 211 scene nodes after every trip. Signing out cleared the active account and signing back in restored its progress. A new tab also restored the outfit.

The first night boat trip home averaged 20.2 fps. The crossing now draws its own viewport and skips the hidden shop or reef. The retest averaged 34.3 fps on the night return. The retest also used the mobile texture export settings. The table uses elapsed time between Godot process frames on the tablet, including stalls within each segment. Scene changes, scripted placement at the docks and jumps between regions are outside those samples.

| Retest segment | Seconds | Average fps | Median ms | 95th percentile ms | Slowest ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| First departure | 5.86 | 54.6 | 14.0 | 26.1 | 1067.8 |
| First swim | 15.25 | 30.8 | 29.0 | 40.7 | 987.4 |
| Two later swims | 31.08 | 32.3 | 29.8 | 40.9 | 296.9 |
| Two night scooter runs | 27.76 | 36.7 | 26.1 | 39.5 | 101.1 |
| Two night departures | 9.99 | 34.4 | 28.3 | 45.5 | 63.4 |
| Two later day departures | 9.99 | 56.3 | 17.0 | 27.1 | 43.4 |
| Night boat home | 3.99 | 34.3 | 28.2 | 40.1 | 50.5 |
| Day boat home | 3.96 | 55.6 | 16.4 | 32.0 | 54.4 |

Swimming and riding produced 2,492 frame intervals in 74.09 seconds. Five exceeded 100 ms. The average was 33.6 fps and the 95th percentile was 40.3 ms. The first pause and shorter repeat pauses around the Shallows still need profiling. These samples do not establish a continuous 30 fps minimum or cover slower tablet models.

To repeat the checks, start a second diver in the Shallows. Alternate three day swims with two night runs through Current Valley. Travel at least 60 m per dive and equip the latest reward before going out again. Use the ladder after trips two and five, and the Dive Shop button after the others. On trip three, turn a mirror, visit Shark Canyon and return to check the angle. Sign out after trip five and reconnect. Separately, background Chrome while diving, reopen it and try touch movement, Sonar and the Photo Book. Controller disconnect was simulated on PC. The native two-client tests covered depth, pings, shared salvage and the Pockets handoff. The browser account tests covered visiting permissions, tank packing and restoring the saved display after a restart.

```sh
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_departure.gd
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_return_boat.gd
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_looks.gd
node game/network/browser/test_dive_styles.mjs
node game/network/browser/test_home_visits_preview.mjs game/network/browser/standalone-runtime
```

## Pre-merge playtest

The final pass used disposable profiles, Godot 4.7.2 and Node 24. Keep the client and account server together when releasing this branch.

- **Crossings and first swim.** On the single-threaded web export, `departure.gd` reads the largest reef dependencies over successive frames of the crossing. Keep `REEF_PARTS` in sync with expensive new dependencies. Only show **Dive now** after the complete scene is available. The opening offscreen draw now includes the wreck kelp material so its close-up fade is ready before the first swim.
- **Tablet.** Three more scripted trips on the same Lenovo passed all 32 checks with a second Chrome diver. The trips covered two day swims, a night scooter run, steering a previously unlocked manta in The Deep, returning by ladder and shortcut, reloading the mirror room, equipping rewards and signing back in. Each trip counted once. The two swims averaged 30.7 and 33.0 fps. The scooter run averaged 35.7 fps.
- **Pauses.** The longest sampled first crossing frame fell from 1,068 to 305 ms and the longest first swim frame from 987 to 137 ms. These samples exclude scene changes. On a cold start, drawing the reef for the first time took about 15 seconds on the tablet. Another frame during arrival took about one second. The initial load and sustained performance on slower devices remain open.
- **Controls and sound.** Portrait touch testing exposed a sonar label behind the look stick. After adjusting the label bounds, the Godot HUD test checked six viewport sizes, including both tablet orientations. A player confirmed the Xbox pad worked. The automated controller test uses synthetic input, including disconnect. Chrome suspended Web Audio on automatic launch. Tapping the game resumed it and the test detected audio on the boat and underwater.
- **Shared play.** The browser protocol test runs four clients during a Pockets visit. Two race while the others photograph the reef and help Pebble. After a server restart each account retains its own progress. Paired native clients also passed presence, cargo handoff, storm salvage and gear recovery.
- **Regression checks.** All 40 standalone Scuba test scripts passed, as did 60 Node test scripts and the private HTTPS test. One headless streaming run reported a dummy renderer material error. Repeated runs and a Windows graphics run passed without that error. Some headless tests still warn about objects at shutdown. The standard Web Preview export loaded in Chrome and a fresh player signed into Town on a local Family Desk server.

For the next family session, observe first-time divers finding their way home, timing the first mail delivery and Pebble rescue, framing a photo and reading Inky's clues without coaching.

```sh
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_departure.gd
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_presence.gd
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_controller.gd
node game/network/browser/test_reef_race.mjs
```

## Night diving

Choose **Night dive** at the Dive Master. The departure passes a one-trip flag to the reef. Lighting, plankton and jelly schools belong to that trip. Day and night divers share the same reef room, collision, wildlife clock and return boat. Use the gold ladder lights and cyan exit markers to check visibility from below.

Edit the four centers and circle rules in [reef_night.json](../network/browser/reef_night.json). Preserve the order of Moonbell, Rose Veil, Sunburst and Starfall. Each position in the list corresponds to a saved bit in `nightLog`. Leave a clear 4.4 m radius around each center at the jelly's depth. Test a full circle on the swim stick in both directions. The white dot on the small compass shows the diver and the gold arc shows progress. Check that turning back unwinds progress and leaving the ring resets it.

[Night lights](night_lights.gd) batches glows and registers garden patches with the reef streamer. [Night Dive](night_dive.gd) rebuilds each school from progress when it streams back in. [The browser server](../network/browser/reef_night.mjs) checks the diver's path and awards Stars once per jelly. A fresh Chrome profile restored four prizes, 30 Stars and the companion after two server restarts.

On the TB361FU tablet, a 31.9 second Chrome display sample at the starting reef recorded 1,070 intervals, averaging 33.5 fps. The median was 33.32 ms, the 95th percentile was 33.38 ms and the slowest frame took 55.56 ms. Repeat while crossing regions, riding and returning to the shop before assessing sustained performance.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_night.gd --fixed-fps 60
node game/network/browser/test_reef_night.mjs
```

## The Deep

The trench connects the east side of the ruins to the far side of Shark Canyon. It adds 12,528 m² at X 0 to +116 and Z −216 to −108. Follow Sonar past the canyon above the sharks or cross the shelf near (0, −10, −164). The west air bell is at (22, −21, −161). Rise into its underside, rest for half a second and dive to the first amber ring. Release Down to catch the current. Steer toward the arrows and stay between them through the mint rim. The second current bends sharply at 38 m. The east air bell is at (92, −23, −149).

Swim the whole route or mount an unlocked guardian with E, controller X or **Ride manta**. Dismount at the den around (95, −53, −173). **Meet Inky**, **Show again** and **Check fan** use the same action. Spot the luminous dots before the ink spreads. Each correct match saves a checkpoint. A decoy repeats the clue without spending Stars. The last fan brings back the jellyfish and unlocks the animated Inky model.

[Route data](../network/browser/reef_deep.json) is shared by [the controller](the_deep.gd) and [the account server](../network/browser/reef_deep.mjs). Checkpoints 1 and 4 mark air bells, 2 and 3 mark complete currents, 5 starts the encounter and 6–8 record fan choices. Browser rewards come from the server, which checks the diver's pose and tracks the base, middle and crest of each ride. A reconnect preserves completed stages. The visitor sees only four prize flags. Retain the same slope in [deep_log.gd](deep_log.gd) and the server so deeper poses and pings are valid only inside the basin.

The seabed, flowers, two shelters and active animals stream separately. Regenerate the baked meshes after changing geometry or current coordinates. The route test covers both crossings, current loss, decoys, touch controls, reloading and the shop shelf.

```sh
godot --headless --path . --script res://game/scuba/reef_kit/bake_deep.gd
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_deep.gd
node game/network/browser/test_reef_deep.mjs
```

## Manta Nursery

This optional chapter connects behind the temple. It adds 6,032 m² at X −116 to 0, Z −234 to −182 for a total of 43,152 m². Light the Heart Beacon, swim through the gap between columns near X −86.4 at a depth of 22 m and meet Ripple beneath the first arch. E, controller X and the large action button work throughout the rescue. Swim to the next shelter before calling. The chart shows departure times that let Ripple pass each vent safely. At the third crossing, compare what the two sluices change. A miss returns Ripple to the last safe arch.

[Manta Nursery](manta_nursery.gd) owns progress and drives the mounted diver. [Nursery water](nursery_water.gd) owns the streamed actors, gate and currents. Five scenery resources and a kit load independently. The restored garden opens after the reunion. Mount in the city, steer with W/S and A/D or the left stick, dive to gain speed and bank through four gates. Use the action button to dismount anywhere. Each gate gives a brief boost. The four first-time awards total 35 Stars and four models for the shop case.

The shared [tide data](../network/browser/reef_nursery.json) gives coordinates and timing in milliseconds. The first arch is step 1, reunion is step 4 and the Sky Crown is step 8. Bits 4–7 hold two quarter-turn settings only at step 3. [Server validation](../network/browser/reef_nursery.mjs) requires an active reef pose, a lit beacon, the correct checkpoint, proximity and the right mount state. The server evaluates each crossing on its own six-second clock with 120 ms of network tolerance. Only the prize flags are visible to others. Keep existing checkpoint numbers stable across releases.

```sh
godot --headless --path . --script res://game/scuba/reef_kit/bake_nursery.gd
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_nursery.gd
node game/network/browser/test_reef_nursery.mjs
```

## Sunken City

The northwest wing spans X −116 to 0 and Z −182 to −78. [sunken_city.gd](sunken_city.gd) supplies sonar bearings, streaming footprints and controls. Keep the approach above the western ridge clear to (−51, −7, −87) and allow a swimmer to pass through both the gold arch at (−84, −17, −96) and the turquoise arch at (−48, −21, −166).

Change the six scenery groups in [city_art.gd](city_art.gd) and the shrine and guardian models in [city_relics.gd](city_relics.gd). Rebuild the ten city resources below. Keep the printed bounds within their stream rectangles. The four small kits supply the models in the Dive Shop case too.

[reef_city.json](../network/browser/reef_city.json) gives both the client and server the shrine locations, reach, initial angles, turn increments and Stars. Keep the order and starting angles stable for existing saves. Each carving stores two three-bit offsets. A lit beacon uses bit 18 alone. The server checks the diver's position and previous record before saving. Other players see the four earned flags in the shop.

```sh
godot --headless --path . --script res://game/scuba/reef_kit/bake_city.gd
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_city.gd
node game/network/browser/test_reef_city.mjs
```

## Crystal Caverns

The original cargo passage opens into Sunstone Hall at (−21, −25, −76). The cavern shelf meets the city at Z −154. To regenerate only the ridge opening with Blender 5.3, use `blender --background --python game/scuba/reef_kit/build_reef.py -- --cavern-mouth-only` from the project root. This updates the bay tiles and their bounds. Reimport it before testing. [cavern_art.gd](cavern_art.gd) builds the extension. Keep the arches aligned with the door positions and the final vent clear at (−29, −23, −152).

[reef_prisms.json](../network/browser/reef_prisms.json) supplies the Godot client and account server with the same rooms. Centers and doors use world X and Z. Other coordinates are offsets from the room center. Beams have eight headings starting at +X and turning toward +Z in 45° steps. Mirror angles advance by 22.5° per turn. Keep the start angles stable for saved games. The lit angles reconstruct completed halls.

[prism_path.gd](prism_path.gd) and [reef_prisms.mjs](../network/browser/reef_prisms.mjs) trace each turn. The low nine bits of the save hold three 3-bit turn counts, with the number of completed rooms above them. The server checks the previous state and proximity, then saves the turn and any newly earned Stars together. Only the prize flags are shared with visitors to the Dive Shop. Run both checks after changing a room.

```sh
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_prisms.gd
node game/network/browser/test_reef_prisms.mjs
```

## Return boat

Move or rotate `Activities/ReturnBoat` as one fixture. Keep its origin at sea level (Y = 0). The launch, striped buoy and ladder sway together. The solid steps and boarding marker stay fixed. Keep the approach from the first ring clear. The boat uses the same launch as the outward crossing. Rebuild its ladder, buoy and the low beds around the waterline with `blender -b -P game/scuba/reef_kit/build_reef.py -- --boat-only`.

R shows the sonar bearing home. In the caverns, follow Exit to clear the shelf. Hold Space to surface, or Shift to dive again. By the stern ladder, E or controller X offers the ride. Use Enter or A to board, Esc or B to keep swimming. On touch, tap **Board boat** and choose either option. **Dock now** skips the return voyage. The Dive Shop shortcut still works anywhere.

After importing, run `godot --headless --path . --script res://game/scuba/test_scuba_return_boat.gd --fixed-fps 60` to check the swim from the wreck, surfacing, boarding, canceling and the full crossing. Run `test_scuba_presence.gd` as a host and guest with the same arguments as the cargo test below to check that one diver can return while a friend stays at the reef.

## Rescue Pebble

Look to the right of the first musical ring in Sunbeam Shallows. Press **E**, controller **X** or the yellow touch button to use the action shown. R or controller Y toggles Sonar. You can explore Turtle Inlet without starting the rescue.

1. **Calm Pebble.** Move close, start calming and stay still for about 2½ seconds. Fast swimming drains trust. Swimming away ends the attempt.
2. **Sink the float.** Follow the orange cord to the striped float. Grab it and hold Shift, RT or **Down** until you reach about 5.2 m. Ease off and the float pulls you back up.
3. **Unwind the line.** Take the line at the coral. Use the overhead view to swim a circle in either direction. Turning back winds the cord back up. Stay close to the post.
4. **Free the flipper.** Watch the rear flipper. Pull once during each rest, three times in total. Pulling during a kick costs one good pull.

Pebble now follows the bubbles left along your actual path. Use **Wait here** to scout and **Call Pebble** to start swimming together again. If you get too far ahead, swim back and call. A scare sends Pebble to shelter. Follow the marker and use **Comfort** to try that stretch again. There is no damage or countdown.

| Stretch | How to cross |
| --- | --- |
| Jellyfish Garden | Follow the gaps through three rows of moving jellyfish or change depth to avoid the bells and tentacles. Leave room for Pebble to follow. |
| Current Channel | Swim against the flow to stay upstream of Pebble. Rest behind the two rocks and cross between surges. A second diver can swim upstream to shield the turtle. |
| Shark Pass | Stay low in tall seagrass. Watch the patrol and slip by, or activate a bubble vent to draw the shark away. A friend can swim to a vent while you lead. |
| Shell Cove | Arrive together. Pebble celebrates with three family members and greets you on later dives. After the celebration, **Rescue again** at the cove starts a practice run at the first ring and keeps the completed save. |

The [route](../network/browser/reef_turtle.json) supplies the same stops and save order to Godot and the browser server. Use matching builds. Each diver saves progress after every rescue task and completed stretch. On a new dive, return to Pebble at the last checkpoint and call to continue. Completed saves keep ID 5, so the new order is 0 → 1 → 2 → 3 → 4 → 6 → 7 → 5. Cargo, Stars and photos are independent.

The inlet spans X 0 to 58 and Z 26 to 72. Keep the solid banks in **Sanctuary** separate from the soft beds. Check the openings, rocks, grass and vents in [turtle_inlet.gd](turtle_inlet.gd) when moving scenery. Rebuild the inlet from the project root and reimport in Godot.

```sh
blender --background --factory-startup --python-exit-code 1 -P game/scuba/reef_kit/build_reef.py -- --sanctuary-only
```

The rescue test drives the swim controls with a temporary profile. The expedition test covers the new shoreline and arches. Use the two-client commands below with `test_scuba_presence.gd` to check shielding, vent help and independent progress. The account test uses two disposable players and restarts a local server.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_turtle.gd --fixed-fps 60
godot --headless --path . --script res://game/scuba/test_scuba_expedition.gd --fixed-fps 60
godot --headless --path . --script res://game/network/browser/test_reef_photo_packets.gd
node game/network/browser/test_preview_accounts.mjs game/network/browser/standalone-runtime
```

## Coral Kingdom

Swim west of the boat, past the old edge of Sunbeam Shallows. Follow **Sunfins** on Sonar or enter through the open channel at Z +42 from Turtle Inlet. The two activities can be played in either order. E, controller X and the yellow touch button share the action shown.

### Herd the Sunfins

Start **Herd sunfins** beside the yellow fish. Swim behind the school and steer it through the moving pearl opening under the peach arch. Fish scatter when crowded. If you miss the opening, regroup for another pass.

Two fish break away at the turn. Circle around them and steer them back to the six waiting fish. Watch the streaks that show the crosscurrent. Steer against it to get through the mint arch. Stay about 5–8 m from the school as the fish settle at the Crown Garden anemone. Another diver can help from the side. Choose **Herd again** at the garden for another run.

### Hermit Hollow

No quest or prior conversation is required. The three shell types appear in different places around the reef. They have no markers, proximity hints, special stands or Sonar targets. Swim close enough to collect a shell automatically. Your pouch survives leaving a dive. Visit the hermit crabs to hand over any matching shells. Each crab accepts one per set. When all three have new homes the next set is scattered immediately.

### Prizes and testing

| Rescue | Collectible | First | Repeat |
| --- | --- | ---: | ---: |
| Sunfin school | Sunfin Medal | 5 Stars | 2 Stars |
| Pip | Rose Spiral | 2 Stars | 1 Star |
| Fizz | Jade Spire | 2 Stars | 1 Star |
| Dot | Sunset Fan | 2 Stars | 1 Star |

The first complete set adds 4 Stars and a permanent royal pearl bubble trail. Each prize progresses through Bronze, Silver, Gold and Pearl. Each trophy fills a stand in the [Dive Shop display case](SHOP_EDITING.md). Approach the case or choose **Reef prizes** with the Dive Master. Select a prize for a rotating close-up. The **Other divers** button lists the other players connected to your game. Past rescues keep their homes. Play the new challenge to earn its first prize.

The [shared data](../network/browser/reef_kingdom.json) supplies the route, possible shell positions and payouts. Keep the openings in the Blender model aligned with the two gates. The browser server chooses the positions and validates the pickup, handoff or gate sequence. Save the balance, completion counters and pouch in one write. Retries use the same completion number. Ship the client and server together.

Rebuild the western shelf and adjoining inlet together. Import in Godot before testing. For two divers, use the host and guest commands in the mail section with `test_scuba_presence.gd`.

```sh
blender --background --factory-startup --python-exit-code 1 -P game/scuba/reef_kit/build_reef.py -- --kingdom-only
godot --headless --path . --script res://game/scuba/test_scuba_kingdom.gd --fixed-fps 60
godot --headless --path . --script res://game/scuba/test_scuba_expedition.gd --fixed-fps 60
godot --headless --path . --script res://game/network/browser/test_reef_photo_packets.gd
node game/network/browser/test_preview_accounts.mjs game/network/browser/standalone-runtime
```

## Photo missions

Walk to the aquarium beside the Dive Shop exit or choose **Photo missions & aquarium** at the counter. Select **Take mission**, then **Start dive**. An assignment stays active across dives. A photo already in the book still needs a fresh shot for this assignment.

- Sonar points to the nearer missing target and shows whether to swim up or down. Look for the **Fish** or **Site** tag. The two shots can be taken in either order.
- Center the subject until the brackets turn mint and **Take photo!** appears. Press F, RB or **Photo**. Hold the same individual in frame for about half a second. Back away to fit a large arch. Solid scenery blocks the shot.
- Return to the counter or tank and choose **Add to aquarium**. A turn-in awards 5 Stars. Each of the first five assignments adds one fish and one salvage piece. A second and third circuit grow the schools to fifteen swimmers. Further trips continue earning Stars.
- **Feed fish** draws the school to the surface in the close-up view. It costs nothing and does not affect progress.

| First circuit | Fish | Landmark | Salvage |
| --- | --- | --- | --- |
| 1 | Clownfish | Coral Gate | Anchor |
| 2 | Blue Tang | Peach Arch | Ship bell |
| 3 | Butterflyfish | Plane cockpit | Propeller |
| 4 | Coral Grouper | Mailboat flag | Helm |
| 5 | Parrotfish | Crystal Arch at the bay entrance | Crystal cluster |

Keep the order of the fish and sites in [reef_survey.json](../network/browser/reef_survey.json) stable. The number of completed missions determines the current pairing and tank contents. Move the corresponding coordinates when changing the swim lanes or landmarks. The camera checks framing and visibility. The account server checks the assignment number, subject, current zone and proximity. The album update and mission photo share one save. Claiming the reward updates Stars and the collection together. Repeated receipts cannot pay twice.

```sh
godot --headless --path . --fixed-fps 60 --script res://game/scuba/test_scuba_aquarium.gd
node game/network/browser/test_reef_photos_preview.mjs game/network/browser/standalone-runtime
node game/network/browser/test_preview_accounts.mjs game/network/browser/standalone-runtime
```

## Wreck mail recovery

See [the six-phase underwater world plan](UNDERWATER_WORLD.md) for the regions and milestones. The [underwater roadmap](UNDERWATER_ROADMAP.md) covers the separate city adventure and its release boundary.

**Find mail** shows the next parcel. Swim within 3.1 m and use Q, controller B or the touch action to attach, release, catch a drifting parcel or help a friend. Keyboard B still opens the Photo Book. A second diver reduces drift and takes over if the first lets go. Use P or tap **Ping** in multiplayer to mark your current location for six seconds.

1. **Cockpit mailbag** — Aim for the bubble column east of the plane. Steer against the turquoise streaks and guide the balloon into the striped net. Holding Down overrides the balloon.
2. **Wing case** — Tow the trunk along the sand to the bubbles at the western overhang. Wait for its balloon to inflate and steer for the net. The bladder stays filled if you lose the line.
3. **Map tube** — Follow the envelopes down into Shipwreck Bay. The tube sits off the mail boat's port side. Watch the shark turn away before grabbing the tube. A clean pickup gives you three seconds to get moving. Aim for the striped net and ride a lull in the six-second current or use the calm western side. The postcard points through the crystal arch and back under the shelf. Both entrances are always open.

**Escaping the mailboat shark**

- If the shark spots the tow, the orange meter gives a warning before it chases. Swim low into either bed of mint-green kelp or move west of X = 4. Leaving cover gives you three seconds to get away.
- Press **E**, controller **X** or tap **Bubbles** in the deep water by the mailboat. Swim away from the plume. A friend can drop it off to one side while you tow. The shark follows the bubbles for 4.5 seconds. The crew shares a 12-second refill.
- A bump unclips both ropes. Swim close and use **Catch** to take the tube back while it floats. Either diver can catch it. The shark gives you seven seconds to get clear. If the tube settles, pick it up where it landed. Both earlier deliveries still count.

Each catch shows a stamp for 4.5 seconds. After the last stamp, return to the final net and choose **Replay** to start over. This shared prototype awards no Stars or saved items. The Dive Shop exit stays available throughout the trip.

Keep [the shared rules](../network/browser/reef_cargo.json) aligned with the vents, nets and seabed. Recheck the clear lanes in [cargo_round.gd](cargo_round.gd) and [the browser host](../network/browser/reef_cargo.mjs) after moving rocks. The Godot session hosts LAN hauls even when its own player is elsewhere. Browser clients receive crew and cargo positions through the reef world snapshot. Use matching host and client builds.

After importing, run from the project root.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_cargo.gd
godot --headless --path . --script res://game/scuba/test_scuba_expedition.gd --fixed-fps 60
godot --headless --path . --script res://game/scuba/test_scuba_shark.gd --fixed-fps 60
node game/network/browser/test_reef_cargo.mjs
```

For the two-client check, run the following commands in separate terminals with the same unused temporary file path and available loopback port.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_cargo_lan.gd -- host <invite-file> 24871
godot --headless --path . --script res://game/scuba/test_scuba_cargo_lan.gd -- guest <invite-file> 24871
```

## Open water wildlife

Follow the humpback on Sonar. Swim beside it in the same direction for five seconds. The meter fills as you keep pace and fades if you fall behind. A contact call and three rising bubble rings greet each successful diver. Use **Photo** or F to save the humpback in the Reef Photo Book from up to 32 m away. The original eight IDs remain valid.

The mailboat shark banks around Shipwreck Bay at roughly 18–24 m depth. Both wreck sharks count toward the Reef Shark photo. During the third haul the same shark guards the tube on the port side. It only chases a tow. Free divers can keep swimming and taking photos. The Shark Pass encounter with Pebble remains separate.

Edit the routes in [reef_wildlife.gd](reef_wildlife.gd). The humpback circles the reef in 96 seconds and the shark normally completes three laps in that time. During the final haul, [the cargo host](mailboat_shark.gd) controls the shark and shares its position, heading and timers with each diver. Both use elapsed time from the first diver entering the reef. Joining midway or opening the book keeps the circuit moving. Greetings and discoveries belong to each diver.

Rebuild the humpback with Blender 5.3 using `blender -b --factory-startup --python-exit-code 1 -P game/scuba/reef_kit/build_humpback.py`. Keep local +Z forward. [The swim shader](humpback.gdshader) flexes the tail stock, flukes and long flippers. Import the model in Godot and check the circuit, Photo Book and shared clock.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_wildlife.gd
godot --headless --path . --script res://game/scuba/test_scuba_photos.gd
godot --headless --path . --script res://game/network/browser/test_reef_photo_packets.gd
node game/network/browser/test_reef_cargo.mjs
node game/network/browser/test_reef_photos_preview.mjs game/network/browser/standalone-runtime
```

## Reef art

Keep the sand aligned with the swim floor. The Coral Gate, cockpit and the deep swim-under shelf retain explicit scene collision. The new cavern shell, bay rocks and mail boat supply their own triangle collision for both camera and diver. Keep the cave exits clear of rock and plant batches. Three colored lights mark the bends. Rebuild just the expanded terrain with `blender -b -P game/scuba/reef_kit/build_reef.py -- --bay-only`. The same generator builds the departure islands and a single mesh shared by all musical hoops. The water and seabed shaders add animated sunlight without extra lights or image textures. Rebuild the kit with `blender -b -P game/scuba/reef_kit/build_reef.py`, then import in Godot and run `test_reef_kit.gd`.
