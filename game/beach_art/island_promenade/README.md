# Island promenade preview

A new timber gateway and boardwalk connect the Island ferry to the fishing pier,
the charter dock, slide and dive shop. This is only in the Beach facelift branch.
The walk follows existing ground and deck collision; the plaques are scenery,
not new actions. The moving ferry, shoreline, shops, slide, umbrellas, dive boat
and fishing charters still use the existing scenes, locations and gameplay.

The Blender source rebuilds four static vertex-color sectors with one shared
Godot material, no additional textures, dynamic shadows, lights or physics.
Use `blender -b -P game/beach_art/island_promenade/build_island_promenade.py`.
The island is dressed when normal Beach scenery loads, never in the separate
dive departure scene.

On WorleyDT open `& "$HOME\Open-Willowbrook-Beach-Facelift.ps1"`. Use
`-Area Town` for the full ferry approach via Town, `-Probe` to check the
asset budget and unchanged signatures, or `-Capture` to make screenshots.
