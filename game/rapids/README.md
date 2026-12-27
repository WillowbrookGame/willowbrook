# Wildwater Rapids

Follow the rafting sign in Firefly Woods. Walk under the **Wildwater** arch just east of the mill and interact. Choose a mode with the arrows, then pick **Ride solo** or **Family crew**. In the sanctuary, walk to the River Runs dock to play again or use the Firefly Woods gate to go home.

## On the water

| Action | Keyboard | Gamepad | Touch |
| --- | --- | --- | --- |
| Steer | A / D or ← / → | Left stick or directional pad | Hold ‹ or › |
| Paddle or spin | W or ↑ | A | Paddle |
| Throw rescue ring | Space | X | Throw |
| Brace | S or ↓ | B | Brace |
| Use a Rally gift | E | Y | Gift name |
| Pause or leave | Esc | Start | II |

Use the directional pad or arrow keys to choose a menu item and A or Enter to confirm. In a crew the captain sets the mode and launches. Switching away pauses a solo run until you choose Resume. In a shared crew your controls go neutral and everyone else keeps going.

- **Expedition** runs through six 300 m stretches. Steer toward an animal's float and tap Throw when the button turns gold. Paddle together within a quarter second for a boost. Hold Paddle for steady strokes, release and tap in midair to spin, then brace through splashdown.
- **Endless** keeps flowing, with rising speed and three hearts. Dodge hazards, catch a bubble shield or start bracing just before impact. Losing the last heart ends the trip and records the distance.
- **Raft Rally** puts everyone in separate boats. Computer paddlers fill the grid. Supply points give each boat a water jet, bubble shield or splash wave. The wave slows the closest unshielded target immediately ahead, or boosts the sender if the nearest boat is protected or out of reach.

Follow the mint arrows on the left for a quiet channel with an extra rescue. The gold arrows in the middle go over the falls. The pink channel on the right is faster. Fitting all four paddles at the Woods mill turns it into Lantern Grotto. In a crew everyone needs to have repaired the mill.

Willow Bend teaches the first throw. Timber Run has rolling logs, Crystal Caverns gives longer boosts, Thunder Gorge has the longest waterfall jump, Firefly Marsh pulls boats toward eddies, and Rainbow Falls sends wave jumps higher. A seed changes bends, currents, animal order, hazard positions and route details. The six regions repeat in order in Endless.

## Friends and Stars

Finish with at least three contributions of your own. Each new paddle press spaced at least 0.35 seconds apart and each successful throw counts. Crew members who qualify share the raft's rescues. Each Rally boat has its own tally. Leaving early forfeits the run.

| Goal | Stars | Limit |
| --- | --- | --- |
| Rescue at least three animals in one completed run | 3 | Once per UTC day |
| Complete Expedition with at least three rescues | 2 | Once per profile |
| Bring all 12 species to the sanctuary | 5 | Once per profile |

Repeated species count toward the trip total. Collecting different species unlocks raft colors, paddles, helmets and mascots in the raft shop. Browser accounts keep their rescue book, home improvements, chosen rescue and rewards on the server. The server also saves outfit selections and checks them against the rescue book. Invite-only guest progress lasts for the connection and pays no Stars.

## Rescue sanctuary

Walk up to a home or choose a species in the **Field guide**. Each **Rescue mission** launches a solo Expedition. The target appears in Willow Bend at 50, 150 or 250 metres. For a 150 m rescue, steer left at the 100 m fork. Throw the ring at the marked float and finish the trip with at least three contributions to earn its golden crest. A later encounter with the same species can still bring it home.

Feed a favourite snack to add a bowl, sweep or tap three sparkles to grow flowers, and pass a ball three times to add a spinning pinwheel. A neighbouring animal visits for catch, or Maple joins your first rescue. Activities are replayable and never award Stars. After four species, **Ride on my raft** selects a rescue for the bow. The captain chooses for a shared boat. Your usual Willowbrook pet still follows you when you walk.

Family voice uses the normal Willowbrook browser control when enabled for the account. Joining a raft does not start the microphone.

## Development

The browser host runs the authoritative simulation in `game/network/browser/rapids.mjs`. Native multiplayer uses `room.gd`. Both broadcast the accepted controls every 50 ms. Clients run `river.gd` and render the closest five 50 m reaches. Change the two simulations together and run both replay checks from the project root.

```
node game/network/browser/test_rapids.mjs
node game/network/browser/test_family_voice.mjs
godot --headless --path . --fixed-fps 60 --script res://game/rapids/test_rapids.gd
godot --headless --path . --fixed-fps 60 --script res://game/firefly/test_camping.gd
```

Rebuild the original meshes with `blender --background --factory-startup --python-exit-code 1 --python art/rapids/build.py`. This writes `wildwater.glb` here and a Blender scene one directory above the project. Append `-- --sanctuary` to build `habitats.glb` and the separate sanctuary scene. Reimport in Godot after rebuilding. Animal rigs come from Firefly Woods. The enamel material and shape helpers come from Snowbell, and the shore ambience uses the [existing beach recording](../beach_audio/SOURCES.md).
