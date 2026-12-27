# Town, Scuba and Balloon Climb on the Lenovo

The simplified Web jellyfish removed the near-second pause on the first
turn in the measured dives. Shorter pauses remain. The first-swim stall,
overlapping directions and intermittent expedition check are still open.

## Jellyfish follow-up

On 27 December 2026 we compared [the integrated build](https://github.com/WillowbrookGame/willowbrook/pull/288)
(`5a357a5`) with `bad9cfc` on the same Lenovo and settings described below.
The nine [Turtle Inlet bells](../game/scuba/turtle_inlet.gd) now use the
shared opaque glow on Web. The yellow rim is clearer, while the pale center
and some spots are hidden. Native builds retain their translucent caps.

| Trip order | Entry before | Entry after | Worst first-turn frame before | After |
| --- | ---: | ---: | ---: | ---: |
| Day first | 22.81 s | 22.55 s | 944 ms | 156 ms |
| Night following day | 15.75 s | 14.92 s | 278 ms | 156 ms |
| Night first on reopen | 26.31 s | 26.02 s | 956 ms | 167 ms |

Entry runs from trip selection to usable swim controls. We turned at the
boat on each first dive. On the night trip following day we swam forward
and enabled sonar before turning. We reversed build order for the reopened
pages. Each row is one pair. We saw no entry penalty, but the small timing
differences need more runs to establish a typical change.

All five transparent bell programs disappeared from the turn traces.
The shared glow program was ready during day entry. At night both builds
still linked it on the first turn. Neither build created a new reef sector
during the measured first turns. No measured gesture on the simplified
build had a frame over 200 ms.

## Earlier integration measurements

On 27 December 2026 we compared Scuba alone (`65d6f29`) with the combined
build (`002ff0c`) on a physical Lenovo Idea Tab Plus TB361FU. We used Godot
4.7.2 Web Preview, Android 16, Chrome 159, full graphics, a 1280 by 605 CSS
viewport, external power and one foreground tab. Both previews ran on the
same computer over wireless debugging with disposable accounts.

| Measurement | Scuba alone | Combined |
| --- | ---: | ---: |
| New origin, navigation to Town controls | 38.99 s | 39.71 s |
| Warm reopen to Town controls | 27.96 s | 25.48 s |
| First Green walk, facing south, about 20 m | 19.3 FPS | 30.8 FPS |
| First ferry approach, about 60 m | 21.0 FPS | 33.4 FPS |
| First daytime trip selection to swim controls | 22.97 s | 21.44 s |
| First daytime swim | 34.1 FPS | 30.6 FPS |
| Slowest frame on first daytime turn | 933 ms | 933 ms |
| Green walk after the ferry home | 20.0 FPS | 33.0 FPS |

Each column shows one completed run per condition. Timed copies used matching
diagnostics for positions and scene transitions. Touch gestures drove movement
and turns. FPS measures browser animation frame cadence, including stalls.
The first dive was on a warm page. A subsequent night dive on the combined
build took 14.68 s to reach controls. A separate clean export passed sign-in
and Town movement. These checks did not cover every quest or multiplayer on
two tablets.

## Before rollout

- [ ] **Isolate the remaining 156–167 ms turns.** Start day and night on
  separate pages. Turn at the boat before moving, then repeat. Correlate
  slow frames with time spent checking WebGL compile and link status.
  Keep measuring entry so a change cannot hide a pause in the boat trip.
- [ ] **Recheck the first swim independently.** The earlier 822 ms frame
  did not recur in the jellyfish comparison. Start at the boat with a fixed
  heading and swim straight before turning. Log sector builds and the
  slowest frames. The day swims after turning went in different directions
  and built different numbers of sectors, so their FPS is inconclusive.
- [ ] **Keep directions readable on touch screens.** In Shark Canyon, face
  away from Echo until the lower-right “Find Echo” pointer meets Up. Both
  builds partially obscure the pointer. At night, enable sonar and turn near
  the whale. Check that markers avoid each other and the Up, Down and Look
  controls while the player swims.
- [ ] **Verify the cargo route with an obstruction.** Both builds passed nine
  of ten matched repeats of [the expedition test](../game/scuba/test_scuba_expedition.gd).
  The first combined suite run also failed. In the traced Scuba run a
  `FallingCargo` collider stopped the swimmer 1.32 m from the goal at
  `(-21.65, -15, -17)`. [Gameplay](../game/scuba/reef_cargo.gd) had already
  credited waypoint 9 within 3.6 m. The test requires less than 1.1 m.
  Reproduce that placement, verify a player can steer around it and exercise
  the detour in the test. Preserve the check that the player earns credit
  and can finish and replay the route.

## Regression checks and further work

- [ ] Trace the first camera turn in Firefly Woods (967 ms) and on the
  Island (811 ms). Compare a second turn in each scene. These earlier
  pauses were outside the jellyfish test.
- [ ] Time Town startup separately from walking. On the combined first visit
  the engine and pack were both ready by 11.70 s, followed by 9.22 s of
  setup, 18.15 s to draw and 0.64 s to controls. The warm run transferred
  neither binary and still spent 18.28 s drawing. Repeat both conditions
  before attributing a change to caching. Recheck the Green and ferry
  after a dive and after Balloon Climb.
- [ ] Verify the Web depth prepass change across 3D scenes. Visit the
  Caverns, Shark Canyon and the boat again. Check scenery, fish, controls
  and the absence of streaming failures. A cliff can remain resident near
  the boat because rocks release at 116 m and gardens at 92 m. Repeat
  day and night transitions while measuring process memory. Browser heap
  samples alone cannot establish peak memory or GPU use.
- [ ] Recheck [stage resume](../game/balloon_climb/test_stage_resume.gd)
  with a disposable server account. Reach flag 10 and return through Town.
  Expect flag 8 at the start of The Rigging. Unlock flag 48, restart, replay
  flag 10, restart the preview server and sign in again. Expect flag 8
  with flag 48 still available. This passed using scripted landings on
  the tablet. Include a manual climb on the next pass.
- [ ] Investigate headless cleanup separately. The route test retained
  `gentle_waves_stereo.wav` at shutdown on both builds. Canyon and Prisms
  passed their assertions but logged dummy renderer material errors on the
  first run. Two subsequent runs per build were clean. Some headless
  Scuba checks also retained MP3 stream and playback objects at shutdown
  on both revisions of the jellyfish comparison.
