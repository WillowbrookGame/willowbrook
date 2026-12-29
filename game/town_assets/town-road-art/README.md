# Town road art

Town mounts a render-only refresh of all 67 road tiles, retaining the Bank block art. Six Blender chunks and the separately toggled Neighborhood Lane approach use one shared vertex palette and no textures; together with the Bank block they use 16 surfaces. The original Road_* nodes still provide collision and curb-grind geometry. If the authored grid no longer matches, Town leaves the original visuals on until the art is regenerated.

Run Blender with --background --python build_town_road_art.py to regenerate. The comparison launcher can show classic roads or verify the default Town art, unchanged ground contacts and rails, and the render budget.

## Cedar Grove

Run Blender from this folder with `blender --background --python build_town_road_art.py -- --cedar` to rebuild only `cedar-road-art.glb`. The default command still builds Town. The Cedar variant uses the same street grid, palette and markings, plus a curved walk around the 8.4 m turnaround. It replaces visual surfaces only, leaving the eight lots, ground and collision in place.

The block origin is (-120, 0, -12). The Approach mesh includes the arch junction at local x = 48 and stays visible when the block streams out. ParkStreet joins it at local x = 6. Check both directions under the arch, the driveway flares and front paths, then walk away and return. The separate neighborhood scene retains its original roads.
