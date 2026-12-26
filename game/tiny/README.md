# The Incredible Shrinking Adventure

Enter the Moonwater Bug Museum from Town. The Shrinking Machine is on your right, beside the guest book. Collect five repair parts and bring them to the machine in Flowerpot Village. Completing the repair unlocks Shrink in the Town backpack. You can always leave through the map.

| Area | How to play |
| --- | --- |
| Garden Kingdom | Dash through the two wax seals with Dot. Leap through the high hoop on Pip. Fly low then high with Skipper. Board the leaf and swing left and right for at least three of five fireflies from both sides to reach the sun lens. |
| Ant City | Dodge the marching patrols while collecting three sugar cubes for the queen. A collision can cost you a cube. Claim the brass cog. |
| Kitchen Chaos | Dodge rolling berries, climb the pancakes and bounce off the jelly. Steer the cap through four of five hoops and race the vacuum to the copper coil. |
| Bedroom Wilderness | Drive through four gates before the 8.75-second spring runs down. Dodge swinging yarn on the books and steer against the wind to land your handkerchief on the rug. |
| Under the Floorboards | Lure Nocturne over a button. When the target turns red, sprint out of the circle so she hits the button. Light all three in any order to unlock the glow crystal. The buttons stay lit through retries. |
| Flowerpot Village | Bring matchsticks, a leaf, a bottle cap and a button to Build. Return to repaint the house. Ring the bell to invite other tiny players. |

| Action | Keyboard | Controller | Touch |
| --- | --- | --- | --- |
| Move | WASD | Left stick | Thumbstick |
| Jump or ride ability | Space | A | Orange button |
| Interact | E | X | Context button |
| Map | Tab or Esc | B | Map |
| Checkpoint | R | Y | Retry |
| Use unlocked ray in the Town backpack | X | X | Shrink |

Hold jump to keep hopping or to fly with Skipper. The map lets you change areas in any order. Map travel resets the current area's puzzles. Saved parts, supplies, animal friendships, paint and house upgrades stay with the profile.

## Time trials

Each trail has a gold time shown on the map. Start the clock by moving or mounting up. Stumbles and retries add three seconds. Finish within 1.6 times the gold target for silver, or finish at your own pace for bronze. After collecting a part, choose Replay on the map to improve your time. A trail with no hits or retries hatches a glowbug. Get all five fireflies in the garden or all five hoops in the kitchen and bedroom for those trails. The five companions follow you and circle you in Flowerpot Village. Best times and the flock last for the current adventure session.

## Family play

Tiny players can see one another in the same area. Village plots show the homes of connected tiny players. Walking near the Town garden around (20, 47) can make you appear as a giant to a player in Garden Kingdom. The browser server and web client need to come from the same revision. The server reads the shared trail.json at startup.

Voice uses Willowbrook's existing browser family room across areas. Access comes from the host and account settings. Join Voice is optional. See [the family voice setup](../../browser-preview/FAMILY-VOICE.md) for the verified SDK, relay and testing steps. The native game uses local profiles and has no voice client.

## Art and performance

The scene loads one area at a time. Repeated meshes use MultiMesh batches. Garden plants are grouped by depth so the far end of the trail never culls the entrance. Lite mode targets 1.05 million 3D pixels and draws up to three nearby friends. Shadows and cave lights use textured or shaded geometry. A tapered cutaway opens on the sightline to the rider.

The insects have articulated legs, antennae, faces and wings. The vertex shader uses the mesh's UV coordinates to pose the parts together in one draw per bug.

Open [Tiny Workshop.blend](../../art/tiny/Tiny%20Workshop.blend) to inspect the models. Godot loads `game/tiny/craft.glb`. The [Blender script](../../art/tiny/bake.py) regenerates both files, so save any hand edits separately before running it. Run from the project root with Blender 5.3 and Godot 4.7.2.

```sh
blender -b -t 4 -P art/tiny/bake.py
godot --headless --import
```

## Checks

The route and door tests use in-memory profiles. The visibility test needs a real graphics context. It compares the avatar silhouette with the scenery hidden and visible, allowing for the rider's legs inside the car and partial cover. The server test uses disposable accounts.

```sh
godot --headless --fixed-fps 60 --script res://game/tiny/test_trail.gd
godot --headless --fixed-fps 60 --script res://game/tiny/test_door.gd
godot --windowed --resolution 960x540 --fixed-fps 60 --script res://game/tiny/test_clearance.gd
node game/network/browser/test_tiny.mjs
node game/network/browser/test_family_voice.mjs
node game/network/browser/test_family_desk_voice.mjs
```
