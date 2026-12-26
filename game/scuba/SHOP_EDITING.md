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

## Reef aquarium

Move `ReefAquarium` in `shop_layout.tscn` to move its collision and interaction area. Local +Z faces the glass. The cabinet, coral and salvage meshes are assembled in `aquarium_art.gd`. The room and close-up share the same tank script, fish models and swim animations. The separate inspection camera keeps the view clear of players. [Photo missions](REEF_EDITING.md#photo-missions) control the collection for each diver.

## Coral Kingdom display

The physical `ReefPrizeCase` in `shop_layout.tscn` owns its collision and interaction area. Move or rotate the case to move both. Its front faces local +Z. The wooden bench is baked into the shop mesh and its collision lives under `WaitingBench`.

Rebuild the cabinet and the four separate trophy models with Blender 5.3.

```sh
blender -b --factory-startup --python-exit-code 1 -P game/scuba/shop_art/build_reef_prizes.py
```

Keep the mesh names `Enamel`, `Medal` and `Glints` intact. The shop applies the vertex colors, medal tier and glass highlights at runtime. Prize order follows the four counters in `coral_prizes.wins`. A zero leaves a stand empty. The next four wins give Bronze, Silver, Gold and Pearl. Further wins increase the count.

Both the shop and the close-up use `prize_case.tscn`. The inspection viewport can show a visitor's prizes without changing the display in the room. Only players in the Dive Shop receive other online players' four counts in the roster. Browser counts come from the server. LAN counts come from each player's local profile. Viewing another case never writes progress or pays Stars.

See [the dive rig notes](rigs/README.md) for the suits and attachment tests.

Keep the shell, collision, door prompt location and entry spawn aligned if the footprint moves. The Reef route, Dive Master dialogue, photo book and boat loading screen use the same interaction flow as before.

Run these tests after importing the project.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_route.gd
godot --headless --path . --script res://game/scuba/test_scuba_photos.gd
godot --headless --path . --script res://game/scuba/test_scuba_prizes.gd
```
