# Town backpack prototype

In Town, press **I**, **Y** on an Xbox-style controller, or tap **Backpack**. Pick up the Field Notebook and Garden Seeds near spawn with the ordinary Interact control. The Backpack has a 12-slot icon grid. A stack uses one slot and shows its quantity. Tap an item icon or navigate with the arrow keys or D-pad, then press **Carry**, **Enter**, or **A**. **Put Away** clears the carried item without removing it. The backpack is available on foot. Owned flight gear uses **Equip** instead of Carry. See [Personal flight gear](FLIGHT-GEAR.md).

Desktop saves the backpack in the local Town profile. Browser accounts save sample pickups and the equipped slot on the server. The game derives sample quantities from the catalog and gear ownership from the store receipt. A legacy backpack can supply pickups and selection on first sign-in with the updated build. Fishing catches remain in their existing bag.

To verify the real Town controls and save/load, start a fresh APPDATA or XDG_DATA_HOME folder containing `backpack-fixture-` and run:

```text
godot --headless --fixed-fps 60 --path . --quit-after 1200 -s res://game/inventory/test_backpack.gd
```
