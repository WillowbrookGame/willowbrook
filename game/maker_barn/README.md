# Maker Barn

The open red barn stands beside Scooter Parking. From the regular Town spawn, face west and walk toward the big gear over the cross-braced doors. Step up to the table and press **E** or tap **Marble run**.

- Push **GO** or press **Space**. Tap during the tracking shot to see the whole workbench. Watch where the marble stops.
- Pick a piece from the tray, then tap an empty square or drag the piece there. Tap an existing rail to turn it. Use **Remove** or right-click to take it out. The marble starts at the upper left, moving right. The checkered cup accepts either approach.
- **Reset** or **R** returns the marble without changing any pieces. The sample is missing one straight in its middle row.
- Tap **Clear** twice to start fresh. On the empty table tap **Starter** twice to recover the sample. **Leave**, **E** or **Esc** returns control to the player.

## Shared playtest

Use two disposable accounts on the same local browser preview. Walk both players to the bench. Take turns placing, turning and removing pieces, then launch from either side. Check that both see the same gap, fix it and reach the cup. Leave while the other player is editing and come back. The preview server keeps one board in memory until it stops. Native solo keeps a board for the current Town scene.

The server accepts a single edit against a particular board revision and sends the board and elapsed launch time to nearby players. Each client traces the same connected centerlines and samples the marble by elapsed time. The server stores no saved designs. The shared board layout and Town coordinates are in [maker_barn.json](../network/browser/maker_barn.json).

## Checks

After importing the project, run these from the repository root with the Godot console executable and Node.js.

```sh
godot --headless --path . --script res://game/maker_barn/test_maker_barn.gd
node game/network/browser/test_maker_barn.mjs
```
