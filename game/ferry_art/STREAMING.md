# Town to Island ferry experiment

Based on River Valley `667412c`. This is the two-dock proof from the ferry plan.
Use a disposable local preview account. The Web preview accepts
`?woods-full=1&town-stream=1&lazy-scene=1&ferry-stream=1`. Add
`&ferry-seconds=1.8` for the short sail. The default experimental sail is
3 seconds. Without the ferry flag the original Island and travel card remain.

Walk south to the Town pier. Board with the normal action and look back
from the sand. Walk back onto the pier and board for Town. The fence marks
the end of this test area. Fishing, shopping, the slide, charter and Scuba
are on the original map only. No persistent progress is created here.

## Design

Town remains the host. The existing water, camera, player and nearby-detail
streamer stay active. The client builds a small landing in stages while the
avatar boards. It displays one moving boat and reverses it into the berth.
The proof retains the Town core and uses a rotated Island root. Only the
local presentation moves at sea. Once ashore the session changes between
`town` and `beach`, transforming position and yaw at the network boundary.
The landing is freed after returning. If the landing misses the readiness
check for a second, return control at the origin. The proof does not
automatically switch to the full Island on a failed crossing.

Run `python game/ferry_art/slice_landing.py` after edits to the source
Island scenery or ground. The small scene slices reuse existing geometry
without loading the activity scripts. The town bay replaces the Island
water and sky. The shops are distant shells. Decorative palms and umbrellas
are also repeated near the bounded walk.

## Checks

Run the engine with `--headless --fixed-fps 60 --script res://game/test_ferry_link.gd -- --ferry-stream --woods-full --town-stream`.
Also run `test_island_ferry.gd` and `test_ferry_clearance.gd` without flags
and the full Woods test with both links enabled. The clearance test covers
legacy motion. Check the new turning arc visually in both directions.

Before expansion, profile the shoreline group, smooth the swap from the
distant postcard, check first-person boarding, audio, pets, two clients,
network recovery and retained memory. Test the independent full Island to
Town return after Scuba. Do not enable by default on the basis of pier timings.
