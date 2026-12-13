# Snowbell Rally

At Willowbrook Airfield, choose **Snowbell Island** on the flight board. The sightseeing flight is guided, even without a pilot license. After landing, follow the carpet through the checkered arch. Walk back to the plane to return to the airfield.

**Race solo** fills four seats with CPU drivers. For **Race with friends**, connect to the same server, visit the gate and join the grid before the first player starts. One lobby runs at a time. The five grid slots stay fixed during a race. The CPU takes over a departing player's kart. A late arrival can play solo or join the next race.

Choose a track in the garage or on the results screen. The first player to join a multiplayer lobby sets the track for everyone. The choice stays in place if the host leaves before the start.

| Track | Lap | Look for |
| --- | ---: | --- |
| Snowbell Rally | 854 m | Snowy cottages, gold bells and snowballs |
| Kite Coast | 711 m | Breezy ocean bridges, palm trees and beach balls |
| Dino Canyon | 982 m | Climbing switchbacks, dinosaurs and rolling boulders |
| Nova City | 943 m | Neon tunnels and a figure eight with an overpass |

| Action | Keyboard | Gamepad | Touch |
| --- | --- | --- | --- |
| Choose track | Left / right or A / D | Left stick or D-pad | Arrows beside the course map |
| Steer | A / D or arrows | Left stick or D-pad | Left / right arrows |
| Extra throttle | W or Up | RT or stick up | Gas |
| Brake | S or Down | LT or stick down | Release Gas for cruising speed |
| Charge a drift, then release | Space | A | Drift |
| Use a power early | E | X | Tap the yellow item button |
| Leave race | Esc | B | Exit |

The kart rolls automatically. Press the throttle when the countdown shows **1** for a fast start. Follow another kart for a slipstream. Catch the glowing winged parcel to glide. Race three laps with shuffled events, gift rolls and pad positions. Race results are ephemeral and do not award account currency.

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

## Implementation

The island is its own map. The track, kart bodies and decorations use batched vertex colors. The existing Air Mail plane, town bell, player catalog and car pose supply the shared Willowbrook assets. The track uses a 1 m sampled centre line with lateral acceleration, banking and soft barriers.

Online play sends control bits and a shared seed. The browser server or native host owns the roster, countdown and ordered 20 Hz input stream. Each client runs three 60 Hz simulation steps per packet. An interrupted stream returns to the menu instead of predicting a different result. Keep the server and Web export on matching revisions.

## Regression checks

Run these from the repository root with Godot 4.7.2 and Node 24. The browser test creates disposable profiles in a temporary directory.

```sh
godot --headless --fixed-fps 60 --script res://game/airfield/test_airfield.gd
godot --headless --fixed-fps 60 --script res://game/snowbell/test_rally.gd
node game/network/browser/test_snowbell.mjs
node game/network/browser/test-standalone-runtime.mjs
```
