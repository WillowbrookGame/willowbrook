# Air Mail Dash

In the [connected Airfield preview](../airfield/README.md), walk through the striped gate between the Bank and Vet and follow the lane. The postal garage is left of the Air Mail hangar. Leaving Dash brings you back to the garage. With the preview disabled, find the garage just east of the Airfield gate in Town. Look for the blue van under the winged envelope. Stand on its chequered line and choose **Air Mail Dash**. The route uses your current outfit. If you have an active companion, it runs beside you. No flight licence or starting Stars are required.

## First delivery

Collect yellow envelopes, jump over red arrows and slide beneath blue arrows. Switch lanes to miss vans and carts. A mint ramp leads onto the long blue truck. Pick up a winged parcel, then steer through the striped mail gate. The parcel and gate are in different lanes. An arrow trail of letters suggests a way through each row.

| Action | Touch | Keyboard | Gamepad |
|---|---|---|---|
| Change lanes | Swipe or tap left or right | Left / Right or A / D | Stick or D-pad |
| Jump | Swipe up or tap up | Space, Up or W | A or up |
| Slide or land quickly | Swipe down or tap down | Down or S | B or down |
| Protect yourself | Double tap the road or press Board | B or Shift | X |
| Pause or resume | Pause or Keep running | P or Escape | Start |
| Start or retry | Start running or Run again | Enter or Space | A |
| Choose a route | Tap the blue route button | Tab | Y |
| View stamps | Stamp book | C | Touch or mouse |
| Return to Town | Town at the depot, or pause first | Q at the depot or while paused | Back at the depot or while paused |

A board lasts ten seconds or one impact. Each delivery replenishes a charge, up to two. One balloon rescue is available per run. A collision or a missed package breaks the clean streak. Five consecutive deliveries give eight seconds of Express protection and automatic letter collection. Magnets, spring boots, jetpacks, double points and rocket carts last six seconds each.

Every two gates the route enters another district. Town Square, Willowbrook Farm, Firefly Woods, Shell Beach, Airfield, Snowbell, Balloon Festival and Starlight repeat with new obstacles. The scenery loops every 3,072 metres. Each solo run uses a fresh seed for the obstacle layouts and letter paths after the opening lesson. The course speeds up from 9.6 to about 17 metres per second. Only ten rows are retained at once.

## District routes

Follow the envelopes for the regular route. After a few practice barriers, the gold pulse on the touch controls shows when to act. The opening hints fade once you clear each obstacle.

| District | What to look for |
|---|---|
| Town Square | Head for the green garage shutter and watch the crossing van. |
| Willowbrook Farm | Weave between tractors and jump the hay bales. |
| Firefly Woods | Jump logs and slide under branches to collect glowing rings worth 150 points each. |
| Shell Beach | Take the middle ramp to the high pier for a 150-point ring or stay on the boardwalk. |
| Airfield | Weave around baggage carts and jump the suitcases beneath the passing Courier. |
| Snowbell | Slide across the ice under consecutive barriers. Watch for rolling snowballs. |
| Balloon Festival | Catch the striped balloon and steer through sky rings worth 150 points each. |
| Starlight | Use longer, higher jumps to clear meteors and dodge incoming comets. |

## Golden deliveries

After the opening delivery, one route in each group of four offers a golden fork. Get the parcel first. Follow the ordinary envelopes to deliver as usual, or follow the gold stripes and collect three seals in order. Jump, slide, then jump. Take the parcel through the gold gate to bank **1,000 bonus points and 12 letters**. A miss breaks the seal sequence. You can still deliver the parcel. A shield can save you from an obstacle, but each seal requires the right move.

The bonus counts towards score and board colours. A golden delivery counts as one delivery for stamps and team totals. It pays no extra Stars.

## Family play

Choose a mode before starting. Family activities use the same weekly course on your own host. The three longest distances appear in the weekly records. The week changes on Monday at midnight UTC.

