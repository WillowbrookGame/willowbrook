# Willowbrook scooter station art

The open-sided shelter and all three numbered docks are one low-poly Blender mesh with a shared vertex-color palette. The installer replaces the old scooter rack and parking plaque visuals only. The original pad, rails, rack collision, and vehicle placement logic are untouched.

To rebuild, run Blender in background mode with --python-exit-code 1 --python game/vehicles/scooter_art/build_scooter_station.py.

Normal Town uses this kit; the combined Vehicle Art launcher provides an isolated playtest. Use -Area Scooters to start at the docks and -Probe to verify the installation and original vehicle interactions.

## Willow Kick (rideable scooter)

Build with `blender --background --factory-startup --python-exit-code 1 --python game/vehicles/scooter_art/build_kick_scooter.py`.
`willow-kick.glb` has one two-material frame and two axle nodes sharing the same wheel mesh (2,280 triangles and four surfaces total). The vertex palette is imported in the same way as the cafe exterior. Only the paint slot changes by bay or shared scooter ID.

The body origin, feet at local y=.265, grip centers at (+/-.226,1.04,-.48) and collision stay in scooter-local metres. Wheels roll from rendered travel; teleported returns do not spin them. Authoritative steering, curb checks and prices are unchanged.
