# Editing the Beauty Salon

The editor layout is in game/salon/room_layout.tscn. The local styling prototype reuses the right-hand chair and instantiates original Blender styling art at runtime.

- Regular local players hire on at the reception desk. The disposable preview starts already hired, near the chair.
- Work behind the chair. Select the physical brush, then sweep down all three long sections to gather a ponytail. Tie the requested bow at the base of the ponytail. A trim is a separate request: brush all three sections straight and snip each marked end with the scissors. Either finished request saves 1 Star locally. Steps can be resumed if you step away from the chair without leaving the room.
- Mouse and touch use the same world-space tools. On controller, move the cursor with the left stick or D-pad, use A for the tool, and B to step back.
- Rebuild the original GLBs with Blender in background mode using styling_art/build_styling_kit.py. Pass -- --blend PATH for the editable Blender source.
- Signed-in browser gameplay is unchanged in this first pass. The new shift does not pay account Stars until there is a server-side order path.

Preview checkout: from PowerShell on WorleyDT, run & "$HOME\Open-Willowbrook-Salon.ps1". Add -Verify for the playtest regression.
