# Editing a Home interior

Open one of the fixed shells in Godot:

- [Starter](layout_starter.tscn): one room.
- [Cottage](layout_cottage.tscn): two rooms.
- [Family](layout_family.tscn): three rooms.

Each shell is used by the same [Home scene](room.tscn) for all six plots. Move a named fixture such as `Room1/BackWall` rather than its `SolidBody` child so the collision moves with it. Keep room origins, floors, the front doorway and the partition openings aligned with the existing placement coordinates; changing that contract also requires changes to progression and furniture placement.

Each house has one closed front door derived from its exterior. Press the normal
interact control from the doormat to exit. Interior rooms connect through open
passages. The entry and its doormat remain clear of furniture; the closed door
hides with the front wall in the decorator's cutaway view.

Saved furniture, pets, placement previews and guest state are created in play. Do not put any player's furnishing or save into these scenes.

The door prepares the shell, saved decorations and aquarium. Keep the toolbar, decorator camera and [furniture editor](furniture_editor.gd) out of the door resource queue and out of room preloads. On the first owner request, [the room](room.gd) loads those scripts in stages on Web. Closing the panel cancels pending setup. Reopening reuses the tools for the lifetime of this room. The scripts still ship in the Web pack.

Visitors can see the saved layout without creating the editor. Placement, inventory and wallpaper changes continue through the room’s existing server commands. Test the first guest opening, the owner's first **Decorate your home**, and reopening separately when profiling.

After importing the project:

```sh
godot --headless --path . --script res://game/home/test_home_routes.gd
node game/network/browser/test_home_visits_preview.mjs
```

## In-game home decorating

Stand in the room you own and choose **Decorate your home**. Select
**Unpack free set** once for a wardrobe, a reef aquarium and nine other pieces. The palette
shows stored quantities and placed items separately; selecting a piece or
dragging a preview never saves a move. Confirm with **Place** or **Save
move**. **Put away** returns a placed object to storage. **Done** drops the
current preview. Walk up to a placed wardrobe in normal room mode to change
outfits when the wearables module is available.

Drag with a mouse or finger. Quarter steps cover the interior and the
last step reaches the inside wall face, allowing for rotation. The mint
outline shows the footprint and front. A red outline explains what blocks
a move. Keep passages and the player clear. Rugs can lie under furniture.
You can put small decor on a table or shelf. Move or pack decor separately
before moving the supporting piece.

Right-drag or use **View <** and **View >** to orbit; use the wheel or
**+ / -** for zoom. On keyboard, arrows nudge, R rotates, brackets cycle
and Enter confirms. On a controller, use the D-pad to nudge, shoulders to
cycle, X to rotate, A to unpack or confirm, Y to switch between furniture
and wallpaper, left stick click to put away, right stick click to change
surface and B to close.

At the General Store counter, choose **Wallpaper** to buy a pattern once
with saved Stars. In the home editor, **Wallpaper** gives you a live preview
of every design; **Apply** puts an owned pattern on the current room's walls.
Switching rooms or homes does not require buying it again. **Home** keeps door, pet and
yard options together. Close the editor and walk to the next room to edit
it. Guests only see committed decor and wallpaper, never the owner's
inventory, wallet or previews.

## Reef aquarium

The free set includes one aquarium. Owners who opened it before the aquarium update will find the tank in storage. In **Furniture**, choose **Reef aquarium**, point the arrow into the room and select **Place**. Leave the editor, walk up to the glass and choose **View reef aquarium**.

- **Fish** lets you choose how many of each species to display. Each Dive Shop photo assignment adds one fish to the collection, up to three each of five species. Until you customize the tank, it shows your whole school. **Feed fish** brings them to the surface.
- **Treasures** has five positions. Cycle through an empty space, three starter decorations, five survey relics, four Falling Cargo finds and the gear and trophy earned from Pockets. Each model can appear once. Displaying an item at home leaves it in your Dive Shop collection.
- **Light** starts with Lagoon, Sunset and Moonlight. Log six dives for Kelp forest and twelve for Starry lagoon. Preview both in the [Dive locker](../scuba/UNDERWATER_WORLD.md#6--give-families-reasons-to-return). **Save** applies the preview. **Cancel** discards it. Your layout follows the aquarium into storage and back.
- When home visits are enabled, visitors can inspect the live display. The server shares the saved layout only. Guests cannot see your unsaved changes or edit or feed the tank.

To run input, placement, persistence and guest regressions after importing:

```sh
godot --headless --path . --script res://game/home/test_home_decorator.gd
godot --headless --path . --script res://game/home/test_home_aquarium.gd
node game/network/browser/test_furniture_progress_preview.mjs game/network/browser/standalone-runtime
node game/network/browser/test_home_visits_preview.mjs game/network/browser/standalone-runtime
```
