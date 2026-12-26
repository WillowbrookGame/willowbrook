# Dino Island

Walk up to the plane at Willowbrook Airfield and pick the Dino Island ticket. The guided trip works before flight school. Fly home from the expedition desk or the airfield marker behind camp.

The desk offers three independent games. Choose the jeep button to cycle driving routes, Fossil dig to uncover a museum piece or Recovery to pull a stranded vehicle to safety. Choose solo or gather up to four players. Each game starts in Fern Valley and has its own progress and first-clear rewards.

## Island sound

Use **Sound on** or **Sound off** at the expedition desk or on the pause panel. This setting lasts for the island visit and leaves family voice chat alone. Pausing or switching away silences the island. The jeep motor follows speed and the winch ratchet follows the load. In a crew, everyone hears the accepted actions, including another player's shutter, pick, brush and brake.

The ten original clips in `audio/` were made with ElevenLabs Sound Effects v3 and edited locally. The three Ogg Vorbis loops cover the forest, jeep and winch. The seven mono WAV effects cover the shutter, adult call, hatchling, impact, mud, pick and brush. The game varies pitch, timing and volume during play. Jumps reuse the [Willowbrook beach whoosh](../beach_audio/SOURCES.md). All sounds ship in the game and work offline without an ElevenLabs connection.

## Excavate a fossil

Each numbered square shows how many layers remain. A pick removes one layer from the selected square and each of its four neighbors. A gold tile has only loose sand left, so striking it with a pick damages the fossil. A brush removes a single layer safely. Drag it across several squares to sweep a path. Clear the whole site before you run out of moves or break the specimen.

Early sites use a 4 × 4 grid. Later sites use a 5 × 5 grid with overlapping rock layers and fewer spare moves. Try to find crosses of thick rock first. Every layout is built by reversing legal pick strokes, so you can always finish with an intact fossil. The crew shares the board and move budget. Use the arrows or D-pad to choose a square, Tab or Y to switch tools and Space or A to dig.

## Recover a vehicle

Drag the single winch drum along the rail to set the angle of the cable. A red X warns where a straight pull could wedge the jeep. Aim around the boulders, then hold Reel to pull the vehicle onto the ramp marked with turquoise arrows. The clock starts with the first pull. Release to coast or hold Brake to stop and cool the drum. Overheating costs a repair.

A glancing scrape can slide along a rock. A head-on wedge ends the attempt immediately. You lose any loose amber and must restart the rescue from the beginning. Progress already saved stays safe.

Each site has two optional crates worth 25 amber each on a successful rescue. Mud slows the jeep. Watch for reversing currents in the marsh and at the temple, and time your pulls to avoid erupting vents in the last two sites.

Use Left and Right or A and D to slide, Up or W to center, Space to reel and Down or S to brake. On a gamepad, steer with the stick or D-pad, center with A, reel with X and brake with Y. In a crew, one player can guide the line while another works the reel.

## Take the wheel

The jeep accelerates automatically. Steer with the arrows or A and D. Hold Up or W while turning for a tighter drift, then release after the boost cue. Use Down or S when Scan lights up at 19–30 m. A scan widens the target for everyone. Line up the white dot, then press Space when the action turns green. A close, centered hit within 7.2 m earns five extra amber. The touch buttons support simultaneous actions. Gamepad controls use the left stick or D-pad, A for drift, X for actions and Y for scan. Escape or Start pauses solo play. In a crew the jeep keeps moving.

Photo safari favors pictures, supply runs favor caches and stampede favors opening escape gates. All three include side jobs, hazards and a final nest rescue. Each route awards extra amber for its featured job. Use a decoy against a raptor or brake in its lane. Dodge red hazards, take ramps and engage traction in mud. At a fork, left gives amber and boost while right restores one point of vehicle health.

A crew shares one jeep with up to four seats. The driver steers and anyone can scan or complete a job. The first connected seat takes over if the driver leaves. Everyone must have unlocked the host’s stage. Each player needs two contributions to earn their share.

## Progress and rewards

| Region | Driving jobs | Dig tiles | Recovery site | First clear Stars per game |
| --- | ---: | ---: | --- | ---: |
| Fern Valley | 2 | 16 | Bogged down | 2 |
| Raptor Jungle | 4 | 16 | Log jam | 4 |
| Fossil Canyon | 5 | 16 | Rockfall | 6 |
| Thunder Marsh | 6 | 25 | Flash flood | 8 |
| Predator Peaks | 7 | 25 | Broken causeway | 12 |
| Volcano Core | 8 | 25 | Lava vents | 15 |
| Lost World | 10 | 25 | Temple escape | 20 |

The first clears total 67 Stars per game. Each stage requires two contributions from a player for a payout. One winning stage with two different species photographed earns 2 daily Stars. Four rescues in a winning stage earn 5 weekly Stars. The calendar rolls over at midnight UTC and weeks begin on Monday. Replaying an easy stage cannot repeat a completed award.

Winning commits discoveries, Stars and half the amber immediately. Bank the remainder or press on with one repair. Chain multipliers progress through 1×, 1.5×, 2×, 3× and 5×. Each successful continuation pays at least five amber more than the last. Failure or departure forfeits the unbanked share. Each crew member chooses independently. The remaining crew departs together when everyone has chosen.

After clearing all seven driving regions, choose Extinction at the expedition desk. The featured job rotates and the difficulty rises to 30 encounters and 13 required jobs. The journal records your longest chain.

* Revisit the album to see photographed species and check calendar challenges.
* Match recovered pieces in Fossil Hall to complete a seven-part Starhorn.
* Hatch a rescued egg, feed the young dinosaur its preferred food and release it. Look for the named adult with a baby on later drives. Your regular Willowbrook pet stays with you in camp.
* Tap the jeep paint button to cycle through unlocked liveries. Banked amber unlocks Lagoon at 100, Berry at 400 and Orchid at 1,000. Changing paint is free.

## Implementation and verification

The web server runs the simulation at 20 Hz. It chooses the seed, consumes control bits, checks participation and commits account rewards. The browser mirrors each frame. Native solo and LAN games use the same integer rules with local profile saves. Keep `run.gd` and `field.gd` in sync with `../network/browser/dino_run.mjs` and `../network/browser/dino_field.mjs`. The two suites share replay checksums.

From the project root, run

```sh
godot --headless --path . --fixed-fps 60 --script res://game/dino/test_dino.gd
node game/network/browser/test_dino.mjs
node game/network/browser/test_family_voice.mjs
```

To regenerate the vertex-painted Blender library, run

```sh
blender --background --factory-startup --python-exit-code 1 --python art/rapids/build.py -- --dino
godot --headless --editor --path . --import
```

The Blender entry point supplies the shared geometry helpers to `art/dino/island.py`. It exports `game/dino/expedition.glb` and puts the editable `Dino Island.blend` beside the project directory.
