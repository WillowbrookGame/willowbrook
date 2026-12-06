# Editing the Beauty Salon

The editor layout is in game/salon/room_layout.tscn. The styling shift reuses the right-hand chair and instantiates original Blender styling art at runtime.

- Players hire on at the reception desk. The disposable preview starts already hired, near the chair.
- Work behind the chair. Select the physical brush, then sweep down all three long sections to gather a ponytail. Tie the requested bow at the base of the ponytail. A trim is a separate request: brush all three sections straight and snip each marked end with the scissors. Either finished request saves 1 Star. Steps can be resumed if you step away from the chair without leaving the room.
- Mouse and touch use the same world-space tools. On controller, move the cursor with the left stick or D-pad, use A for the tool, and B to step back.
- Rebuild the original GLBs with Blender in background mode using styling_art/build_styling_kit.py. Pass -- --blend PATH for the editable Blender source.
- On the signed-in browser game, a supporting server confirms each order and saves the Star to the account. It retires the old timed Salon shift without changing earlier earnings or hiring.

Preview checkout: from PowerShell on WorleyDT, run & "$HOME\Open-Willowbrook-Salon.ps1". Add -Verify for the playtest regression.
