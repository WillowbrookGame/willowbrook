# Island charter boats
Original low-poly Blender art for the two moored fishing charters and the Dive Shop reef trip.

- Inshore center-console charter: canvas shade, coolbox, rigged rods and one outboard.
- Offshore charter: compact pilothouse, rod racks, coolboxes and twin outboards.
- Dedicated reef launch: open aft deck, ten tank stations, diver-down flag, stern platform and swim ladder.

Rebuild the three assets with `blender -b --python build_island_boats.py` from this directory. The origin is at the keel; the bow points +Z. The charters scale up at their existing moorings; their fishing exclusion envelopes follow the bigger hulls. The reef boat is animated only in the real departure scene. No new boat rental, charter, or driving mechanics are introduced.

Preview via `res://browser-preview/open-island-boats.gd` in a disposable `Willowbrook-Island-Boats-*` app-data profile. Add `-- --dive` to start at the Dive Shop, `-- --probe` to test both charters and the real dive flow, or `-- --capture` on a display to capture them.
