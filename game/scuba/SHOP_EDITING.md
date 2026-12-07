# Editing the Dive Shop

Open `game/scuba/shop_layout.tscn` in Godot. The room has about 12.1 × 9.7 meters of interior space. The shell, counter, wall displays and closed beach door are one vertex-colored mesh. Rebuild it with Blender:

```sh
blender -b -P game/scuba/shop_art/build_dive_shop.py
```

The equipment bench and Dive Master are authored scene nodes. Small gear on the bench moves with it. Keep the shell, collision, door prompt location and entry spawn aligned if the footprint moves. The Reef route, Dive Master dialogue, photo book and boat loading screen use the same interaction flow as before.

After importing the project:

```sh
godot --headless --path . --script res://game/scuba/test_scuba_route.gd
godot --headless --path . --script res://game/scuba/test_scuba_photos.gd
```
