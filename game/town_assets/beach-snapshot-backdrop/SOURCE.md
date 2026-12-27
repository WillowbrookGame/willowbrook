# Beach viewed from town

Rendered locally from the actual Willowbrook beach scene on 2026-11-18, using a separate guest-only browser with no account, saves or network session. No player information or UI appears in this image. The return-town backdrop was hidden during capture to avoid recursive scenery.

Capture: 1536 x 768 PNG with transparency; camera (0,12,64), look-at (0,0,-5), 66-degree vertical field of view. Derived from the game's existing licensed beach assets; their original notices still apply.

Town displays this as one static plane. The actual beach remains separately loaded.

Captured again for the world tree refresh using browser-preview/capture_coast.gd and a disposable offline Godot profile. The opposite postcard, guest avatar, and moving ferry are hidden in both renders.

## Town backdrop bake

The PNG is the original source. The local `.gdignore` keeps it out of the exported pack. From the project root, rebuild the material after updating the capture.

    godot --headless --script res://browser-preview/bake_town_backdrop.gd

The bake keeps the original horizontal resolution and the vertical band sampled by Town, including a row of padding on each side for filtering. It applies the haze and edge fades once and writes a lossless texture inside `game/town_assets/ferry-waterfront/town_beach.res`. Commit the generated resource with any source changes. No bake runs during play.

Keep the unshaded material double-sided with sRGB vertex color and texture repeat off. These settings let it reuse Town's transparent text programs on Web. Check the first camera turn as well as the fade at both ends of the beach if changing the material. The animated bay and the playable island have separate assets.
