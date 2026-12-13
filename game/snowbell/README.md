# Snowbell Rally

At Willowbrook Airfield, choose **Snowbell Island** on the flight board. The sightseeing flight is guided, even without a pilot license. After landing, follow the carpet through the checkered arch. Walk back to the plane to return to the airfield.

**Race solo** fills four seats with CPU drivers. For **Race with friends**, connect to the same server, visit the gate and join the grid before the first player starts. One lobby runs at a time. The five grid slots stay fixed during a race. The CPU takes over a departing player's kart. A late arrival can play solo or join the next race.

| Action | Keyboard | Gamepad | Touch |
| --- | --- | --- | --- |
| Steer | A / D or arrows | Left stick or D-pad | Left / right arrows |
| Extra throttle | W or Up | RT or stick up | Gas |
| Brake | S or Down | LT or stick down | Release Gas for cruising speed |
| Charge a drift, then release | Space | A | Drift |
| Use the gift | E | X | Gift |
| Leave race | Esc | B | Exit |

The kart rolls automatically. Press the throttle when the countdown shows **1** for a fast start. Follow another kart for a slipstream. Catch the glowing winged parcel to glide. Race three laps with shuffled events, gift rolls and pad positions. Race results are ephemeral and do not award account currency.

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
