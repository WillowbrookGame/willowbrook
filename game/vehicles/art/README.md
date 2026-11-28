# Willowbrook Town cars

The starter is a closed-roof hatchback with see-through windows. The first
upgrade is an open-top convertible. Each uses one model for parked and driving
states, with independent wheel pivots. The top-tier Sporty Car is a striped roadster. Car
prices, tier IDs, collision and driving rules are unchanged.

Rebuild the three original models from the repo root with Blender:

    blender --background --factory-startup --python-exit-code 1 --python game/vehicles/art/build_town_hatchback.py -- game/vehicles/art hatchback
    blender --background --factory-startup --python-exit-code 1 --python game/vehicles/art/build_town_hatchback.py -- game/vehicles/art convertible
    blender --background --factory-startup --python-exit-code 1 --python game/vehicles/art/build_town_hatchback.py -- game/vehicles/art sporty

The origin is at ground level and the front faces -Z in Godot. Preserve the
SteerFL/FR and SpinFL/FR/RL/RR nodes when replacing or re-exporting the art.
