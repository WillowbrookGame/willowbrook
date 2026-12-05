# Sunny Cafe

The physical kitchen is in the left rear of Sunny Cafe. Talk to the barista
and choose **Start kitchen shift**, then walk around the right end of the left
counter and use the highlighted prep station. The view changes to a prep camera
in the same room. A customer walks in from the door and orders at the counter.

Drag the butter and cheese onto the board, add the top slice, and put the
sandwich in the skillet. Drag the spatula over the skillet once the first
side is golden. Finish the second side, drag the toast to the plate, then
drag the plated meal to the customer. Drag overdone toast to the scrap bowl.
The first customer waits; the following orders have patience. Cooking pauses
when you step away. The shift is local practice and does not affect Stars.

Use mouse or touch to drag, or move the controller cursor with the left stick
while holding A. Escape, B, or **Step away** restores the normal walking view
in the same spot. The old paid Cafe job is retired. The 2D cooking prototype
remains in the barista menu and the town's separate cafe starter activity is
unchanged.

The counter kit is modeled with Blender and checked into the repo as GLB.
To regenerate it, run `blender --background --factory-startup --python game/cafe/kitchen_art/build_kitchen.py`.

    godot --headless --fixed-fps 60 --path . --quit-after 3200 -s res://game/cafe/test_cafe_world.gd
