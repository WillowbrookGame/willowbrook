# O1 · Ocean coverage and proving route

29 December 2026 · Scuba preview `7e9a92a` · Static survey

**Proceed to O2.** Try the small transparent patch over existing scenery at A. Keep the baked fallback. O1 changes no terrain, controls, server, saves or live data. The new route is a proposal for O3 through O6. Ordinary swimming remains open for O3A.

**Direction selected.** Gently rolling sand and rock with occasional shelves. Use medium depth in the open ocean. Let each future dive site override the depth locally and blend back to its neighbors. Leave exact depths and tile dimensions open until a crossing can be measured. Keep existing 6.4 m shallows, 30 m terraces and the 60 m Deep in place.

## Reproduce the chart

Use a connected preview stage with the Godot survey and both route JSON files from the [island workflow](README.md). Run from the repo root, choosing a fresh report directory outside the stage.

```sh
node tools/island_i1/ocean_survey.mjs /path/to/stage /path/to/report
```

Open the generated index.html offline. The survey imports the connected host's Crossing and uses its pier's Voyage collision checks, including the Snowbell inlet, heading-sensitive piers and Lantern Key extension. It never starts a host. The report includes the input digests, full heading mask, station coordinates, profile counts and polygons in survey.json. sides.csv contains all flagged coarse poses and pier-detail.csv the finer sweep. The output survey.json is a report and must stay outside the input stage.

The saved stage originally came from `c5e116d`. Its coast generator, survey script, course, hull, Reef rules and placement inputs match this revision by digest. The route generator change extracted the compact client copy. The survey checks it against host geometry, checks both current port and basin files, and runs the current branch's helm rules. Revisit the recorded floor rectangles and deck dimensions if the art changes.

## One conversion boundary

Use metres east and south in Town. Sea level is Y = −0.16. For Reef local (u, y, v), rotate (u, v) by 220° in the chart plane and add (−48.503626, 287.232081). Add −0.16 to y. Invert once for Reef-local consumers. The center at (−145, 312) is a landmark. Using it as the transform origin would move every activity. Snowbell keeps (−321, 771) at 35°, and Lantern Key stays at (94, 453). Use the shared frame for boats, return targets and ocean streaming. Keep all mission, cave and movement coordinates inside the existing Reef system.

## One route, two separate anchors

| Station | Town X, Z | Check |
| --- | --- | --- |
| Ladder | −28.90, 274.44 | Reef local (−6.8, 22.4). Exit by foot or swim. Keep hulls out. |
| A | −28.90, 284.44 | Ten metres south. Face east. Enter from the south side clear of the pool. |
| Swim limit | 29.55, 284.44 | 58.45 m from A. Reef local X = −58. Keep the diver and camera moving across it. |
| Sand edge | 37.38, 284.44 | 66.28 m from A. Reef local X = −64. Join the floor at 6.4 m depth and blend offshore. |
| B | 52.00, 284.44 | 80.90 m from A, 14.62 m beyond the sand. A plain bottom is needed here. |
| Near shore | 31.28, 152.57 | Leave B heading north toward sand at (31.28, 140.57). Stop the boat 12 m short. Check the last swim and walk separately. |
| Open sea | 40, 550 | Medium-depth continuity, empty-water streaming cost and a reversible return. |
| Lantern Key | 129, 453 | Test the east shelf and clear the north pier. Also check the east outer limit at (305, 478). |
| Snowbell | −256.18, 617.40 | Check the inlet, ramp, finger, reduced peaks and ice. Avoid the isolated cells. |

Start from the platform berth, reverse clear and approach A from the west. At a proposed 3 m depth swim A → B → A, reboard deliberately or swim back to the ladder. Separately anchor at B and reverse the trial. Leave the solo boat where it was anchored. Test boat loss and the alternate beach return later. The polyline samples at ≤25 cm pass the static hull test on approach (443), A to B (325) and B to the near-shore stop (535). The ladder leg is for swimmers only. Its last 22 of 41 samples exclude a hull. These are horizontal checks. Turning, actual swimming, coral clearance, depth and walk-out still need gameplay tests.

## What occupies the chart

| One-metre grid, cell centers | Count |
| --- | ---: |
| Inside the extended outline before clearance | 735,262 |
| Legal boat center for at least one sampled yaw | 525,678 |
| Inside current swim areas and legal for a boat | 64,338 |
| Existing floor beyond swim areas under legal boats | 70,817 |
| New plain seabed needed under legal boats | 390,523 |
| Additional swim cells excluded for boats | 621 |
| Boat cells outside the current Reef pose square | 321,453 |

No sampled swim cell lacks a floor footprint or falls outside the outer polygon. The five rectangles from reef_bounds.gd, the Deep and Lantern Sound protect all existing activities, including the Kestrel course and nursery. Reserve the union of the real sand mesh and generated floor sheets from cavern_art, canyon_art, city_art, nursery_art, deep_art and lantern_sound. Their skirts overlap each other. Keep their existing draw order and trim new geometry to their union. A footprint does not guarantee that the sector is resident or the surface is swimmable. The 32 m coast tint in bake_shallows.gd varies with noise and supplies no depth or collision.

