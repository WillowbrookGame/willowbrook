# Willow Bank play-cash preview

The front-left Bank work station replaces the old timed route in native play and signed-in builds with coin counter support. The teller, seating, hiring and home loans are unchanged.

Sort six stamped coins, then make a customer's change. Pick coins or bills from their 3D trays, use Undo last if needed, and select Give back when the change is exact. Amounts are integer cents, including $1 and $5 bills; several combinations are accepted. No timer. The station awards the existing Bank class rate once for each completed round to the account, or the local save in native play. It never shows the answer, only the price, what the customer paid, and the amount in the tray.

Mouse/touch: select the objects directly. Controller: D-pad/stick, A to select, X to put a held coin back, LB to undo, B to step back. Keyboard: arrows, Enter/Space, Backspace, Escape.

Blender 5.3 source and glTF output are under coin_art.

The counter uses a perspective camera looking across the real Bank room. Cash and trays are clicked directly in the world; the customer drops their payment on the receipt and reaches for the sliding change tray. Rebuild the walnut cabinet and receipt with `coin_art/build_counter.py` in Blender.
