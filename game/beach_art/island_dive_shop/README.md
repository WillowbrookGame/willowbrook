# Island Dive Co.
Original Blender exterior for the Beach facelift. The new shop mounts at the old lot and hides only its original artwork. The original solid walls and roof, portal, Dive Master, interior, charter and Reef route remain in charge of gameplay. The boardwalk spur is rendered just above the walkable sand.

There are three shared-palette mesh batches (3,371 triangles), two labels, no textures, and no added lights or collision. Build the binary glTF with Blender 5.3 using the neighboring generator.

Run the Beach facelift preview with -Area Dive. Add -Probe to check visual loading, the existing wall and roof rays, and clear entry, or -Capture for screenshots. The existing island boat and scuba route probes exercise the actual departure, Reef and return.
## Connected Island variant

The streamed ferry uses a wider shell fitted to the existing Dive Shop layout. Pass `-- --walk-in` after the Blender script name when rebuilding both `build_island_dive_co.py` here and `game/scuba/shop_art/build_dive_shop.py`. This writes separate walk-in GLBs. Keep the original solid storefront and indoor layout for the standalone route.

The Island controller starts assembling the interior when the player taps **Open Dive Shop**. The latch follows preparation progress while the doorway stays solid. Walking away during preparation releases the partial load. A completed shop stays resident until the door closes and the player is more than 26 m away. The Library and Dive Shop share swing timing and shoulder camera guidance. The door swings away from the player. Walking across the threshold changes the multiplayer zone while the same player and camera stay active. The animation runs locally. Other players become visible in the same zone. Leaving the shop for a dive still uses the existing boat and Reef route.

Run `godot --headless --fixed-fps 60 --script res://game/test_dive_door.gd -- --ferry-stream --woods-full --town-stream` from the project directory to check the door and return trip.
