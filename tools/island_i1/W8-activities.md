# W8 · Activity boundaries and return paths

The current decision is to keep all minigames in their existing modes. Spectators and changes to course geography belong to later work. Only one full player view should run at a time. A mirror, inventory image or open door may render a small separate view.

## W0 inventory disposition

| Area | Current path and exit check |
| --- | --- |
| Town, Green, residential streets, Airfield, Woods | Keep the W6 shared outdoor camera. Cross the region boundary on foot. The W6 mainland and Academy routes covered the walk back, pets and peers. |
| Ferry and island | Keep the W4 on-demand crossing and integrated beach. The W4 return through the pier to Town passed. |
| Charters, platform, swimming, ports | Keep the existing shared route. Crew, position and dock availability come from the server. No activity marker may put someone aboard a moving boat. W4 checked the ladder, reboarding and boat return. |
| Reef and missions | Keep the W3 shared swim, wildlife and underwater missions. Gear, dive credit and mission rewards stay server-owned. Keep the original shop and standalone Reef fallback until approved separately. |
| Snowbell, Lantern Key, guided and manual flight | Use W4–W5 landings and server-confirmed handoffs. The Air Mail return must activate the Airfield before applying its walking position. |
| Shops, cabins and homes | Keep W7 doors and their permission checks. Shut down the view on closure. Recheck access after disconnect. A private interior is never a walking return marker. |
| Standalone activities and previews | Use the rules below. Do not retain a second Town or duplicate the account when changing scenes. |

## Scene swaps and loading screens

In shared Town the four fixed entrances below capture an on-foot position, view direction, shoulder and first-person choice. The pose is temporary and consumed once. The matching return marker and region must still be valid and near the original pose. Otherwise keep the normal safe arrival. No activity or reward data is stored in the pose. Account reset clears it. No local progress files are added.

| Activity | Loading screen and exit |
| --- | --- |
| Balloon Climb | Keep the takeoff sequence, stage selection and server checkpoints. Ordinary exit uses the Town travel cover and returns to the basket. A skydive deliberately starts a flight over Town and ignores the basket pose. |
| Air Mail Dash | Keep the plane cover at the depot and on return to the Airfield. Restore the route, collision and network zone first. Legacy Town depot uses the Town cover on return. |
| Paintball | Keep the Town lobby and separate practice or match arena. Use the paintball cover on entry and Town cover on departure. A reconnect without a valid departure uses the normal Town doorway. Match and reward rules stay server-owned. |
| Skate Park | Keep the arch and separate skating scene with its skate cover. Exit through the arch or Riley's menu using the Town cover. Board progress survives the swap. |

The browser sign-in form is HTML and can appear during initial engine startup. The current launch still prepares Town for play. Opening an account menu does not create another Town. Character selection and clothing use existing controls and visible-only previews. Town startup, account changes and explicit legacy travel can still show preparation screens. The connected route keeps the original fallback covers for the ferry, ordinary rooms, neighborhood, Woods, Wildwater lodge, Museum, Airfield, Skyhill, Academy, Snowbell and standalone Reef travel. They are recovery or opt-out paths, not new destinations.

## Dedicated modes and overlays

| Activity | Lifetime and exit evidence |
| --- | --- |
| Wildwater | The raft menu borrows the root camera, hides Town and restores the original lens and HUD at the dock. The full Woods test covers both cabin menus, rescue launch and exit. |
| Snowbell Rally | Retain dedicated race controls, kart and results. Leave restores walking at the airport. The rally test covers quit, results, practice and all courses. |
| Skyhill, Jetpack Academy and air lessons | Keep the W6 shared scenery, existing lesson controls, resets, abort and cable return. The Airfield link test also checks flight cancellation and return. |
| Fishing, pond, photos, treasure, scavenger hunt, Reef gear and races | Retain world triggers and lightweight controls. Close panels back into the same activity. The native port, pond, photo book, Reef photo, treasure, gear and scavenger checks cover these features. Race settlement and retries have a separate server test. |
| Arcade | Keep all eight cabinets in their existing panels. Return to the Arcade on close. Native cabinet checks cover help, play and close. |
| Town jobs, chores, pets, crafting, shopping, conversations and quest markers | Keep in the active region or room. W7 covers room exits, pets and quest credit. W8 also checks playground, workshop, lawns, nursery, salon, room jobs and Starlight. |
| Backpack, mirrors, editor, galleries and results | Leave the current player and account bound. Use the editor camera only while editing. The wardrobe mirror draws when visible. Close temporary panels and let their previews retire with their owners. Check the main camera after closing. Never use a preview camera to stream the world. |

## Reproduction

Run `game/travel/test_activity_return.gd` in a disposable imported project with the flags in its header. The test exercises four real scene swaps, old scene retirement, movement and camera restoration, a mismatched marker, and mirror cleanup. The W8 desktop browser route additionally checks a real local account, an active quest, unchanged Stars, pet restoration and a short walk after each return. It stages the approach positions. It does not play full rounds. Use the isolated server tests for checkpoint replay, crew and reward behavior. Reserve cross-region stress and repeated memory checks for W9.
