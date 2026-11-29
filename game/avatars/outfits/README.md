# Modular Town guard

This prototype derives from Kenney Mini Characters 2.0 **male-c** (CC0). No shared avatar file is changed. One skeleton and its original idle and walk clips animate the head, hair, hands, base layer and both outfit sets. The original baseball cap was removed so a hat belongs to an outfit rather than the face. Switching the outfit hides the covered base mesh instead of drawing two overlapping bodies.

- `security`: navy uniform, cap, badge, nameplate, belt and radio.
- `casual`: rust sweatshirt with a pocket and denim.
- `base`: neutral underlying body for fitting future garments.

Run Godot from Town with `-- --guard-outfit=casual` for a local comparison. The default is security. Edit the waypoint markers in `game/town_security_guard.tscn` to change his Village Green loop. This NPC has no job, dialogue, or quest rules yet. His movement is local; it isn't synchronized between clients.

Rebuild the GLB from the checkout root with Blender 5:

```sh
blender --background --factory-startup --python-exit-code 1 --python game/avatars/outfits/build_guard.py
```

The GLB shares the repository palette. In Godot, the outfit registry is in `dressable_guard.gd`. New sets must bind to the same skeleton and list only the meshes visible for that set. See [the character license](../../KENNEY-CHARACTER-LICENSE.txt).
