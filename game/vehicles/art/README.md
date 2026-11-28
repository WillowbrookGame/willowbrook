# Willowbrook Town Car

Original Blender-authored starter hatchback with an open roof so the driver and
passenger remain visible in multiplayer. The same GLB is used in the Town
showroom and for the player's parked and driving starter car. Blue and Sporty
cars are unchanged. Only the wheels are animated; the existing car collider
and handling stay in `town_vehicles.gd`.

To regenerate the model from the repo root:

    blender --background --factory-startup --python-exit-code 1 --python game/vehicles/art/build_town_hatchback.py -- game/vehicles/art

The origin is at ground level and the front faces -Z in Godot. Preserve the
SteerFL/FR and SpinFL/FR/RL/RR nodes when replacing or re-exporting the art.
