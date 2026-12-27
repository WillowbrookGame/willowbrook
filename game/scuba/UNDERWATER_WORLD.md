# Willowbrook Scuba · One connected ocean

The Dive Shop offers a boat ride, equipment and an optional lead. Once in the water a family can split up, discover things, help a friend and come back together. Keep the same diver, camera and multiplayer room from the Shallows to the deepest cave. No oxygen timer, mandatory party or restart for missing a catch.

## World layout

| Milestone | Horizontal bounds in meters | Footprint | Deepest seabed |
| --- | --- | ---: | ---: |
| Original reef and Phase 1 | X ±29, Z −26 to +26 | 58 × 52 m | 17.4 m |
| Phase 2 | X ±58, Z −78 to +26 | 116 × 104 m · 4× | 30 m |
| Phase 3 · Turtle Inlet | Phase 2 plus Turtle Inlet at X 0 to +58, Z +26 to +72 | 14,732 m² · +22% over Phase 2 | 30 m |
| Phase 3 · Coral Kingdom | X ±58, Z −78 to +72 | 116 × 150 m · 17,400 m² | 30 m |
| Phase 4 · Current Valley | Phase 3 plus X +58 to +116, Z −52 to +24 | 21,808 m² · +25% over Phase 3 | 30 m |
| Phase 4 · Shark Canyon | Current Valley plus X +58 to +116, Z −108 to −52 | 25,056 m² · +15% over Current Valley | 30 m |
| Phase 5 · Crystal Caverns | Shark Canyon plus X −58 to 0, Z −154 to −78 | 29,464 m² · +17.6% over Phase 4 | 30 m |
| Phase 5 · Sunken City | Northwest wing now spans X −116 to 0, Z −182 to −78 | 37,120 m² · +26% over Crystal Caverns | 30 m |
| Manta Nursery | West wing continues to Z −234 | 43,152 m² | 30 m |
| Phase 5 · The Deep | X 0 to +116, Z −216 to −108 | 55,680 m² · +29% over the nursery | 60 m |
| Phase 6 · Lantern Sound | X +116 to +232, Z −104 to −24 | 64,960 m² · +16.7% over The Deep | 60 m |
| Outer ocean target (main reef) | X ±116, Z −182 to +26 | 232 × 208 m · 16× | 60 m |

Turtle Inlet adds a 58 × 46 m shelf behind the boat. Anyone can visit the kelp beds, swim through the two arches or watch the jellyfish and shark without starting a rescue. Coral Kingdom fills the western half with a second 58 × 46 m shelf. The new 2,668 m² adds about 18% to the area available after Turtle Inlet. Enter from the shallows or cross between the two regions at Z +42.

The outer target depends on playtesting. At 5.6 m/s a clear 208 m swim takes about 37 seconds. Aim for a recognizable landmark or decision every 10–15 seconds. Shorten dead water. Show distant silhouettes before adding arrows.

```text
 Crown Garden                                       Shell Cove
      │                                                  │
 Coral Kingdom ────── passage ───── Current Channel ── Shark Pass
      │    ╲                              │
 Hermit     ╲          Dive boat ── Jellyfish Garden
 Hollow      ╲             │
              ─── Sunbeam Shallows ────────── Current Valley
                      │                             │
                 Coral Gate                         │
                    ╱       ╲                       │
       Crystal Caverns ─── Shipwreck Bay ───── Shark Canyon
              │                                     │
         Sunken City ────────── The Deep ────────────┘
```

Swim in either direction. Keep calm paths home around powerful currents. The original Fan Garden, Coral Gate, plane wreck and Bluewater Overhang stay in place. Coral Kingdom grows around the garden and gate. The Sunken City has two approaches. Friends can meet at the beacon even if one has yet to open the mirror gates.

## 1 · Recover the first mailbag

