# Editing the Reef

Open `game/scuba/reef_layout.tscn`. The group folders organize coral, the arch, reef walls, the wreck, and rocks. Move named fixture roots, not just their imported Model children. Collision on the arch, solid reef walls and cockpit moves with its fixture. The arch must have two supports and an open gap under its lintel.

Expand **Activities** to move the placement markers in the 3D viewport. Their marker gizmos are editor-only; the actual rings, bubbles, pickups and swimming fish appear when you run the reef.

- **DiverSpawn** sets the entry point.
- **MusicalRings** sets each ring's position and facing. Translate or rotate the whole marker and the hoop and its swim-through trigger follow it. Scene order defines the gold guide. Players can still pass rings in any order. Keep the opening hoop reachable by swimming straight ahead. Aim for less than 3 m of depth change between hoops so the gentle depth assist can follow the course.
- **BubbleGeysers** uses a base marker plus a `Top` child. Keep the base on the seabed and move `Top` vertically to set the end of the lift column. Keep the 2.15 m lift radius clear of the melody route.
- **TreasurePools** groups the candidate pickups by reef zone. Move a named candidate marker; the number chosen per zone and random selection still apply. Keep each candidate within its named zone and reachable.
- **WildlifeLanes** sets each species' swim-lane center. Leave room around that center for the fish to circle; the name identifies the species and its Photo Book entry.

Fish movement, swim controls, depth-based lighting, effects and the return trip remain runtime behavior. Before moving major landmarks, check that they do not block the swimming route or overlap a fish lane. Keep the sand surfaces aligned with the depth calculation in `reef_art.gd` unless you update and test both together.

After importing the project:

```sh
godot --headless --path . --script res://game/scuba/test_scuba_route.gd
godot --headless --path . --script res://game/scuba/test_scuba_editor_layout.gd
godot --headless --path . --script res://game/scuba/test_scuba_guidance.gd
godot --headless --path . --script res://game/scuba/test_scuba_departure.gd
godot --headless --path . --script res://game/scuba/test_scuba_mouse_look.gd
godot --headless --path . --script res://game/scuba/test_scuba_controller.gd
```

## Wreck mail recovery

The original plane now has one recoverable mailbag. **Find mail** shows a bearing from spawn. Within 3.1 m the same button attaches, releases, catches a drifting bag or helps a diver towing it. Use Q on a keyboard, B on a controller or tap the button. The existing Photo Book still uses B on a keyboard.

Swim toward the bubbles on the right of the cockpit. The lift balloon brings the diver and bag up together. The east geyser lifts faster. Steer against the stream of turquoise particles to guide the bag into the striped net. Holding Down overrides the balloon. A second diver reduces sideways drift and takes the lead if the first lets go. An unattended bag drifts for 2.5 seconds before settling. A successful delivery raises a stamp for the crew and resets after 12 seconds. This practice haul awards no Stars or saved items.

Keep the bag, vent and net in [the shared rules](../network/browser/reef_cargo.json) aligned with the east vent in the layout. The bag uses a bounded area of open water beside the cockpit. Recheck the cockpit and fan coral clearances in [cargo_round.gd](cargo_round.gd) and [the browser host](../network/browser/reef_cargo.mjs) when changing that area. The Godot session hosts LAN hauls even when its own player is elsewhere. Browser clients receive crew and cargo positions through the reef world snapshot. Use matching host and client builds.

After importing, run from the project root.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_cargo.gd
node game/network/browser/test_reef_cargo.mjs
```

For the two-client check, run the following commands in separate terminals with the same unused temporary file path and available loopback port.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_cargo_lan.gd -- host <invite-file> 24871
godot --headless --path . --script res://game/scuba/test_scuba_cargo_lan.gd -- guest <invite-file> 24871
```

## Reef art

Keep the sand aligned with the swim floor. The Coral Gate, cockpit and the deep swim-under shelf retain explicit scene collision. Reef scenery uses six palette-batched Blender meshes. The same generator builds the departure islands and a single mesh shared by all musical hoops. The water and seabed shaders add animated sunlight without extra lights or image textures. Rebuild the kit with `blender -b -P game/scuba/reef_kit/build_reef.py`, then import in Godot and run `test_reef_kit.gd`.
