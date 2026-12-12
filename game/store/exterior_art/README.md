# Town Store exterior

Original Blender storefront with shiplap siding, ribbed roof, deep porch and a covered west-side parcel bay. Rebuild with `blender -b -P game/store/exterior_art/build_town_store.py`. Add `-- --save-blend` for an editable copy in the ignored art-source folder.

The exterior parcel shelf is visual wayfinding. The real pickup is still inside the same store entrance. The door anchor, return point, delivery station and Stars logic are unchanged.

The gable, freight bay and porch roofs have explicit collisions. When integrating into the Christmas flight branch, do not add generic roof bake collision to this building on top of the authored collision.

On Windows, run `& "$HOME\Open-Willowbrook-Town-Store.ps1"`. Add `-Aerial` for the alternate view or `-Probe` to test the original door and roof geometry.