**First playable on this branch.** One diver finds a striped bag at the cockpit. A second can steady the tow, catch a loose bag or take over instantly when the first diver leaves. The lift balloon raises the swimmer. A visible crosscurrent asks the player to steer. Catch the net to flip a stamp.

- Keep Q, controller B and the nearby touch action interchangeable. Tapping attaches the bag until released. Keep both thumbs free for steering.
- The host arbitrates grabs, rope length, drift, delivery and replay. Keep the original treasures, ring progress and Photo Book personal.
- Verify solo delivery, a missed catch, two simultaneous grabs, mid-lift disconnection and rejoining. Run the existing reef checks. Observe an unaided child playtest when available.

## 2 · Open the reef and finish The Lost Mail Plane

**Playable on this branch.** The reef now extends to Shipwreck Bay and Crystal Caverns. [Controls and PC tests](REEF_EDITING.md#wreck-mail-recovery) cover the three recoveries. Aim for 3–5 minutes on a first attempt, with no time limit. This is a playtest target.

1. **Cockpit mailbag.** Introduce the balloon, striped basket and currents on the familiar route. The first stamp sends the crew toward the detached wing.
2. **Wing case.** Haul a heavy trunk along the sand into a bubble vent. Bubbles fill its lift bag. Steer uphill into the next net. A helper reduces drift. Keep the case recoverable if the rope breaks.
3. **Lost map tube.** Follow scattered letters through the old boundary into Shipwreck Bay. Time the pickup as the mailboat shark turns. Hide in the kelp or draw it away with bubbles, then steer through the current to the net. The final stamp reveals a picture of the crystal arch.
4. **Follow the postcard.** Swim from the bay through the illuminated cavern chambers and out below Bluewater Overhang. Both entrances stay open even without a postcard. Keep the Dive Shop button available anywhere. Guide friends with temporary pings and depth cues.
5. **Test the loop.** Two divers meet at 28 m. Leave one at the wreck while the other swims both cave entrances. Check roof, seabed, camera and cargo clearance. Rejoin during a tow, see the same item and completed count, then finish and replay together. Deep poses must work on both transports without widening other zones.

The host owns the active parcel, its lift state and each delivery. Changing divers or missing a catch never erases earlier stamps. Use a new request identifier for each parcel. Finish the trip before resetting. Keep the shared trip temporary and award no Stars in this prototype.

## 3 · Bring the reef to life

- **Return boat · playable.** Use Sonar to find the striped buoy in Sunbeam Shallows. Hold Up to surface. Swim to the stern ladder and press E, controller X or **Board boat**. Choose **Ride back** for a short crossing to the Dive Shop or **Keep swimming** to stay in the water with your tow. **Dock now** skips the crossing. Friends can keep diving.
- **Dive controls · implemented.** E interacts with the boat, Pebble, the sunfins and the hermit crabs and otherwise keeps the dive active. Controller X interacts at those stops and returns to the shop elsewhere. The Dive Shop button remains a shortcut anywhere. Both crossings show the selected diver in their wetsuit.
- **[Rescue Pebble](REEF_EDITING.md#rescue-pebble) · playable.** Earn Pebble's trust beside the first ring. Sink the float, swim a circle around the coral and pull the line between flipper kicks. Guide Pebble along your bubble trail through Jellyfish Garden, Current Channel and Shark Pass. A friend can shield the turtle or attract the shark to a vent. Each section has a safe place to retry. Reach Shell Cove together for a reunion and a greeting on future dives. Aim for 4–6 minutes on a first attempt and check that with a family playtest.
- **[Herd the Sunfins](REEF_EDITING.md#coral-kingdom) · playable.** Steer eight fish through a moving opening. Round up the two that break away at the bend. Cross a surge, thread the second gate and give the reunited school room to settle. A second diver can help.
- **[Hermit Hollow](REEF_EDITING.md#coral-kingdom) · playable.** Shells turn up during ordinary dives, without clues or markers. They stay in a personal pouch until you give them to Pip, Fizz or Dot. The next set appears in new places.
- **Reef prizes · playable.** The first complete set earns 15 Stars, four collectible medals and a royal pearl trail. Repeat rescues earn Stars and upgrade the medals. Walk up to the Coral Kingdom case in the Dive Shop, select a 3D prize to inspect it or choose **Other divers** to visit the cases of players online with you.
- **[Humpback crossing](REEF_EDITING.md#open-water-wildlife) · playable.** Follow the whale on Sonar from Bluewater Wreck into Shipwreck Bay. Match its direction alongside for five seconds to hear a contact call and see bubble rings. The whale is the ninth Reef Photo Book discovery.
- **Mailboat shark patrol · playable.** During the [third recovery](REEF_EDITING.md#wreck-mail-recovery), the shark watches the map tube and chases a spotted tow. Either diver can drop a bubble decoy or catch the tube after a bump. A low route through two kelp beds gives solo divers cover. Free swimmers can still take the Reef Shark photo.
- **[Photo missions and Dive Shop aquarium](REEF_EDITING.md#photo-missions) · playable.** Choose a mission at the counter or aquarium. Frame a living fish and a landmark in either order and return both photos for 5 Stars. The first five missions add five animated species and five pieces of salvage. Subsequent missions mix the pairs and grow the schools. Feed the fish at the shop without owning a home. All nine original Photo Book IDs stay intact.
- **Rescue checks · passed on PC.** Cargo and rescue can be interrupted independently. Checks cover the three scares, reloads at checkpoints, older profiles, failed writes, replay, two divers helping one another and separate browser accounts. The two-player PC checks also cover cargo handoffs, shared shark distractions, independent boat returns and visiting prize cases.
- **Aquarium checks · passed on PC.** All five assignments were completed in Godot. A second Chrome profile recovered a finished mission and one photo from the next assignment after a server restart. Repeating a turn-in awarded no extra Stars.
- **Remaining playtests.** Check first-time navigation, photo framing and Pebble's 4–6 minute target with a family. Try the controls and performance on a physical tablet. Check chat and let two players pursue different assignments during a shared dive.

## 4 · Open the eastern routes

- **Playable now** — Swim east from Sunbeam Shallows or Shipwreck Bay. Current Valley adds 4,408 m², two rock bridges, a sheltered garden and a moving lane. Borrow a scooter to the right of the dive start or beside either end of the course. Everyone in the room can borrow one.
- **Practice** — Ride into either gold end hoop, then follow the gold gates. All ten count in order. Steering toward the next gate helps with depth. The boost cell recharges between bursts and at each gate. Dismount anywhere to end the run and resume swimming. Times and the best run are for this dive only.
- **Scooter racing** — Ride up to the checkered buoy at the shallow entrance and press T, controller Y or the race button. Choose a solo time trial or gather two to six players. The first rider starts the countdown. Follow the gold gates to the bay. The scooter turns around for the return lap. The board shows live positions, splits and finishes. Other divers can continue their activities.
- **Race rewards** — Finish for the Valley Cup, break 35 seconds for the Jet Fin, improve a personal best for the Time Turner and win a group race for the Crew Crown. The Racing page in the Dive Shop case lets divers inspect their trophies and visit other collections. Browser accounts keep official records, trophies and Stars on the server.
- **Shark Canyon** — Use sonar to find the cyan markers past the bay or Current Valley. Stay shallower than 11 m for safe passage. In deeper water, two sharks respond to direction, speed and scooter noise. Green kelp hides you. Dismount to drop bubbles with G, a left stick click or the Bubbles button.
- **Rescue Echo** — Answer three whistles on the gold beat. Cut each anchor twice, return to the net and lead Echo through three rising arches to the pod. Use E, controller X or the action button. A bump interrupts your current attempt. Each completed site is saved.
- **Friend of the pod** — Leap above the surface with Echo and the two adults. Earn 15 Stars, an animated miniature and the ability to call Echo on later dives. Use G to ride, then G to scatter sharks and locate relics. Ride forward while rising to breach. Press E to collect a relic or dismount.
- **Relics** — The Sun Compass, Moon Conch and Star Lantern each pay 4 Stars. The full set adds 8 Stars and unlocks golden fins. Open Reef prizes in the Dive Shop, then Racing and Canyon to inspect your collection or visit another diver.
- **Canyon checks** — The PC playtest covered the protected channel, both anchors, the escort, breaching, relic rewards and the case. A fresh Chrome profile recovered Echo, the three relics and 35 Stars after a server restart.
- **Next** — Try a racer, a photographer and a rescuer together. Check visibility, checkpoint order and stopping mid-race. Test the fastest crossing and timed rescue controls on the slowest available tablet.

## 5 · Connect the outer loop

- **Crystal Caverns is playable** — Follow the Mirrors marker on sonar through the original cargo tunnel at about 25 m depth. The new passage opens into 4,408 m² of water northwest of Shipwreck Bay.
- **Light puzzles** — Swim close to a mirror. Turn it with Q and E, controller B and X or the Left and Right buttons. The overhead diagram tracks the beams and your position. In Sunstone Hall, reflect the beam onto one star. In Tide Gallery, connect two mirrors. In the Prism Vault, route both halves of the split beam to light two stars at once.
- **Rewards** — The gates pay 4, 6 and 10 Stars on first completion. Collect a Sun Wheel, Tide Mirror and Twin Prism for the Dive Shop case. Lighting all three halls also earns a floating Prism Lantern that lights later dives. Visit the Caverns shelf to inspect your collection or a friend's.
- **Progress and exits** — Each diver controls their own mirrors. The account server saves every accepted turn and keeps solved gates open across dives. Backtrack through the entrance at any time or take the bubble lift to the surface beyond the last gate.
- **Scuba streaming** — [Nearby scenery loads as each diver approaches](REEF_EDITING.md#streaming-the-reef). The reef now streams 71 groups, including the city districts, nursery and trench. The skyline appears first, followed by the guardian and then the nearby carvings. Return after a long swim to find the same rings, mirrors, gates and rewards. The browser still downloads one game package.
- **Tablet check before the city expansion** — On the TB361FU with Android 16 and Chrome, the USB playtest went from the boat to Sunstone Hall, across the bay to Shark Canyon and back. The cave approach averaged 31.4 fps (95th percentile frame time 32 ms), the canyon 48.3 fps (27 ms) and the cave return 45.5 fps (29 ms). The boat averaged 29.4 fps and the slowest cave frame took 1,044 ms. Keep first-visit pauses on the performance list. The test moved the diver along a scripted route and verified the saved angle after the room unloaded. A touch on the restored mirror opened the gate and awarded 4 Stars.
- **Sunken City is playable** — Follow **City** on sonar over the western ridge, then dive under the gold arch. From the far end of Crystal Caverns, rise on the bubble lift, swim north above the crystals and turn west through the turquoise arch. Both approaches stay open.
- **Three carvings** — Visit Sun Court, Moon Terrace and Star Archive in any order. Line up both gems with the top mark. Q and E, controller B and X, or the Outer and Inner buttons move the rings. The Sun rings turn independently. Moon couples the rings. Star reverses one ring and doubles the other.
- **The Heart Beacon** — Earn 5, 6 and 7 Stars for the three seals. At the central beacon, use Light to wake the manta guardian, illuminate the towers and earn 12 more Stars. Use **To boat** there to return to the ladder and keep diving. The Dive Shop case has a City shelf with all three seals and a model of the manta.
- **Progress** — Each diver keeps their own angles and unlocks. The account server saves every accepted turn and awards each prize once. Browser checks cover separate accounts, a late join, partial and completed puzzles across restarts, and the public prize shelf.
- **[The Deep](REEF_EDITING.md#the-deep) is playable** — Follow Sonar past Shark Canyon or swim east from the western ruins. The seabed slopes to 60 m. Anyone can explore and complete the route. The guardian from Ripple's rescue can join you here.
- **Air pockets and thermals** — Rise into the west air bell and pause above its waterline. Dive to the amber ring at the base of each chimney and steer up with the flow. The second column bends twice. Miss a crest and you can retry that column immediately. Rest at the east bell before descending to the ink garden. No oxygen timer.
- **Inky's garden** — Dismount to meet the octopus. Watch Inky's forehead, follow the ink and check the fan with the matching pearl count. Find the right fan three times to bring Inky home and light up the jellyfish garden. The complete trip awards 40 Stars and four models for the Dive Shop case.
- **Next** — Playtest the outer loop on the tablet. Compare first visits with return trips, try both swimming and manta steering, and check whether first-time players read Inky's clues unaided. The [advanced city adventure](UNDERWATER_ROADMAP.md) remains a separate expansion.

## 6 · Give families reasons to return

- **[Night Dive](REEF_EDITING.md#night-diving) is playable** — Choose **Night dive** at the Dive Master. Friends who choose **Day dive** can still swim with you. Follow glowing plankton and coral, look for the cyan exit lights and find the boat by its gold ladder lights. Both boat rides follow your choice.
- **Wake the moon jellies** — Swim around Moonbell in Sunbeam Shallows, Rose Veil in Coral Kingdom, Sunburst in Shipwreck Bay and Starfall in The Deep. Go in any order. Use Sonar to find the next jelly. Stay near its depth and follow the light ring in either direction. Backtracking unwinds the circle.
- **Night rewards** — Each first bloom pays 5 Stars and adds an animated jelly to the Dive Shop case. The full set adds 10 Stars for a total of 30 and unlocks Moonbell as a companion on night dives. The account server saves each bloom. Other divers can visit the Night shelf.
- **[Lantern Sound and Kestrel](REEF_EDITING.md#lantern-sound-and-kestrel) are playable** — Follow **Signal** on Sonar through Current Valley. Cross the eastern rim at around 5 m depth. Watch for the research submarine's lights and drop to 10 m. The sub takes 16 seconds to approach, stays for 90 seconds and heads out for a 36-second survey. It takes another 16 seconds to return to the berth. Day and night divers share the visit.
- **Repair and board** — Dismount. Swim close to the drive rotor, power cell or echo dish on the marked side. Press E, controller X or **Lock signal** each time the white line enters gold. A miss costs one hit. Each first repair earns a model and 5, 7 or 8 Stars. Cover all three alone or divide them among the crew. Each diver who contributed can board at the round hatch. Completed repairs carry over.
- **Research voyage** — Walk forward to the bridge. While moored, time three optional sonar pings to call the shoal. Once underway, use **Scan** as Kestrel passes the golden jellies along the reef. The first scan earns 20 Stars, a model of Kestrel and a wearable survey pack. The four discoveries total 40 Stars. Inspect the Kestrel shelf or visit a friend's display in the Dive Shop.
- **Return** — Walk aft to leave through the hatch, or ride through the illuminated arch and back to the berth. Kestrel disembarks its passengers on arrival. Use Sonar to find the way back through Current Valley to the boat.
- **[Random event rotation](REEF_EDITING.md#falling-cargo-and-event-rotation) is playable** — The first diver starts the ocean clock. The host picks Kestrel, Falling Cargo or Stolen Equipment. Each start is 5–10 minutes after the previous one. The next draw excludes the current encounter. The reef stays open between events. When the last diver leaves, the rotation resets.
- **Falling Cargo** — Follow **Drop** on Sonar toward Bluewater Wreck or Shipwreck Bay. A storm rolls in and a freighter loses three containers along one of four routes. Follow a container down or reach it on the bed before the three-minute event ends. Dismount, clip both lift bags and pump the lower side. Use Q and E, controller B and X, or the two on-screen buttons. A two-step imbalance vents air. A friend can handle the other bag.
- **Storm Salvage** — Each helper earns 6, 8 or 10 Stars when a container lifts. Clip before touchdown for 3 extra Stars per helper. Each lift also reveals one shared find. The Signal Buoy, Reef Anchor, Pearl Fan and rare Golden Bell appear in the Dive Shop aquarium and on the Cargo shelf. Repeat finds still award Stars.
- **[Stolen Equipment](REEF_EDITING.md#stolen-equipment) is playable** — Pockets the sea otter takes three different pieces of spare gear from a collection of 15 each visit. The gold helm, pearl lamp and sun sextant are rare. Follow **Pockets** on Sonar west of Sunbeam Shallows. Dismount and watch the left and right paws. Repeat the pattern with Q and E, controller B and X, or the two touch buttons. Keep up as the pattern grows from two taps to four.
- **Catch the gear** — A completed call releases the item in a drifting bubble. Swim ahead and press E, controller X or **Catch gear** within 12 seconds. A missed bubble returns to Pockets. Friends can share a call or swim ahead to make the catch. The event lasts 3½ minutes and never removes a diver’s own equipment.
- **Gear rewards** — Recover any three different items to earn the Pockets trophy. Each contributor gets 6, 8 or 12 Stars by round, including on repeat finds. The account server keeps each unique model across dives. Open **Gear** in the Dive Shop prize case to inspect all 15 slots, the trophy and other divers’ collections. Gold borders mark the three rare finds.
- **[Home aquariums](../home/README.md#reef-aquarium) are playable** — Place the free Reef aquarium from the home furniture set. Choose up to 15 fish from photo missions, feed them and switch between Lagoon, Sunset and Moonlight. Fill five spots with starter decorations, survey relics, storm finds and Pockets prizes. The account server saves the layout. Guests can inspect the live display when home visits are enabled.
- **Dive locker** — Talk to the Dive Master to preview gear on your character. Drag to rotate the preview. Equip any unlocked wetsuit, fins, bubble trail, scooter paint and mask together. Friends see the gear in the reef. The wetsuit also appears on both boat rides. All choices are cosmetic.
- **Log a dive** — Explore 60 m on a day or night dive. Watch the bar on **Dive shop** fill, then return by boat or use that button. Each qualifying trip counts once, even on a free swim. The browser account server measures distance, saves returns and checks equipment. Earlier visits have no distance records, so counting starts with this update.
- **Dives 1–6** unlock Tiger reef, Sunburst, Golden fizz, Candy coral, Sun visor and Kelp forest, in order. **Dives 7–12** unlock Aurora wave, Orchid ray, Northern lights, Midnight racer, Prism goggles and Starry lagoon. Pick an aquarium background with **Light** at home and **Save** the layout.
- **[Phase 6 playtest](REEF_EDITING.md#phase-6-tablet-playtest)** — Five consecutive day and night trips passed on the Lenovo TB361FU with a second browser diver. Older progress, reconnecting, guest permissions, backgrounding and simulated controller loss were covered. Swimming and riding averaged 33.6 fps. Keep the sustained 30 fps target open for cold starts and the weakest supported device. A first swim still paused for nearly a second.

## Engineering and release checks

Use [the reef editing notes](REEF_EDITING.md) for the scene and tests. Match the browser server and Godot session rules, validate incoming state, and test both on every change to depth or cooperative objects. Keep one world clock for shared events and local animation for decorative fish. Load detailed scenery around approaching exits, pool effects and keep distant silhouettes simple. Unloading scenery must preserve active puzzles and cargo.

Keep free diving, the boat trip, eight musical rings, six randomized treasures and all nine Reef Photo Book species available after each phase. Check keyboard, gamepad, portrait touch layout, chat and multiplayer with a real pair of clients. Distinguish a desktop touch simulation from physical tablet testing.
