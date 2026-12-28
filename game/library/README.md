# Editing the Library layout

Open `game/library/room_layout.tscn`. The game uses this same layout.

1. In the Scene tree, move `LeftReadingChair` on X or Z, not its model or collider. Save, close and reopen the scene, and confirm the position persisted.
2. Press **F5**, enter the Library from Town, and confirm the chair and its collision moved together and the avatar sits on the cushion, facing the same direction as the chair. Restore the chair to **X -5, Y 0, Z 3** after testing.
3. Keep the librarian, exit, and job station roots at their default positions for art-only edits. Class menus and job highlights are added during play.

After importing the project, verify with:

```sh
godot --headless --path . --script res://game/library/test_library_room.gd
godot --headless --path . --script res://game/interiors/test_room_shifts.gd -- library
```

## Connected Town prototype

Append `&library-stream=1` to the connected Airfield preview, or use the flags below. Without the Library flag the original exterior and separate room remain available. The reading room loads from the Web package when the player taps **Open Library**. No new save format or account is required.

The doorway stays at (-16, -19). Tap **Open Library** at the door, walk through and tap **Open door** to leave. The leaf swings away from the player. It waits for the doorway to clear before closing. Walking away during preparation cancels the load. After a visit the room unloads beyond 25 m. The closed gate protects the threshold until assembly finishes. A failed resource load restores the regular travel prompt.

The wider brick wings surround the same editable furniture layout at 75% horizontal scale and full height. The original local coordinates still drive online visitors, hiring and the return cart. Keep registration, rewards and quest progress on the existing server. The room shares Town's lighting, player, camera and following pet.

Rebuild the opt-in shell and woodwork with Blender by passing `-- --walk-in` after each generator's path. Keep the original GLBs for the standard route.

```sh
godot --headless --fixed-fps 60 --path . --script res://game/library/test_entrance.gd -- --town-stream --woods-full --ferry-stream --airfield-stream --library-stream
```

For the mast regression, approach the Airfield from Town, then return along X -34.3 toward Z -3. Look south from Z -10 while the Airfield is still loaded. The road should stay clear through field release. The standalone flight map keeps its complete ocean scenery.
