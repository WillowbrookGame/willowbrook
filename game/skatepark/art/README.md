# Willowbrook summer skate park

Enter the park from Town to meet Riley at the Board Shop and start the board quest. The playable scene is in [skatepark_preview.tscn](../skatepark_preview.tscn). It applies the summer art to the editable layout at runtime.

![The Town entrance and Riley at the Board Shop](screenshots/entry.webp)

![The street plaza and half-pipe](screenshots/plaza.webp)

## Offline preview

Run [skatepark_summer.tscn](skatepark_summer.tscn) with F6 in Godot 4.7.2. It inherits the playable scene and adds the following review controls. No profile, permit or character selection is needed.

Press **1** for the gate, **2** for practice, **3** for the street rail, **4** for the half-pipe, **5** for the pool or **6** for West Street. Each shortcut sets you down on foot. **F1** hides or restores the controls.

**E** gets on or off the board. Use **W** to push, **A/D** to steer, **S** to brake, **Space** to ollie and **G** to grind. Use right click or **C** for mouse look. **R** resets. More tricks are in [the park guide](../EDITING.md).

## Art and geometry

- `park_art.gd` attaches scenery to local instances and dresses the existing skate kit by overriding materials. The riding surfaces, rail paths, camera collisions with solid props and bench interaction points stay in the original layout. The camera can see beyond the invisible end of the entrance path.
- The three SVGs are original vector artwork. The Blender source builds the original GLB props in metres with baked vertex colours, including the background groves and flags. Run `blender --background --factory-startup --python game/skatepark/art/build_park.py` with Blender 5.3 and reimport in Godot to regenerate. Keep the project's existing tree palette import hook enabled.
- The shaders rely on the original Mini Skate local coordinates and palette UVs for the ramps and rails. Existing asset credits are in [Third-party art](../../../THIRD_PARTY_ART.md). The scenery is decorative. The parts hunt, workbench interaction and permit lesson still require entering through Town. Both sides of the five mounted signs share one enamel plaque, with lettering fitted at runtime. The visible entrance path meets the plaza edge, while its collision stays unchanged.
- Run `godot --headless --path . --fixed-fps 60 --script res://game/skatepark/art/test_park_art.gd` after import to compare collision shapes and transforms with the editable layout, visit all six stops, and check mounting and HUD controls.
