# Skate park map: editing and playtesting

- Open `game/skatepark/skatepark_layout.tscn` to move props, obstacles, and markers. Run `game/skatepark/skatepark_preview.tscn` with F6 to walk the park. WASD/arrows move, right-click or C toggles mouse look, Esc releases it, Space hops, and R resets to the entrance.
- The practice pad, street lines, half-pipe court, drained pool, and spectator area are separate editable groups. Existing Kenney ramps, rails, and half-pipe use baked collision matching the visible mesh. To move an obstacle, move its top-level node, not its Art or Collision child alone. If an obstacle's scale needs changing, keep the art and collider at the same uniform scale.
- The half-pipe uses two mirrored transitions and a separate flat bottom. The irregular drained pool is a standalone Godot scene under `pool/`. Move the pool as a unit or adjust the dimensions/profile in `author_pool.gd` and rebake with `godot --headless --path . --script res://game/skatepark/author_pool.gd`. If you change the outer deck dimensions, adjust the adjoining ground tiles. Verify the deep-end route and shallow walk-out still work. Keep the preview root's Void Reset Y below the lowest playable surface.
- `Arrival` has markers for the Town return, gate, quest giver, and workbench. `FutureConnections` holds candidate challenge spots and a path to expand the park later. Those markers do not implement gameplay.
- This is a standalone layout preview. It intentionally does not appear in Town, modify Town's existing recreation props, add skate handling, or grant access to any player. The planned access quest starts at the gate NPC: each player finds the deck, trucks, and wheels, builds their own board at the workbench, and permanently unlocks the park. Smaller park unlocks are a later pass.

Use the project's normal Godot version and import the checkout first. Headless smoke test from the project root:

```text
godot --headless --path . --script res://game/skatepark/test_skatepark_layout.gd
```
