# Snowbell Rally

At Willowbrook Airfield, choose **Snowbell Island** on the flight board. The sightseeing flight is guided, even without a pilot license. After landing, follow the carpet through the checkered arch. The three lodges offer a practice lap, a garage and a trophy hall. You can also open each from the race gate. Walk back to the plane to return to the airfield.

## Race day

- **Quick race** runs three laps. **Island Cup** visits all four circuits, starting on the selected course. The top five earn 10, 7, 5, 3 and 1 points. Finishing order in the latest round breaks a tie. A timeout scores zero for that round. You can still earn a Cup medal with points from earlier races.
- Choose **Cozy** to learn, **Rally** to race for the best line or **Expert** for aggressive opponents. Coco targets gifts, Pepper drifts, Scout looks for slipstreams and Dot seeks ramps.
- **Practice lap** is one solo lap with no opponents. It cannot award trophies or parts.
- Switch on **Auto gas** for two-thumb steering and drifting. You can still time your launch during the countdown. On touch, release Gas after the start to reveal the Coast button. Hold Coast to slow down.
- In a family Cup, the host chooses the first course and difficulty. Each guest keeps their own solo difficulty setting. Racers stay together for all four rounds with seven seconds to check the standings between races. A finisher can follow another human driver and cheer while the others finish. Use the on-screen buttons, Left and E, or D-pad Right and X.
- The garage records the best laps from finished races. Earn Solar tires for three drift boosts in one race, a Phoenix wing for a sky spin, a Sunset trail for three shortcut entries and an Aurora body for a Cup podium. All parts are cosmetic. Browser players keep records, medals, unlocks, kart parts and settings on their account. Desktop players keep their local garage. They do not award Stars.

**Race solo** fills four seats with CPU drivers. For **Race with friends**, connect to the same server, visit the gate and join the grid before the first player starts. One lobby runs at a time. The five grid slots stay fixed during a race. The CPU takes over a departing player's kart. A late arrival can play solo or join the next race.

Choose a track at the gate or on the quick race results screen. The first player to join a multiplayer lobby sets the track for everyone. The choice stays in place if the host leaves before the start.

| Track | Lap | Look for |
| --- | ---: | --- |
| Snowbell Rally | 854 m | Drift on the icy millpond beneath the Snowbell Express |
| Kite Coast | 711 m | Launch through wind rings above the lagoon |
| Dino Canyon | 982 m | Dodge a rolling boulder under the fossil ribs |
| Nova City | 943 m | Climb the sky rail or draft through the neon tunnel |

| Action | Keyboard | Gamepad | Touch |
| --- | --- | --- | --- |
| Choose track | Left / right or A / D | Left stick or D-pad | Arrows beside the course map |
| Steer | A / D or arrows | Left stick or D-pad | Left / right arrows |
| Extra throttle | W or Up | RT or stick up | Gas |
| Brake | S or Down | LT or stick down | Release Gas for cruising speed |
| Move through menu choices | Up / down | D-pad up / down | Tap a button |
| Spin in the air | Tap Space | Tap A | Tap Spin |
| Charge a drift, then release | Space | A | Drift |
| Use a power early | E | X | Tap the yellow item button |
| Leave race | Esc | B | Exit |

The kart rolls automatically. Hold drift while steering and release when the meter turns mint. For a sky spin, release and press again after taking off. Stay right at the gold arrows for a shortcut. Aim for the gold bell or ring near the end. The left lane has steady boost pads. Press the throttle when the countdown shows **1** for a fast start. Follow another kart for a slipstream. Catch the glowing winged parcel to glide. Race three laps with shuffled events, gift rolls and pad positions. Race results are ephemeral and do not award account currency.

Aim for the middle at the start. The first kart to touch a red present or lightning cube gets a burst of speed and a random power. The box disappears for everyone until the next lap. The same racer never rolls the same power twice in a row. The countdown shows how long you have before it fires on its own. You get five seconds to time a trick and two seconds for the other powers.

| Power | What happens |
| --- | --- |
| Quack pack | Two toy ducks wobble and slow the next kart ahead for 1.1 seconds. If you move into the lead first, you get a dash. |
| Gum drop | Leave pink bubblegum on your line for six seconds. The first follower to touch it slows for 1.35 seconds. Steer around it or glide over it. |
| Disco wave | Slow rivals within 16 m for 0.9 seconds and make their karts dance. |
| Mini mix | Shrink the leading kart for 2.3 seconds. Its driver can still steer. |
| Jet magnet | Borrow the nearest unprotected rival's active boost. If nobody has one, get a short dash. |
| Shield | Shake off a slowdown and block tricks and rolling hazards for 5.5 seconds. |
| Comet | Get a long speed boost. |
| Glider | Soar above the road and dodge trouble. |

## Sound

Tap **Music** or **FX** at the gate or during a race. On a keyboard, use **M** for music and **F** for effects. With a controller, use the D-pad and confirm your choice at the gate. Snowbell saves both settings with your local garage. Family voice chat has its own controls.

Listen for snow crunch underfoot, the change in engine pitch when a boost kicks in, and the skid as you steer through a drift. The pond has a higher tire hiss. Kite Coast has waves and splashes, Dino Canyon has a roar at the shortcut, and Nova City has an electronic sweep. The crowd cheers at the line and after a successful sky spin.

## Implementation

The sounds in [audio](audio) play locally. Six ElevenLabs effects supply the motor, drift, snow, wind, crowd and ratchet. The menu click comes from the ratchet. The shield, shrink, magnet and scratch sounds mix the drift with original pitch sweeps. The bump and roar reuse two earlier Dino Island recordings. Surf, splashes and whooshes use the shared beach sounds. One engine, one tire loop and one ambient loop follow the local player. Six players share the short accents. Sound playback never requires a service connection or credits.

The island is its own map. The track, kart bodies and decorations use batched vertex colors. The existing Air Mail plane, town bell, player catalog and car pose supply the shared Willowbrook assets. The track uses a 1 m sampled centre line with lateral acceleration, banking and soft barriers.

Online play sends control bits and a shared seed. The browser server or native host owns the roster, countdown and ordered 20 Hz input stream. Each client runs three 60 Hz simulation steps per packet. An interrupted stream returns to the menu instead of predicting a different result. A Cup uses the same continuous stream through intermissions. A join command packs the starting course, Cup flag, CPU level and kit. Codes 0–3 still request a quick race. Once all human drivers finish, the simulation resolves remaining CPU positions immediately. Keep the server and Web export on matching revisions.

The Blender 5 source is in [art/snowbell/build.py](../../art/snowbell/build.py). From the project root, run `blender --background --factory-startup --python art/snowbell/build.py` to generate the vertex-painted festival.glb library and a working .blend beside the checkout. Reimport the library in Godot before export.

## Regression checks

Run these from the repository root with Godot 4.7.2 and Node 24. The browser test creates disposable profiles in a temporary directory.

```sh
godot --headless --fixed-fps 60 --script res://game/airfield/test_airfield.gd
godot --headless --fixed-fps 60 --script res://game/snowbell/test_rally.gd
node game/network/browser/test_snowbell.mjs
node game/network/browser/test-standalone-runtime.mjs
godot --headless --fixed-fps 60 --script res://game/snowbell/test_balance.gd -- --full
```

The full balance run compares four automated driving strategies over the same 12 seeds on each course. It checks for idle wins on Rally difficulty and compares the drift advantage, finish times and time within 12 metres of a rival. Omit `-- --full` for the two-seed smoke test.
