# Town backpack prototype

In Town, press **I**, **Y** on an Xbox-style controller, or tap **Backpack**. Pick up the Field Notebook and Garden Seeds near spawn with the ordinary Interact control. Choose an item and press **Carry**, or **A** on controller. **Put Away** clears the carried item without removing it. The backpack is available on foot; it does not add jumping, tool use, trading, or Town flight.

This prototype saves item counts, one carried item, and one-time pickup flags. Desktop uses the existing local Town profile; browser saves are local to the browser and separated by signed-in player. No Stars changes, purchases, cross-device sync, or multiplayer item displays are included. Fishing catches remain in their existing bag.

To verify the real Town controls and save/load, start a fresh APPDATA or XDG_DATA_HOME folder containing `backpack-fixture-` and run:

```text
godot --headless --fixed-fps 60 --path . --quit-after 1200 -s res://game/inventory/test_backpack.gd
```