* **Endless run** gives you a fresh course.
* **Family race** opens an eight-second starting window for up to four runners. Join together. The highest score at the third gate wins. Equal leaders share the win. Everyone’s score freezes for the race as they cross the third gate, even if they miss that delivery. The route continues after the race. Other runners appear as named mail carts and cannot block you.
* **Weekly ghost** shows the best recorded lane path on the household course. Start the first record if there is no ghost yet. The recording is limited to 1,200 row crossings.
* **Team delivery** lets up to four players pool ten deliveries in an outing. Friends can join mid-run. The outing ends when the last player leaves.

## Stars and letters

On a browser account, the server awards each daily stamp once. The second challenge rotates between two deliveries, two clean deliveries, and two deliveries with 32 letters. A challenge must be met within a single run. The daily card changes at 00:00 UTC. A run spanning midnight can still earn lifetime stamps. Start another run for the new daily card.

| Daily stamp | Stars | Lifetime stamp | Stars |
|---|---:|---|---:|
| First delivery | 3 | Reach 1 km | 5 |
| Rotating challenge | 5 | Reach 5 km | 10 |
| Four deliveries | 7 | Reach 10 km | 20 |
| Six deliveries | 10 | Ten clean deliveries | 15 |
| | | Reach all eight districts | 20 |
| | | Complete 100 career deliveries | 50 |

The daily maximum is **25 Stars**, plus **120 lifetime Stars** across the six achievements. The same card is shared across modes. Score multipliers, team results and race placements award no extra Stars. The opening letters are banked once you jump or slide past a barrier or dodge the first van. Saved letters unlock three board colours at 75, 250 and 600. Native practice keeps session records and awards no account currency.

## Implementation and tests

The Godot simulation in `route.gd` and host replay in `../network/browser/mail_dash.mjs` run at 60 ticks per second. The server selects the route, binds it to the current connection, verifies contiguous input ranges against its clock and computes contacts and receipts. Account data and Stars are saved together. Reconnecting requires a new run. A disconnect can lose the unfinished stretch since the last save. The replay can validate a sequence of moves, but cannot distinguish a human from automation producing legal moves.

Move inputs at the pause boundary stay queued until play resumes. All pickups and obstacles use the occupied lane, with the crossing at the fourth tick of a seven-tick turn. Distance stamps use the same partial-row metres as the saved record.

Truck contact uses the leading edge of each imported model and the runner or board's forward reach. The server replays the same centimetre comparisons, lane changes and relative cart speed. The route test compares the bumper and rear door offsets with the meshes and checks the final rendered position. If the models change, update the matching dimensions in both simulations.

Ship the server and client from the same revision. No new service or port is needed. From the repository root, run these checks with Node and Godot 4.7.2.

```sh
node game/network/browser/test_mail_dash.mjs
node game/network/browser/test_dash_wallet.mjs
godot --headless --fixed-fps 60 --path . --script res://game/mail_dash/test_route.gd
```

## Art and animation

Run `blender --background --factory-startup --python-exit-code 1 --python art/mail_dash/build.py` from the repository root, then reimport with Godot. The generator also saves an editable `Air Mail Dash.blend` one level above the repository.

* Town loads `postal_stop.glb` on its own. The chequered strip is aligned to the interaction marker in `depot.tscn`. Keep the marquee text and parcel collision shapes aligned with this mesh.
* `post.glb` holds the route props. A shared vertex palette includes occlusion baked in Blender. `porcelain.gdshader` lights the props and keeps pickups bright at night.
* `paving.png` is a linear 12 by 24 metre repeating mask. Red stores stone, green stores timber, and blue stores canopy shadows. Keep mipmaps enabled for the lane ahead.
* The runner uses Willowbrook’s walking and skating rigs, outfit, companion and jetpack. The skatepark rider places both feet on the selected mail board. The Airfield courier model faces local positive Z, so the propeller follows the tangent of its banked flight path. The route test checks both feet and samples the flight heading through a full circuit.
