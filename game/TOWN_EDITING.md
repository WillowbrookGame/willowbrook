# Editing Willowbrook Town

Open `game/town_scenery.tscn` in Godot for fixed placements. It is the same scene used by `game/town.tscn`, not a separate preview. The scene tree groups landmarks by area.

- To move the tree by the second west-side driveway, select **Trees → Plot2DrivewayTree**, then move that parent. Its art and trunk collider are children. Do the same with named props such as village-green benches, nursery planters, and the scooter rack. Use the Move tool; scaling collision bodies is not supported.
- The original imported meshes remain instances. Move their placement roots, not the source models. The house numbers and notice-board panels move with their parents.
- Leave road, building entrances, driveways, ferry and playground route landmarks aligned with their current routes. Their gameplay anchors are maintained separately and are not moved by scenery edits. Where a structure spans several pieces, move the area root rather than leaving its collision or approach behind, and update and test the matching routes.
- The houses shown in the editor are starter exteriors. Save-driven exterior upgrades, NPCs, quests, weather, vehicles, and the ferry boat and gangway still run in code. The Community Garden sign is permanent scenery. The active chore marker guides players to the watering can and each bed.

- The **CommunityGarden** Blender kit is centered at (20, 0, 49). Its two solid bed fixtures and watering spots retain their original positions. Keep the center aisle open; only edit the starter quest coordinates in the shared job catalog if the approach moves. Rebuild the asset with `blender --background --factory-startup --python game/town_assets/willowbrook-community-garden/build_community_garden.py`. Pass `-- --blend /path/to/community-garden.blend` to get the editable model.

- Town signs use Blender-authored GLB instances named **SignArt**. Edit the adjacent Label3D for wording, or move the sign parent to move the face and lettering together. The signs add no lights or collisions. Rebuild the shapes with `blender --background --factory-startup --python game/town_assets/willowbrook-signs/build_town_signs.py`.

- The **Hills** group instances three original Blender ridge meshes. Move or rotate their scene roots outside Town's playable bounds, keeping the ferry's sightline open. Rebuild them with `blender --background --factory-startup --python game/town_assets/willowbrook-ridges/build_town_ridges.py`.

- Move **VillageGreen → VillageGreenFountain** to keep the model, ripple pool, and existing collider together. The pool ripples are visual only. Rebuild the GLB with `blender --background --factory-startup --python game/town_assets/willowbrook-fountain/build_willow_fountain.py`. To also save an editable Blender file, append `-- --blend /path/to/willow-fountain.blend` and keep it outside the Godot import tree.

- **VillageGreen → RecyclingBin** stays beside the northeast bench even when no cleanup task is active. Its **DropOffSpot** is the walk-up point for both cleanup routes. If you move it, update the two drop-off entries in `game/progression/web_tasks.json`; the Godot client reads that file directly. Run `node game/network/browser/sync-job-catalog.mjs` to regenerate the account server copy and its checksum. The paper and cup only appear as task props. Rebuild the three GLBs with `blender --background --factory-startup --python game/town_assets/willowbrook-cleanup/build_cleanup_props.py`.

- The ambient birds have two editable paths in `game/town_assets/willowbrook-birds/town_birds.tscn`. **VillageGreenLoop** keeps one bird close to the fountain; **RooftopLoop** sends the other over the shops. Keep the first and last curve points together and leave room for the wings. Run `res://game/test_town_birds.gd` after adjusting a route.

- Edit the security guard's **Patrol** markers in `game/town_security_guard.tscn` to change his destinations. Keep them on flat, connected ground, with consecutive stops close enough to navigate in a local patch. Between landmark stops the guard sometimes chooses a short detour around solid colliders. Purely decorative props do not affect the route. Run `res://game/test_town_security_guard.gd` after moving stops.

## Balloon festival

Run Town and walk toward the arcade. Each musical paving stone chimes and gets a star the first time you cross it. Play all eight in any order to lift the balloons and raise the rainbow. The path resets after the finale. Each player hears their own tune. The activity has no timer, input bindings, network messages, currency or saved progress.

The original models and street markings are built with `blender --background --factory-startup --python game/town_assets/jubilee/build_festival.py`. The builder uses one vertex-color material per mesh. The chalk spacing in the builder matches `STEP` in `music_walk.gd`. That script synthesizes the chime and observes the player position. Keep the keys clear of the crosswalk and the curb rails.

The runtime placements are in `game/town_assets/jubilee/festival.gd`. Existing orchard trees still follow the editable tree anchors. New trunks and garland posts have matching collision. Keep the home driveways, mowing area and ferry approach clear. The distant trees, flowers, clouds and balloons are decorative. The web build retains the existing antialiasing settings.

## Checks

After importing the project, verify the edited scene and its routes:

```sh
godot --headless --path . --script res://game/test_town_editor.gd
godot --headless --path . --script res://game/test_town_layout.gd
godot --headless --path . --fixed-fps 60 --script res://game/test_town_festival.gd
godot --headless --path . --script res://game/test_island_ferry.gd
godot --headless --path . --script res://game/home/test_home_routes.gd
godot --headless --path . --script res://game/activities/test_playground.gd
```
