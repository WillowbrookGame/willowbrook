# Firefly Woods milestone log

See [the Woods guide](README.md) for controls, regeneration commands and test entry points.

## Ember Camp

- Rebuilt the hearth, added layered flames and sparks, and synthesized a crackling loop. Campers can choose colors, carry lanterns, roast and share treats, sing, rest and wake up independently.
- Added Maple, a rigged woodland fox. She can be startled by running, approaches quiet campers and prefers friends who have petted her. Her route uses 13 walkable edges around camp.
- The browser server coordinates the eight-minute sky cycle, fox, seating and activities. Native play has a solo version. The four original paddle indices and personal saves are unchanged. Completing that quest unlocks Ranger gold.

## Firefly Chorus

The first playtest gave automatic credit for reaching each swarm. The revision asks campers to repeat three increasingly long songs. A later playtest showed that an extra ending note confused players. The last matching note now submits each answer. A missed note leaves correct notes in place.

The group lights a shared sky show in discovery order. Each camper can finish at their own pace and replay a personal encore. All three pictures appear once per round.

## Wildlight Hide & Seek

- Three families of four new animals use their own shuffle bags. Four consecutive rounds from a fresh deal introduce the full cast. Players follow hoofprints, pawprints or feathers across the Woods. The compass and tracks route over the bridge.
- Slow movement encourages animals to peek. Running prompts them to hide. A camper's movements affect that camper's encounter. The group shares animal identities, locations, hiding sequences and discovery progress.
- Each animal darts between three hiding places. The player can replay the dash. A wrong guess prompts a stronger hint. Each camper's third find opens an interactive dance. The field guide records personal discoveries for the visit.
- Browser participants who finish early can start another round once the team has found all three. Other campers can finish the earlier round first. A reconnect within two minutes can restore a visit. Guest recovery needs the original in-memory return key and normal invite admission. No new account fields are required.

## Verification

- The native tests check all 48 destinations, 16 beds, Maple's routes, real movement over the bridge, all 12 animals, both activities, the original wheel and the return to Town.
- The browser service tests cover 10,000 routes, 1,000 song sets, 1,000 wildlife deals, all 42 hiding sequences, multiplayer credit, late joins and reconnects.
- Playtests used disposable accounts in Chrome with keyboard and emulated touch. Two campers completed the same search at different speeds and joined a rematch. A third joined through Camp. The browser font lacked diagonal arrows, so the HUD now draws a rotating compass.
- Physical touch devices, physical controllers and live voice remain unverified. Native gamepad checks used simulated input.

## Christmas integration review

- The shared map used height alone to route elevated outdoor interactions to flight controls. This hid the fourth paddle and prevented zipline boarding at the treehouse. Prompts and input now check for an installed flight controller before using the shortcut.
- The full paddle and zipline route passed with the change, along with Town launch and landing, Skyhill presence, valley free flight, indoor presence and touch controls. The Node tests also exercised the Willow Bank elevators, City Hall and a relocated standalone server.
- The native smoke workflow includes the original Woods route, camping and Wildlight checks. Browser smoke coverage includes the camping and wildlife service. The repository's smoke workflows target main, so the Christmas checks ran locally.
