# Browser account saves

Use the same account server and persistent account directory when rolling out a new Web build. Ship the matching client and server together. A server restart must reuse that directory. Disposable preview accounts are for tests only.

## Upgrading existing players

Have the player sign in once on the browser and site where they last played. The account client reads the former player-specific files for Balloon Climb, the backpack, the Snowbell garage and the Wildwater outfit. It imports each missing section into that account. An older device cannot replace a saved section. The skate quest merges progress under the existing account reset epoch. Skyhill and Jetpack Academy keep the furthest lesson and any earned license for each course. Existing flight gear also restores the qualifying licenses.

After the server confirms the save, the player can sign in on another device. A browser that has already discarded its only copy cannot supply that data. The migration leaves the old files intact. Browser session storage still holds the sign-in token.

## What persists

| Activity | Account data |
| --- | --- |
| Balloon Climb | Last named stage for automatic return, plus the highest unlocked flag for manual selection |
| Backpack | Collected samples and equipped item. Gear ownership comes from the store. |
| Snowbell | Garage parts, badges, best laps, cups, medals, difficulty, auto gas and audio settings |
| Wildwater | Outfit, checked against unlocked parts. The river server owns rescue progress and rewards. |
| Skate park | Parts, board, lesson, tricks, certificate and permit |
| Skyhill and Jetpack Academy | Lessons passed and licenses earned. The store checks confirmed licenses at checkout. |
| Scuba | Reef photos, active photo mission, framed subjects, aquarium fish and relics, Pebble checkpoints, rescued animals, shell pouch, prize case and Stars |

Balloon Climb saves both values in one account write. The optional `climbStart` field is the zero-based index of the stage’s first flag. It travels in the player's private welcome message and can move backward on a replay. The numeric `activitySaves.climb` value only increases. Existing checkpoints without a stage use the entrance for their highest unlocked flag. The first three stages begin at indices 0, 1 and 2. The remaining stages start at 3, 7, 11 and every fourth flag through 47. The final stage starts at Orbital Dock, before the summit.

The live cargo tow, current race and other round state stay with the current game. Native play still uses local saves.

## Recovery checks

The client sends changes immediately and keeps unconfirmed requests in memory across scene changes and automatic reconnects. Wait for **Saving…** to clear before closing the tab. **Save failed** indicates a rejected save. Check that the server matches the client and that its account directory is writable.

Run the following checks from the project root after importing Godot assets.

```sh
node game/network/browser/test_activity_saves.mjs
node game/network/browser/test_preview_accounts.mjs game/network/browser/standalone-runtime
node game/network/browser/test_skate_progress.mjs
node game/network/browser/test_flight_licenses.mjs
node game/network/browser/test_flight_gear_preview.mjs
godot --headless --path . --script res://game/network/browser/test_flight_license_client.gd
node game/network/browser/test_reef_photos_preview.mjs game/network/browser/standalone-runtime
godot --headless --path . --script res://game/network/browser/test_activity_saves.gd
```

For an end-to-end check, sign in to the Web export with a disposable account, change the equipped item, finish a lap and earn a checkpoint. Restart the server using the same account directory. Sign in from a fresh browser profile and verify those changes. Sign in as a second player and check that the first player's progress stays private.
