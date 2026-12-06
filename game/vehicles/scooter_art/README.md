# Willowbrook scooter station art

The open-sided shelter and all three numbered docks are one low-poly Blender mesh with a shared vertex-color palette. The installer replaces the old scooter rack and parking plaque visuals only. The original pad, rails, rack collision, and vehicle placement logic are untouched.

To rebuild, run Blender in background mode with --python-exit-code 1 --python game/vehicles/scooter_art/build_scooter_station.py. To check actual Town entry, launch browser-preview/open-scooter-station.gd with its isolated APPDATA profile (a directory name containing Willowbrook-Scooter-Station-); use -- --probe for the local ride-out and return test or -- --capture for a rendered preview.

Normal Town uses this kit; the combined Vehicle Art launcher provides an isolated playtest.
