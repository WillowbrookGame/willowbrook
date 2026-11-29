# Modular Town guard

This prototype derives from Kenney Mini Characters 2.0 **male-c** (CC0). No shared avatar file is changed. One skeleton with the same elbows, wrists, knees, and ankles as the skate rig retains the original Town idle and walk clips and animates the head, hair, hands, base layer and both outfit sets. The original baseball cap was removed so a hat belongs to an outfit rather than the face. The security cap swaps in a trimmed head mesh so hair cannot break through the crown. Hands and sleeves are trimmed along matching planes and retain the same skin weights at the cuffs. Switching the outfit hides the covered base mesh instead of drawing two overlapping bodies.

- `security`: navy uniform, cap, badge, nameplate, belt and radio.
- `casual`: rust sweatshirt with a pocket and denim.
- `base`: neutral underlying body for fitting future garments.

Run Godot from Town with `-- --guard-outfit=casual` for a local comparison. The default is security. Edit the Patrol markers in `game/town_security_guard.tscn` to change his stops across Town. He varies the approach between stops and pauses for a short greeting when approached. There are no job or quest rules. His movement and dialogue are local; they are not synchronized between clients.

Rebuild the GLB from the checkout root with Blender 5:

```sh
blender --background --factory-startup --python-exit-code 1 --python game/avatars/outfits/build_guard.py
```

The GLB shares the repository palette. In Godot, the outfit registry is in `dressable_guard.gd`. New sets must bind to the same skeleton and list only the meshes visible for that set. See [the character license](../../KENNEY-CHARACTER-LICENSE.txt).
