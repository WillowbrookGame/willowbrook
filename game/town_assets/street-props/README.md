# Town street furniture preview

Open on WorleyDT with `& "$HOME/Open-Willowbrook-Street-Props.ps1"`. The preview starts beside Sunny Café in a separate local profile and uses the merged Town roads. It does not change normal game entry or require the family server.

This expands the Café-to-Bank route across downtown, adds wayfinding and bike racks at the Library, Town Store and Arcade, and uses fewer lamps around residential corners. The same lamp model is used in the Village Green. Original street names are preserved in the replacement posts. Only superseded sign and lantern visuals are hidden.

Ten block-local, opaque Blender batches use the same vertex-color material. No live lights, shadows, collisions, or parking and skating changes were added. The generator writes a placement audit consumed by the preview. Run the launcher with `-Probe` to check ground, shop entrances, driveways, hidden originals and curb rails. `-Capture` records gameplay views and matching desktop render counters with and without the props.

Regenerate with Blender in background mode using `--python-exit-code 1 --python game/town_assets/street-props/build_street_props.py`.
