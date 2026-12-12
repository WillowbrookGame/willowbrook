# Willow Library exterior

Original Willowbrook library modeled in Blender. Rebuild with `blender -b -P game/library/exterior_art/build_willow_library.py`. Add `-- --save-blend` for the editable model in the ignored art-source folder.

The clay-brick building, arched reading-room windows, stone entry and blue clerestory replace only the stock exterior. The existing entry, exit, librarian delivery handoff, shelving, class desk, and saved payouts are unchanged. The small book return is scenic.

Town includes explicit main-roof, clerestory and parapet colliders. When carrying these assets into the Christmas flight branch, skip generic roof baking for the Library and check both low approaches and roof landings.

On Windows, run `& "$HOME\Open-Willowbrook-Library-Exterior.ps1"`. Add `-Aerial` for the alternate view or `-Probe` for the physical roof and door tests.
