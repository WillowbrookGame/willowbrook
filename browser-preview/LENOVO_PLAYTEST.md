# Town, Scuba and Balloon Climb on the Lenovo

The combined build kept Town walking above 30 FPS on the first Green and
ferry routes. The main risks before rollout are brief freezes underwater,
overlapping directions and an intermittent expedition check.

## Reference measurements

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

- [ ] **Trace the first movement and turn.** Take the ferry to the Dive Shop,
  start a day dive, swim forward, enable sonar and turn. Repeat the turn,
  then try a night dive. The combined build had an 822 ms swim frame absent
  from an earlier pass and a 922 ms night turn. Both builds paused on the
  day turn. Compare repeated first and second attempts, recording the
  slowest frame and counts above 200 ms alongside WebGL program links and
  scene work. Links alone cannot identify the cause. Also check first turns
  in Firefly Woods (967 ms) and on the Island (811 ms).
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
  first run. Two subsequent runs per build were clean.
