# M1 · Mainland and Birch Crossing

Desktop geography decision on top of 8676bc0. No runtime import, save change or scene swap. The two dimensional survey passes. The next step is a small M2 terrain trial. Ground height, route feel, actual flight visibility and tablet performance still need a built world.

## Permanent map

Use layout.json in Town metres. X increases east and Z south. The survey derives the 2.712 × 1.643 km coast by two rounds of corner cutting at 23% and 77% with the ferry notch restored exactly. Use the exported rim for the next trial. Keep the six Town IDs, airstrip, Woods, Skyhill, Academy, Snowbell, Reef, Lantern Key and beach routes fixed. River and lake banks are planning geometry. Retain the existing Woods river and reserve a crossing where the proposed outlet passes under the Skyhill trail.

- Begin with Cedar Grove built, Maple Hollow, Fern Meadow and Birch Crossing as greens, and the remaining nine sites as countryside. Never retire an existing house. Use the server street count. Retain one roundabout, initially at (−608, −12), finally at (−1814, −12). A street opening changes the road end, never the coast.
- Hold the road beds and home pads at Town grade Y = 0 for all thirteen layouts. Preserve the swept street coordinates, 6 m half-width including walks, 14.4 m outer loop radius and straight junctions. A reservation is free terrain until occupied. No early pavement or blocking collision on undeveloped sites. The survey exports 104 potential neighborhood addresses, not a change to the server profile limit.
- Keep the opposite side of each junction open for attractions. Use the one at Birch Crossing for recreation. Protect the 220 × 150 m area from X −664 to −444 and Z −270 to −120. Face the original gate south from scene origin (−554, 0, −195). The connection north from the road junction is 147.5 m to the edge of the entrance path. The Town skate plaza remains a starting point. The old Cedar Grove park idea is retired.
- Reserve a 4 m walking corridor from the annex to the lakes and foothills. Its feeder and loop total 2.53 km counting the feeder once. Keep a gap through the trees. No future street or yard intersects this route. Use the terrain for movement, never the boundary of a reservation.

## Measurements and conflicts

- The closest surveyed housing pad is 12 m from the recreation reserve. The park footprint has 45 m to the reserve edge at its closest point. The 222 remaining authored meshes fit with the 5.6 m camera and 0.27 m clearance. The four named standalone backdrop grass sheets extend outside the reserve. Remove them from the connected version at M4. The west fence remains solid today. Cut a matching visible and physical opening at annex local Z −12.5, clear of the seats, scooter and spare board. Preserve the pool excavation below Y −3.55. Allow for the shell to at least −3.65.
- Skyhill's nearest sampled path edge is 3.31 m inside the coast. Keep support under the trail and avoid new scenery there. The boat control boundary clears the shore by 3.80 m at its closest sample. This is the boundary itself. The simulation also keeps the center one hull radius inside. The measured reversal kept 12.14 m from the shore with a conservative 5.45 m turning disc.
- All 54,846 active swim cells north of or at Z 200 have a finite seabed and clear the mainland. Test new swimming at the unsurveyed edges in M3. Preserve the old channel until then. Flight and boat views are flat perspective checks on the proposed outline. Neither models the future relief.
- Legacy test_helm.mjs passes on its original chart. With --islands its historical over_launch trial asks for full speed through the permanent platform. The current host stops the boat. Keep that fixture issue separate from the shoreline tests. M1 checks that the platform is solid and its mooring legal, then checks the channel traces against today's rules.

## Reproduce on desktop

From the repository root with Node 24. Redirect output to a disposable directory outside the checkout. Plain survey needs no generated files. With a saved original helm.csv, add --helm and the trace path to check the two Willowbrook laps and the channel reversal against the current host.

    node game/network/browser/test_cedar_lane.mjs
    node tools/mainland_m1/survey.mjs
    node tools/mainland_m1/survey.mjs --geometry > <output>/geometry.json
    node tools/mainland_m1/views.mjs <output>

Use Godot 4.7.2 in a disposable imported project copy with this script included. Pass the absolute geometry file after the double dash. The script instantiates the authored park at the proposed location, casts against the floor and fence, checks the actual ridge edges and confirms the ferry cut. The annex test excludes the fence in its second set of rays only. No fence is edited.

    godot --headless --path <copy> --script res://tools/mainland_m1/check_scene.gd -- <absolute-geometry.json>
    godot --headless --path <copy> --script res://game/test_ferry_clearance.gd
    godot --headless --path <copy> --script res://game/home/neighborhood/test_neighborhood_routes.gd
    godot --headless --path <copy> --script res://game/skatepark/test_skatepark_layout.gd

## Remaining decisions

M2 asks which summits should be reachable and how densely to dress the countryside. M3 covers public walking routes, the Academy hike, coast swimming versus charter expansion and inland water. M4 covers the annex entrance. M5 covers permits and off-road riding. M6 reviews desktop and later Lenovo evidence before any change of default.
