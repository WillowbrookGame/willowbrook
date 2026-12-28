# Willowbrook Air Mail

The striped gate on the north side of Town, between the bank and the vet, goes to a separate outdoor map. Turn left at the last musical arch when walking toward the arcade. The matching gate behind the plane goes back to Town.

## Connected route on the prototype branch

For an isolated Web preview, append `?town-stream=1&woods-full=1&ferry-stream=1&lazy-scene=1&airfield-stream=1`. The last flag enables the northern walk. Without it the original gate and Town depot remain available.

Walk through the striped gate between the Bank and Vet. Follow the cherry trees to the Air Mail hangar. The Dash truck is on the left. Choosing **Air Mail Dash** starts the existing minigame. Its exit returns you to the truck. Follow the Town sign to walk home.

The link prepares the controller with Town, stages models as the player approaches, and releases the field beyond 42 m from the Town gate on the way back. The extra evergreens and the lane stay visible from Town. The model list in `link.gd` stages expensive scene dependencies, so check initial frame timings after changing the airfield art. This is scene streaming within the existing Web package.

Town owns the player, camera and controls. Network poses and flight waypoints stay relative to the field. Takeoff temporarily moves the flight volume above Town to keep the original course clear. The server still checks and records the next stamp. The Dash wallet and replay protocol are unchanged. Use disposable accounts for testing.

Run the connected walk, failure, flight and return checks with an in-memory test profile.

```sh
godot --headless --path . --fixed-fps 60 --script res://game/airfield/test_link.gd -- --town-stream --woods-full --ferry-stream --airfield-stream
```

### Town startup follow-up · 27 December 2026

The current startup time is acceptable for the connected prototype. Revisit it in a later performance pass. Preparing the Airfield controller with Town helped remove a 267 ms hitch on approach. Across five Lenovo round trips on `132eb9c`, the longest frame during the ten walks was 78 ms. Preserve that smooth crossing when tuning startup.

Navigation to playable Town, including test sign-in, on a Lenovo TB361FU with one Chrome tab over the same wireless ADB connection. Each column records one fresh origin and one reopen.

| Launch | Dive Shop `b4ae38d` | Airfield `132eb9c` | Difference |
| --- | ---: | ---: | ---: |
| Fresh origin | 19.042 s | 20.831 s | +1.789 s |
| Reopen | 8.515 s | 9.238 s | +0.723 s |

The pack finished 1.584 s later on the fresh launch. After both the engine and pack finished, the time to controls grew by 0.204 s fresh and 0.761 s on reopen. Other starts varied, so this pair cannot establish the cause. Alternate builds over several starts and measure request timing, controller preparation and the first evergreen draw separately. Then repeat the gate walk in both directions.

## Play

Use the usual walking, jumping and camera controls. Interact with the plane to see four tickets. You can also change the plane's paint at the cans, look out from the tower, or collect five lost letters on foot. The letters or a pilot license unlock rainbow trails. Paint, letters and the twelve-star free flight badge last for the current play session.

1. Beacon Bay guides turns and altitude when you let go. The copilot can take over the entire run.
2. On Blossom Mill, steer to the envelope and back to the flag. The plane helps with height when you release the vertical controls.
3. On Frost Peak, push up to launch. Fly to the envelope, turn back after the parcel close-up, and descend to a height of 10 or lower at the runway flag. The plane rolls to a stop for you.

Each round trip earns one stamp in order. Replaying a course or ending a run early never skips a lesson. The solo stamp earns your pilot license, unlocks Free flight and puts you in full control on every replay. The game still keeps you within the map and clear of tall landmarks. There is no deadline, required star score or crash penalty.

| Action | Keyboard and mouse | Gamepad | Touch |
| --- | --- | --- | --- |
| Interact or call the first lesson's copilot | E or click the action | X | Tap the action |
| Pick and launch | A/D or arrows, then E, or click a ticket | Left stick or D-pad, then X or A | Tap a ticket |
| Leave the board | Esc | B | Close button |
| Turn and change altitude | A/D turn, W/S climb and dive | Left stick | Left stick |
| Look around | Right-click or C for mouse look | Right stick | Right stick |
| Roll and boost | Space or left click | A or right trigger | Roll |
| End run or land in free flight | R | B | End run or Land now |

The parcel opens a parachute automatically. In free flight you can explore as long as you like or chase all twelve stars. V switches between the chase and forward views while cruising.

The local profile or signed-in browser account stores the number of completed courses. The third pass is the license. Future departures can preload `res://game/airfield/pilot_license.gd` and call `PilotLicense.licensed(self)` on a map with a loaded profile. A failed save can be retried at the plane. The flight simulation runs on the client and the server accepts only the next course in order at the airfield. No currency changes.

## Edit and test

Open `game/airfield/airfield.tscn` in Godot 4.7.2. The field contains the runway, spawn, plane, paint bench, tower and exit. Move an island parent with its landmark, recipient, target and Drop marker together. The three island nodes correspond in order to the first three tickets. The flight paths use the markers, with an automatic final approach along the Z axis. Keep the landing strip centered at the origin. The direction sign and the AirMail stop are in `game/town.tscn`. The stop's Board and Return markers travel with it.

The Blender builder, vertex-colour models, procedural sounds, water shader and ticket illustrations are original to Willowbrook. The builder adapts the Town Jubilee mesh helpers. Each model uses one opaque material. Regenerate the models from the project root with the command below. Keep the .import files so the common palette import script enables vertex colours. The bell is shared with Town's musical street. The engine hum uses a short loop synthesized in game.

```sh
blender --background --factory-startup --python game/airfield/build_airfield.py
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 --script res://game/airfield/test_airfield.gd
godot --path . --resolution 640x360 --fixed-fps 60 --script res://game/airfield/test_airfield.gd
node game/network/browser/test-standalone-runtime.mjs
node game/network/browser/test_preview_accounts.mjs ./game/network/browser/standalone-runtime
```

The rendered test also taps the drawn ticket. For device testing, enter from Town, finish a run, launch again, and try steering while rolling with a second finger. Check focus loss, early return and the exit to Town. Flight uses the existing public pose limits. High-altitude visitors appear as planes with a shared green livery. The mail run and stars are local to each pilot.
