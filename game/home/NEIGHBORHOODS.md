# Housing neighborhoods and capacity

The six existing Town homes retain their IDs, door locations and saved state.
The hosted browser code now resolves those addresses from one catalog. No save
migration, player-cap change or extra claimable lots are enabled in this slice.

## Walkthrough preview

Open `game/home/neighborhood/neighborhood_preview.tscn` and press F6 after
importing the project. Use WASD or the arrows to walk and right-drag to look.
Edit `neighborhood_block.tscn` for the green and layout, or `neighborhood_lot.tscn`
for the shared starter lot. Do not renumber the eight lot IDs. This preview does
not claim homes, connect to the server, or write saves.

## Next slice: seventh home

- Reuse the editable Godot neighborhood block: two rows of four lots around a
  small green, each with named door, safe exit, mailbox and yard markers.
- Keep the home ID separate from its address (zone, block, lot). Add the server-side
  assignment and save schema together with the playable scene. Keep existing
  home IDs, owners, mortgages, furniture, locks, yards, pets and pending deliveries.
- Make the Bank, My Home and Visit a Friend use server-provided addresses. Load
  only the block being visited. Scope outdoor presence to the specific block,
  and return players to the correct door after an interior visit.
- Test a backed-up legacy fixture, two simultaneous claims, seventh-home visit
  and exit, and a fresh login after a server restart. Open the next block when
  all eight lots are assigned; never move existing owners to make space.

## Release test: simulated players

Run against a disposable server and save directory, never a family instance.
Drive the regular browser WebSocket protocol using distinct test accounts.
Start with 6, 12 and 16 concurrent players; once the connection cap is configurable,
also try 24 and 32. Use a crowded Town run plus a run spread across Town and
multiple neighborhood blocks. Include movement, zone changes, housing visits,
save acknowledgements and reconnects. Record CPU, memory, update delay, outbound
traffic and save/reconnect errors. Set the recommended cap from measured results
with headroom; these counts are test targets, not capacity promises.

Run one real tablet alongside the simulated players for FPS, input responsiveness
and reconnect checks. Keep account limits and minigame room sizes separate from
the server concurrency setting.