Use the 220-point beach contour, Snowbell's triangulated rim and ramp, and Lantern Key's tapered sand shelf. The host uses wider peak reservations at Snowbell peaks 33 and 35. Keep the surveyed runway and marina omissions. Treat the Town shore at Z = 59.8 as a host limit. Mountain bases, ice, track structures and the Key's submerged edge use conservative footprints. The existing floor reaches 15 sampled cells under the beach charter end. Within current swim bounds, 199 cells are under the platform, 43 under its approach and 48 inside the remaining rope footprint. No other dry-shore overlap appeared. Keep usable water underneath these structures. Exclude the deck disk, jetty posts, rails, ladder and pool from automatic surfacing or boarding. The ladder remains a deliberate return. The connected underwater view currently copies the deck meshes with a 7.92 m radius disk collider. Keep visual posts distinct from actual collisions.

Crystal Caverns uses the rib widths plus 0.4 m and interpolated roof height relative to −29.5 m. The highest chamber ceiling is −11.5 m. Keep vertical checks and preserve openings. A boat passing over the footprint must never expose swimmers through the roof.

## Exit and return risks

At every 1 m cell center, test eight headings 45° apart from +Z toward +X. Check two potential exits 3.6 m to either side with 1 m clearance. That 4.6 m envelope fits inside the helm's roughly 5.45 m radial setbacks. Recheck heading-sensitive rectangles and the reserved swim lane separately. These dimensions are survey assumptions. Validate against an equipped character before enabling jumps.

- Of 4,202,660 allowed poses, 1,266 had one side reserved. Four had both sides reserved, at (−29.5, 280.5) and (−28.5, 280.5) facing north or south.
- At 25 cm spacing and 15° increments near docks and ropes, 85,082 legal poses included 50,792 one-sided and 242 double conflicts. All double conflicts involve the platform ropes, between X −30.25 and −27.50 and Z 280.00 and 281.25. Both candidate positions clear the lane 5 m farther south in every flagged fine sample. Stay aboard and prompt the captain to move clear. Never push a player through the ropes.
- Each of the four actual moorings has one reserved side. Prefer regular docking. At sea, revalidate the chosen side at entry and again at return. Preserve a way to reach the crew's boat or request help if the captain leaves.
- Four-neighbor flood fill from A leaves 30 isolated centers near the Snowbell inlet and 37 east of the island. None rejoined at 25 cm steps. The coordinates are in survey.json under isolated. Do not spawn or recover crews in those pockets. A static empty center alone cannot establish that a boat can reach it.
- Sampling cannot prove all continuous poses. Recheck arbitrary yaw, capsule clearance, water depth, obstructions above, a connected return path, moving crews and the actual hull at runtime. Keep players aboard if neither exit can be validated. Treat unsurveyed cases as pending.

## Contracts to revisit before opening the ocean

- **Movement and presence.** reef_bounds.gd slides against five rectangles. The host cleanPose and client message_schema.gd use a separate ±240 m local X/Z envelope. Host Reef Y runs from reefMinimum (−30 to −60) to +25. The minimum is coarser than the actual shelf. B is inside the envelope but outside swimming. Lantern Key and Snowbell exceed it. Validate a separate world-water pose against the actual bed and shore on the server and client. Do not globally relax existing zone limits.
- **Admission and rewards.** connected_host.mjs currently checks the platform, equipped profile and ladder foot within 2.45 m. Keep the introduction and server-owned gear checks. dive_styles.mjs counts continuous Reef movement toward 60 m with a 2 s maximum gap and a 24 m/s cap plus 1 m tolerance. Ordinary swims and boat travel must stay outside dive credit. Retain server authority and use disposable test profiles.
- **Sonar and rescue.** reef_sonar.gd and return_boat.gd currently target the fixed ladder. The local prompt checks 2.65 m, forward side and height. The host requires a Reef pose within 3.55 m and Y ≥ −2.35, or confirmed help after 3–32 s within 1.5 m. Give the crew boat and fixed ladder distinct targets. Check safe surfacing before showing a climb prompt. A coordinate alone is insufficient under a roof.
- **Camera and visibility.** connected_voyage.gd disables the walking viewport on admission and restores it on return. Keep a single active input and camera owner. Preserve heading and position across entry, the two edges, surfacing and return. The host currently sends one nearest occupied boat within 36 m to a diver down to 20 m and one fresh swimmer within 26 m and above 8 m depth to a surface viewer. Suppress the proxy wherever the same live actor is drawn.
- **Residency.** reef_stream.gd uses create/prefetch/release radii of 84/102/116 m for rock, 62/78/92 for gardens and 44/56/68 for life. Measure memory, crossing seams and frame time before choosing a new terrain size. O2 only compares the nearby view with the bake. Keep the original platform route available throughout.
