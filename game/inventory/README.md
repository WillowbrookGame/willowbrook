# Town backpack prototype

In Town, press **I**, **Y** on an Xbox-style controller, or tap **Backpack**. Pick up the Field Notebook and Garden Seeds near spawn with the ordinary Interact control. The Backpack has a 12-slot icon grid. A stack uses one slot and shows its quantity. Tap an item icon or navigate with the arrow keys or D-pad, then press **Carry**, **Enter**, or **A**. **Put Away** clears the carried item without removing it. The backpack is available on foot. Owned flight gear uses **Equip** instead of Carry. See [Personal flight gear](FLIGHT-GEAR.md).

This prototype saves item counts, one carried item, and one-time pickup flags. Desktop uses the existing local Town profile; browser saves are local to the browser and separated by signed-in player. The browser relay keeps flight-gear purchases and the Star balance on the account. Sample pickups and the equipped slot still live in the local backpack. Fishing catches remain in their existing bag.

To verify the real Town controls and save/load, start a fresh APPDATA or XDG_DATA_HOME folder containing `backpack-fixture-` and run:

```text
godot --headless --fixed-fps 60 --path . --quit-after 1200 -s res://game/inventory/test_backpack.gd
```
