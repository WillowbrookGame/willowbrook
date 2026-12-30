# Shared world · W9 handoff

30 December 2026 · Connected preview through `938bb15`

**Approved for integration.** The tested journeys work. Some moving sections
still fall below 30 FPS and some transitions still exceed 200 ms on the
Lenovo. Keep these as follow-up work. Prioritize lost progress, blocked
travel and recurring problems players actually encounter.

## Launch and recovery

Use the [connected game instructions](README.md#i9---connected-game-preview)
with matching staged files and host. The plain preview URL selects the shared
world. The stock package does not stage the island files. Packaging and
deployment are separate decisions. Keep the original Dive Shop shortcut.

Before switching routes, finish any dive, settle rewards, dock, leave the
crew and return to Town. Reload the same origin with just `?shared-world=0`
for the previous streamed Town. Remove the query to restore the shared world.
Keep the host and account unchanged. The switch is per client.
`?classic=1` bypasses streaming entirely.

## What passed

Desktop Chrome and a physical Lenovo TB361FU ran the W9 checks in segments
using disposable accounts. Some legs began at prepared locations. All 171
tablet tab checks passed. The successful routes logged no runtime errors.

- Two divers swam at night, completed Pockets across dawn and earned 6 Stars
  each. Rejoining after a forced disconnect did not duplicate the award.
  First night swimming peaked at 155.1 ms. Geared beach entry peaked at
  62.1 ms and repeat entry at 32.2 ms. Walking ashore peaked at 68.0 and
  56.6 ms. Test moving passenger jumps separately.
- A charter was visible in open water and hidden behind a Sanctuary rock
  and a cavern in two fixed views. Earlier W4 checks covered a live overhead
  crossing, the full locker trip and Lantern Key. W9 did not repeat all three.
- Passenger recovery, takeover, rescue, the Library quest, home access and
  revocation, flight and charter return worked. A fishing sale, balance,
  dive count, gear and outfit survived switching routes and switching back.
  W8 covered the separate activities, including a full two-player Paintball
  match with one reward per player.
- **Controller closed.** The player confirmed working controls on the Lenovo
  and identified the controller changing input mode on restart. Check its
  selected mode first if input mapping changes. The trace did not capture
  a complete physical reconnect and right-stick sweep on the same page.

### Residential rendering follow-up

After flying to Snowbell, the loaded Cedar Grove streets kept drawing behind
the ocean skyline. Retain the nodes and hide them with the distant Town.
One additional paired trip per device checked the marina, charter and guided
flight back. The Lenovo passed 13 single-tab checks. Its beach approach rose
from 27.2 to 33.8 FPS and docking from 24.7 to 33.2 FPS. Median docking draws
fell from 878 to 504. The slowest three seconds on the boat improved from
23.7 to 31.9 FPS. No frame reached 100 ms on the marina walk or charter
return. The waterfront remained visible and the passenger saw the streets
again at the Airfield. Retest both the Airfield and ferry when changing
visibility thresholds.

## Remaining work

Measurements below are individual Lenovo observations. Start with one
first visit and a repeat on the same route, camera angle and device.
Record the slowest three seconds as well as the worst frame.

| Priority | Observation | Next check |
| --- | --- | --- |
| Recovery | Forced disconnect during sunrise stalled for 668.2 ms. First moving jump stalled for 378.4 ms. Both recovered. | Test loss at steady noon and uninterrupted dawn separately. Trace first splash, reboarding and rescue. Verify exactly one dive credit and no duplicate rewards. |
| Longer sessions | Graphics estimates settled at 192.76 MiB on four Green returns and 209.46 MiB on two beach returns. The three ferry returns measured 185.81, 191.73 and 191.90 MiB. | Repeat complete flight, charter and ferry circuits in one session. Compare settled graphics, nodes, resources and Chrome PSS at the same starting point. Short loops cannot rule out long-term growth. |
| Sustained movement | Town-facing swims averaged 25.1–29.6 FPS and the Woods exit 28.8 FPS. The offshore allowance around 24 FPS applies only to that view. | Compare shoreline detail, draw calls and peer updates with one and four swimmers. Preserve transparent water, nearby outfits, docks and collision. Check the Woods exit separately. |
| Camera and interface | A rack obstructed the Paintball camera during all three tablet rounds. Airfield quest cards overlap activity progress. Rotating beside the lower cable cabin can obscure the avatar. | Check both team spawns, aiming, touch targets, Look and boarding on the tablet. Verify the HUD at desktop widths too. |
| First visits | Ferry boarding took 214.6 ms then 73.1 and 72.4 ms. Sunny Cafe peaked at 215.9 ms then 71.7 ms. A guest door peaked at 113.6 ms then 39.0 ms. | Separate scene attachment from first rendering. Also trace first platform appearance, Pockets, locker and suit animation, Lantern Key and Snowbell approaches. Preserve home privacy and the ladder view. |
| Mountain and river | The staged Skyhill climb still peaked at 289 ms. Academy appearance and cable arrival need a repeat check. Wildwater opening and start peaked at 590.9 and 288.2 ms. | Keep staged collisions and the resident park. Time tree attachment, scene setup and first shader use separately. Verify a full raft run. |
| Separate activities | Snowbell race menu and start peaked at 656.7 and 663.5 ms. W8 Paintball practice and online entry took 7.07 and 6.34 s, Skate Park 3.35 s and Town returns 2.14–2.41 s. | Loading waits accepted for now. Keep activities separate. Measure time to usable controls and repeat visits. Paintball rounds averaged 54–56 FPS with no frames above 100 ms. |
| Startup | First W9 mainland navigation took 21.78 s to playable Town. Other tablet starts took 9.88–10.48 s including automated sign-in and browser preparation. | On a packaged candidate measure transferred bytes, engine initialization and Town preparation separately. These sessions did not establish cold download cost. |

Before a family rollout, verify a matching packaged client and server on
disposable saves, including rollback. During ordinary play, record where
the player was, which way they faced, who else was present, whether it
was the first visit and whether the problem repeated. Keep private saves
and account details out of reports.
