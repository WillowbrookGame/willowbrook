# Town road art

Town mounts a render-only refresh of all 67 road tiles, retaining the Bank block art. Six Blender chunks and the separately toggled Neighborhood Lane approach use one shared vertex palette and no textures; together with the Bank block they use 16 surfaces. The original Road_* nodes still provide collision and curb-grind geometry. If the authored grid no longer matches, Town leaves the original visuals on until the art is regenerated.

Run Blender with --background --python build_town_road_art.py to regenerate. The comparison launcher can show classic roads or verify the default Town art, unchanged ground contacts and rails, and the render budget.
