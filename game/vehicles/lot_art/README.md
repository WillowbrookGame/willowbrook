# Willow Wheels visual preview

On WorleyDT: `& "$HOME/Open-Willowbrook-Willow-Wheels.ps1"`. An isolated profile starts in Town at the dealership. Use the usual Shop at Willow Wheels interaction. `-Probe` verifies the art-only installation and `-Capture` saves the same view before/after.

`willow_wheels_art.gd` exposes the visual-only installer `install(town_scenery)`. Keep the original dealership nodes, sales contact, both walk-ups, display cars, and collisions. Regenerate the original GLB in Blender background mode using `--python game/vehicles/lot_art/build_willow_wheels.py`.

Normal Town uses this kit; the combined Vehicle Art launcher provides an isolated playtest.
