# Modular Town guard

Sam uses the [Town cast](../neighbors/README.md) builder and the same walking skeleton as the six players. His hands stay visible while the uniform, head, and hair layers switch on a single rig. This lets his walk and idle animations continue uninterrupted through an outfit change.

- **Security** includes a navy uniform, peaked cap, badge, nameplate, belt and radio.
- **Casual** pairs a rust sweatshirt and front pocket with denim.
- **Base** provides a neutral shirt and trousers for fitting future garments.

Run Town with `-- --guard-outfit=casual` for a local comparison. Security is the default. His patrol markers live in `game/town_security_guard.tscn`. Run the patrol test after moving them.

```sh
blender --background --factory-startup --python-exit-code 1 --python game/avatars/outfits/build_guard.py
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . --script res://game/test_town_security_guard.gd
```

Register new sets in `dressable_guard.gd` with only the meshes visible in that outfit. See the [character license](../Kenney-Mini-Characters-LICENSE.txt).
