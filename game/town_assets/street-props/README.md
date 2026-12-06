# Café-to-Bank street furniture preview

Open on WorleyDT with `& "$HOME/Open-Willowbrook-Street-Props.ps1"` (starts beside Sunny Café in a separate local profile; no server required). The walk crosses downtown and ends beside Willow Bank. This preview is intentionally not wired into the normal game.

Four authored Blender meshes share one opaque vertex-color material. The lanterns are decorative with no live lights or shadow rendering. Racks sit off the main sidewalk line. The new cross-blade posts keep both existing street names, and the two Village Green lamps use the same model as downtown. The preview hides only the superseded visual nodes. No collision, parking, grinding, entrance, or other navigation changes are authored.

Regenerate the GLB by passing `--python game/town_assets/street-props/build_street_props.py` to Blender in background mode. Launcher `-Probe` checks the exact scene and draw surface budget. Launcher `-Capture` records five scene views.
