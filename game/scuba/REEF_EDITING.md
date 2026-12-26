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

## Return boat

Move or rotate `Activities/ReturnBoat` as one fixture. Keep its origin at sea level (Y = 0). The launch, striped buoy and ladder sway together. The solid steps and boarding marker stay fixed. Keep the approach from the first ring clear. The boat uses the same launch as the outward crossing. Rebuild its ladder, buoy and the low beds around the waterline with `blender -b -P game/scuba/reef_kit/build_reef.py -- --boat-only`.

R shows the sonar bearing home. In the caverns, follow Exit to clear the shelf. Hold Space to surface, or Shift to dive again. By the stern ladder, E or controller X offers the ride. Use Enter or A to board, Esc or B to keep swimming. On touch, tap **Board boat** and choose either option. **Dock now** skips the return voyage. The Dive Shop shortcut still works anywhere.

After importing, run `godot --headless --path . --script res://game/scuba/test_scuba_return_boat.gd --fixed-fps 60` to check the swim from the wreck, surfacing, boarding, canceling and the full crossing. Run `test_scuba_presence.gd` as a host and guest with the same arguments as the cargo test below to check that one diver can return while a friend stays at the reef.

## Rescue Pebble

Swim to the green turtle on the right of the first musical ring. Press **E**, controller **X** or **Help Pebble** within 2.55 m. Follow the glint on the orange line to the striped float. Untie the float, the middle knot and the loop by the rear flipper, in that order. The cleared cord disappears. Sonar points to the current objective.

Swim toward Shell Cove with Pebble. If you get ahead, return to the turtle and continue together. Reaching the shells alone leaves the escort open. After arriving together, look for a greeting near the first ring on your next dive.

Each diver saves their own meeting, knots and arrival. Leaving during the escort resumes at the freed turtle on the next dive. Shared mail and personal photos stay separate. The rescue awards no Stars. The [route](../network/browser/reef_turtle.json) supplies interaction positions to both Godot and the browser server. Deploy matching builds. Keep the curved escort lane clear of the first ring and the return boat.

Run these checks from the imported project. The first drives the real swim and input paths with a temporary profile. The account test uses two disposable players and restarts a local server.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_turtle.gd --fixed-fps 60
godot --headless --path . --script res://game/network/browser/test_reef_photo_packets.gd
node game/network/browser/test_preview_accounts.mjs game/network/browser/standalone-runtime
```

## Wreck mail recovery

See [the six-phase underwater world plan](UNDERWATER_WORLD.md) for the regions and milestones.

**Find mail** shows the next parcel. Swim within 3.1 m and use Q, controller B or the touch action to attach, release, catch a drifting parcel or help a friend. Keyboard B still opens the Photo Book. A second diver reduces drift and takes over if the first lets go. Use P or tap **Ping** in multiplayer to mark your current location for six seconds.

1. **Cockpit mailbag** — Aim for the bubble column east of the plane. Steer against the turquoise streaks and guide the balloon into the striped net. Holding Down overrides the balloon.
2. **Wing case** — Tow the trunk along the sand to the bubbles at the western overhang. Wait for its balloon to inflate and steer for the net. The bladder stays filled if you lose the line.
3. **Map tube** — Follow the envelopes down into Shipwreck Bay. The tube sits off the mail boat's port side. Ride a lull in the six-second current cycle or use the calm western side of the lane. The postcard points through the crystal arch and back under the shelf. Both entrances are always open.

Each catch shows a stamp for 4.5 seconds. After the last stamp, return to the final net and choose **Replay** to start over. This shared prototype awards no Stars or saved items. The Dive Shop exit stays available throughout the trip.

Keep [the shared rules](../network/browser/reef_cargo.json) aligned with the vents, nets and seabed. Recheck the clear lanes in [cargo_round.gd](cargo_round.gd) and [the browser host](../network/browser/reef_cargo.mjs) after moving rocks. The Godot session hosts LAN hauls even when its own player is elsewhere. Browser clients receive crew and cargo positions through the reef world snapshot. Use matching host and client builds.

After importing, run from the project root.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_cargo.gd
godot --headless --path . --script res://game/scuba/test_scuba_expedition.gd --fixed-fps 60
node game/network/browser/test_reef_cargo.mjs
```

For the two-client check, run the following commands in separate terminals with the same unused temporary file path and available loopback port.

```sh
godot --headless --path . --script res://game/scuba/test_scuba_cargo_lan.gd -- host <invite-file> 24871
godot --headless --path . --script res://game/scuba/test_scuba_cargo_lan.gd -- guest <invite-file> 24871
```

## Reef art

Keep the sand aligned with the swim floor. The Coral Gate, cockpit and the deep swim-under shelf retain explicit scene collision. The new cavern shell, bay rocks and mail boat supply their own triangle collision for both camera and diver. Keep the cave exits clear of rock and plant batches. Three colored lights mark the bends. Rebuild just the expanded terrain with `blender -b -P game/scuba/reef_kit/build_reef.py -- --bay-only`. The same generator builds the departure islands and a single mesh shared by all musical hoops. The water and seabed shaders add animated sunlight without extra lights or image textures. Rebuild the kit with `blender -b -P game/scuba/reef_kit/build_reef.py`, then import in Godot and run `test_reef_kit.gd`.
