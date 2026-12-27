# Town waterfront

Open on WorleyDT with `& "$HOME\Open-Willowbrook-Waterfront.ps1"`. Use `-Area Skate` to start at the skate entrance. The preview launcher uses an isolated profile and opens the same waterfront as normal Town. The Island landing is unchanged.

The Town walk connects directly to the existing sidewalk using a single repeating 256 px original limestone texture. The pier art preserves the deck collision and exact existing boarding and departure sequence. The skate gate replaces only visuals, keeping the practice rail, ledge and entrance markers.

Launch with `-Probe` to check the texture, route markers and collision contract. The stock ferry and skate quest tests exercise normal Town with the art installed.

## Web bay water

Town's Web build uses a tiled highlight texture over vertex colors for depth, haze and the foam line. The texture scrolls across the bay over 112 seconds, then repeats at a whole tile boundary. The foam stays anchored to the shoreline. Native builds retain the original procedural shader. The island and underwater scenes use their own surfaces.

To rebuild after a change to the Town bay plane or palette, run this command from the project root after importing the art.

    godot --headless --script res://browser-preview/bake_town_bay.gd

Commit the generated `game/town_assets/ferry-waterfront/town_bay.res`. Check the water from both ends of the quay in Chrome and run `test_bay.gd`, `test_island_ferry.gd` and `test_ferry_clearance.gd`.
