# Firefly Woods

Walk to the first cross street by the musical keys and follow the sign east between the homes. Use the normal Town interaction at the arch. Walk back through the south clearing to return. The same keyboard, mouse, gamepad and touch controls work in both scenes.

Find four striped paddles, one at a time, and fit them at the mill's short south pier. Ask the mill for a clue when empty-handed. Everyone has a personal set. Friends can pick up the same paddle together and see each other carrying it. Fit all four yourself to start your wheel and the firefly flight. Explore the hollow behind the falls, the foxes, campfire, spring mushrooms, wishing tree and treehouse zipline. The carried paddle straps to the character's back and stays there during the two-handed zipline ride. Fitted paddles are saved when you install them. Leave with an unfitted paddle and it returns to its hiding place. Come back after completing the hunt to replay the lanterns at the mill.

## Wildwater Rapids

For the [connected River Valley](RIVER_VALLEY.md), walk downstream and board the yellow raft at the end of the dock. In standalone Woods, look for the yellow raft beside the mill. Use the Wildwater arch to visit the [rescue sanctuary and river runs](../rapids/README.md). You can start rafting right away. Repair your waterwheel to open Lantern Grotto on the right fork.

## Ember Camp

Walk west from the fork to the tents. Use the yellow **Woods** button in River Valley or **Camp** in standalone Woods. F and gamepad Y also open this menu. Choose a pennant, switch on your lantern, sing, or take a seat. E or the interaction button starts a marshmallow and eats it when you're ready. Use **Turn stick** to slow the browning. Try sitting quietly with a friend and watching Maple. Move to stand up or wake up. The morning view and cocoa are personal.

Start **Firefly Chorus** by the fire. Friends can join from anywhere in the Woods. Find a swarm and use **Answer**. Watch the three fireflies light up and copy their song. Tap them, press 1 / 2 / 3, or use left / up / right on the D-pad. Choose the circular arrow, Space or gamepad X to hear the call again. Each correct note stays lit. If you pause or miss one, a ring hints at which firefly to tap next. There is no time limit.

The last matching note finishes the reply automatically. Each round has a melody ending in Leaf for Maple, one ending in Drop for the trout and one ending in Star for the comet. The first reply at each swarm contributes one picture to a shared concert. When all three are lit, everyone's song plays in discovery order. The three pictures set the wing colors of the giant butterfly. Tap to skip or open the **Woods** or **Camp** menu to replay. You can finish your own three melodies even after a friend starts a new trail. If you answered the swarms in a different order, use **My encore** to hear them in your order. For help finding swarms choose **Next clue** and **Show direction**. See [the milestone log](CAMPING.md) for scope, verification and handoff.

## Wildlight Hide & Seek

Choose **Track animals** from the Woods or Camp menu anywhere in the Woods while standing. Friends can choose **Join tracking**. Follow hoofprints, pawprints or feathers. Try **Next trail** (R or gamepad B) to follow a different friend. The arrow follows the route around obstacles. Distance is straight to the hiding spot. Slow down to see who peeks out. Enter the glowing bush with **Look**, E or gamepad X.

Watch the animal dart between ferns, mushroom caps and flowers. Tap a bush, press 1, 2 or 3, or use D-pad left, up or right. A missed guess makes the animal peek a little farther. There is no timer or penalty. Tap **Replay** to watch the same dash again. Use Space or gamepad A for the bottom button and Esc or gamepad B to return to the Woods. Find all three for a dance. Tap the animals to spin them, or play their notes with the same controls.

The server chooses three different areas from 48 validated locations, skipping the last three rounds where possible. Each family deals its four species without replacement. Stay together for four consecutive rounds to see all twelve. Each encounter has a shared sequence of two to four hops. One camper can brighten a friend's bush, but each camper gets to play and earn their own discovery. When the group has seen all three, anyone can start a new round. Current participants can finish the earlier round first.

Open **Guide** from the Woods or Camp menu to see who you have met. Tap a friend for another twirl. Use **Next page** to browse all three families. The guide lasts for this Woods visit. Browser reconnects have a two-minute grace period. Switching to Chorus pauses your search. Neither game changes a child's paddle save, pet ownership or inventory.

## Using the unlock

Call `woods_hunt_complete()` on a map to show or hide activities for the current player. Browser activities must also check `hasCompletedPaddleHunt(p.profile)` from `../network/browser/woods.mjs` on the server before granting access. The server sends completion only to the owner. Native players use their own local profiles even in a multiplayer game. An invite-only browser guest without a saved account keeps progress for that connection.

The first four bits of `woodsPaddles` on the account or `woods_paddles` in the local profile correspond to camp, grotto, willow and treehouse, in that order. Keep those indices stable. Completion requires all four bits. The previous shared activity saved no individual credit, so existing players begin at zero.

## Editing

Open `woods.tscn` for the landmarks, spawn, ladder, wire and pickup markers. In the editor the scenery uses the GLB geometry. Play the scene to see the twilight materials, trees, paths, creek and collision, which are assembled in `forest.gd`. Keep the mill's wheel over the creek and the bridge on the Z axis. The south pier interaction is four metres south of the mill pivot. If moving a paddle or the pier, update `../network/browser/woods_route.json` to match the markers. It is read by both the server and Godot. The Town arch is an instance in `../town.tscn`.

All new meshes and sound are original. Run `python game/firefly/build_woods.py` from the project root to rebuild the GLBs and ambience using the Python 3 standard library. Regenerate Maple's rig and seven clips separately with `blender --background --factory-startup --python game/firefly/build_maple.py` using Blender 5.3. Keep the embedded texture import setting in `maple.glb.import`. Bell notes are synthesized in Godot. Coloured vertices, shared materials, instanced vegetation, a single firefly batch and flat water replace per-object light and shadow passes.

Run `blender --background --factory-startup --python game/firefly/build_wildlife.py` to regenerate the twelve Wildlight rigs and their peek, dash and hello clips. Preserve the embedded textures in the `wild_*.glb.import` files. The wildlife shares geometry helpers with the companion builder and is independent of the adoption catalog. The server chooses the animals, locations and hiding paths. Clients present each chase at the child's own pace.

## Checks

Run these after importing the project with Godot 4.7.2.

```sh
godot --headless --path . --fixed-fps 60 --script res://game/firefly/test_woods.gd
node game/network/browser/test_woods.mjs
godot --headless --path . --fixed-fps 60 --script res://game/firefly/test_camping.gd
godot --headless --path . --fixed-fps 60 --script res://game/firefly/test_seek.gd
node game/network/browser/test_camping.mjs
```

For a visual pass omit `--headless` and append `-- /absolute/path/to/existing/screenshot/folder`. The Godot test uses an unsaved character and disposable profiles. It verifies persistence, the unlock, both zipline grips on every avatar and the return to Town. The browser test checks two disposable accounts picking up the same paddle, independent progress, failed saves, retries and a server restart.
