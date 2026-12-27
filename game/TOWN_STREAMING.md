# Visual streaming across Town

This prototype branches from the Ember Camp build at `573d1c7`. Append `?woods-trail=1&town-stream=1` to a local Web preview, or pass `-- --woods-trail --town-stream` to Godot. The switches work independently. Omit the streaming switch to instantiate all original placement models.

## What changes

- The editor shows original models at the 52 placement nodes in `town_scenery.tscn`. Keep the script and model path on each placement when moving it. Only use unanimated, opaque visual models without collision or interaction nodes.
- At launch, detailed placements within 30 m of the default spawn are built first. The camera then requests detail within 34 m. Detail remains until 43 m to avoid repeated work around the boundary. Each frame can load one closest placement and release one distant placement. The lower-cost mesh stays available during a swap.
- The six starter homes, community garden and nursery switch fixed trim visibility. House paint, nursery windows, interactions and physics stay live. Other active systems and the skyline stay resident. Smaller labels use a 42 m range with a 3 m margin.
- The standard Web pack includes both the original models and the distance cache. Local instantiation uses synchronous Godot loads. Very fast travel can briefly show distance art up close. This does not implement network streaming or guarantee lower graphics memory.

## Rebuild and verify

Use the same Godot version as the project. After changing a model, run the bake in the imported project, check for errors, then commit the rebuilt resource with the model. The bake preserves model coordinates and normals, combines opaque colors, and omits small garden faces. Runtime roof collision continues to use the existing roof cache. Missing distance or roof caches fall back to full art.

```sh
godot --headless --script res://game/bake_town_distance.gd
godot --headless --fixed-fps 60 --script res://game/test_town_stream.gd -- --town-stream
godot --headless --fixed-fps 60 --script res://game/test_town_editor.gd -- --town-stream
godot --headless --fixed-fps 60 --script res://game/trees/test_world_trees.gd -- --town-stream
godot --headless --fixed-fps 60 --delay-msec 3 --script res://game/firefly/test_crossing.gd -- --town-stream --woods-trail
```

The crossing check allows time for audio playback to finish during accelerated simulation. Check both flags together using a disposable local player. Visit the ferry, Green, both residential streets, arcade and playground. Walk through the arch, turn left to Ember Camp and return facing Town. Check roof edges, signs and tree crowns when reversing. Recheck painted houses, flight, driving, multiplayer and peak process memory before considering release.
