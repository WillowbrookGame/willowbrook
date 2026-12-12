# Editing the Dive Shop

Open `game/scuba/shop_layout.tscn` in Godot. The room has about 12.1 × 9.7 meters of interior space. The shell, counter, empty racks and closed beach door are one vertex-colored mesh. Rebuild it with Blender.

```sh
blender -b -P game/scuba/shop_art/build_dive_shop.py
```

The equipment bench and Dive Master are authored scene nodes. The bench and wall hooks use the same fin and tank assets as the Reef divers. Move the bench to move its gear. The six hanging fins are under `RoomStructure/FinDisplay`.

Rebuild the equipment from the project root with Blender 5.3.

```sh
blender -b --factory-startup --python-exit-code 1 -P game/scuba/build_dive_gear.py
```

See [the dive rig notes](rigs/README.md) for the suits and attachment tests.

Keep the shell, collision, door prompt location and entry spawn aligned if the footprint moves. The Reef route, Dive Master dialogue, photo book and boat loading screen use the same interaction flow as before.

Run these tests after importing the project.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_route.gd
godot --headless --path . --script res://game/scuba/test_scuba_photos.gd
```
