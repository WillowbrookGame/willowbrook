# Willow Bank play-cash preview

A native-only playtest at the original front-left work station. The teller, seating, hiring, home loans, and ordinary signed-in/native Bank are unchanged.

Sort six stamped coins, then make a customer's change. Pick coins or bills from their 3D trays, use Undo last if needed, and select Give back when the change is exact. Amounts are integer cents, including $1 and $5 bills; several combinations are accepted. No timer. The station awards the existing Bank class rate once for each completed round to the isolated preview save.

Mouse/touch: select the objects directly. Controller: D-pad/stick, A to select, X to put a held coin back, LB to undo, B to step back. Keyboard: arrows, Enter/Space, Backspace, Escape.

Blender 5.3 source and glTF output are under coin_art.

The counter uses a perspective camera looking across the real Bank room. Cash and trays are clicked directly in the world; the customer drops their payment on the receipt and reaches for the sliding change tray. Rebuild the walnut cabinet and receipt with `coin_art/build_counter.py` in Blender.
