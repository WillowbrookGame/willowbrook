# Sunny Cafe

The physical kitchen is in the left rear of Sunny Cafe. Talk to the barista
and choose **Start kitchen shift**, then walk around the right end of the left
counter and use the highlighted prep station. The view changes to a prep camera
in the same room. A customer walks in from the door and orders at the counter.

Drag the butter and cheese onto the board, add the top slice, and put the
sandwich in the skillet. Drag the spatula over the skillet once the first
side is golden. Finish the second side, drag the toast to the plate, then
click or tap the plate to serve (aim and tap A on controller). The cook turns
from the skillet to hand it to the customer, then turns back. Drag overdone
toast to the scrap bowl. Smoke and a Flip now / Plate now prompt warn you
three seconds before it burns; the existing six-second golden window is unchanged.
Every customer has a visible 38-second countdown,
including the first. Cooking and the countdown pause
when you step away. Each correctly served order pays 2 Stars immediately.
Missed orders don't pay and never deduct Stars. Customers keep coming until
players choose **End shift** at the barista; Stars already earned stay saved.

Orders are shuffled and may repeat. Tap the stockpot, skillet, or lemonade pitcher to switch
stations (aim and tap A on controller). Tomatoes can go in the pot before a soup
customer arrives, and the batch simmers even while you use the skillet. One pot
fills three bowls. Ladle into the bowl when ready and tap it to hand it over to a
soup customer. The stockpot keeps leftovers between orders. Both meals still
pay 2 Stars. For lemonade, drag the pitcher to the glass, then tap the glass to
serve. This no-cook order also pays 2 Stars. Combo customers get 52 seconds and
want both the sandwich and soup, in either order. They pay 3 Stars only when
both dishes arrive. The guidance circles
stop after the first successful handoff of each recipe and do not return when
you start another shift.
The desktop playtest saves pay to the local wallet; the online version remains
practice until server-authoritative payouts are available.

Use mouse or touch to drag, or move the controller cursor with the left stick
while holding A. Escape, B, or **Step away** restores the normal walking view
in the same spot. The old Cafe job and snack-tray activity are retired. The
other three starter activities still unlock town jobs. The 2D cooking prototype
remains in the barista menu as unpaid practice.

The counter kit is modeled with Blender and checked into the repo as GLB.
To regenerate it, run `blender --background --factory-startup --python game/cafe/kitchen_art/build_kitchen.py`.

    godot --headless --fixed-fps 60 --path . --quit-after 10000 -s res://game/cafe/test_cafe_world.gd
