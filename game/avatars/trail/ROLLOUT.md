# Willowbrook player character rollout

First release for the six [Character Studio presets](source/preview/kit.mjs). The game will show each character in their default look. Existing players can sign in normally and continue playing. They keep their names, account links, permissions, progress, possessions and saved choices.

## Who gets which character

Keep each existing profile's `character` value. Use this table to look up the model whenever the game displays a player. All seven special characters join the boys' group. The assignments keep Boy C as Finn and distribute the old choices across the six presets.

| Character | Existing saved IDs | ID for new profiles | Default look |
| --- | --- | --- | --- |
| Finn | `male-b`, `male-c`, `male-d`, `raider`, `soldier` | `male-c` | Shaggy hair, trail jacket, canvas shoes, sun hat, daypack |
| Kai | `male-a`, `male-f`, `alien`, `robot`, `worker` | `male-a` | Short curls, Team seven outfit, runners, Explorer pack |
| Leo | `male-e`, `male-g`, `knight`, `zombie` | `male-e` | Spikes, glasses, overalls, hiking boots, ball cap |
| Mia | `female-d`, `female-e` | `female-d` | Ponytail, Daisy dress, bow sneakers |
| Zoe | `female-a`, `female-c` | `female-a` | Puffs, hoodie, runners, beanie |
| June | `female-b`, `female-f` | `female-b` | Bob, sailor outfit, bow sneakers, Bear bag |

For example, a player with `robot` still has `robot` on the server. Updated clients show Kai to that player and their friends. A new player who selects Kai saves `male-a`. Both values work with the existing server and older clients. Older clients will show the previous artwork until updated.

## Implementation order

1. **Protect account compatibility.** Add a single roster definition and generate or validate the Godot and Family Desk mappings against it. Retain all 20 accepted IDs in the [server's account store](../../network/browser/standalone-runtime/world-store.mjs) and on the network. Keep the existing login, resume and save paths. A valid ID takes precedence over `presentation`. For missing or invalid IDs preserve the server's current fallback of `female-a` for feminine and `male-a` otherwise. Never write a replacement ID when displaying an avatar. Leave existing color and appearance fields intact.
2. **Prepare the default models.** Export six fixed looks into versioned Godot asset folders with import files and picker thumbnails. The current `build/` exports and ignored Studio source folder are insufficient for a clean game build. Check all 15 joints, 32 land animations, wrist attachments and seated poses. Prepare matching skate and dive variants, including sleeve reach, fin fit and tank clearance in place of backpacks. Keep the wardrobe editor, wearable ownership and store out of this release.
3. **Connect every player view.** Resolve the saved ID in the [avatar catalog](../catalog.gd) before choosing a model. Share the result with skating and scuba, which currently construct their own model paths. Apply [walk and run timing](ground_motion.gd) to all six at unchanged game speed. Use a packaged fallback in the same group on an asset failure and log the fault without changing the profile. Keep NPCs and paintball bots on their original models.
4. **Update the picker.** Show six named portraits on [Family Desk](../../../browser-preview/family-desk.js) for new players. Submit the accepted ID in the third column. Resolve old IDs to the same names when listing existing profiles. Keep account names separate from character names. No reselection or extra login step is required.

## Release checks

- Build from a clean checkout. Verify every accepted server ID appears exactly once, each new selection resolves back to itself, and every model, activity variant and thumbnail loads in the exported Web build.
- Run a disposable server with one test profile per old ID, plus missing, invalid and conflicting presentation cases. Compare the same saves under the current and updated releases. Check login, resume, reconnect, restart and creation of all six choices. Compare profile IDs, parent links, permissions, character values, Stars, homes, vehicles, pets, inventory and quests. Allow only expected gameplay and session changes.
- Connect two updated browser clients. Check what each sees in Town, home visits, paintball, fishing, vehicles, skating and scuba. Verify light input walks, full input runs and planted feet stay put. Test a cached older client for join compatibility. Check native offline defaults separately. Native multiplayer currently lacks the browser account's avatar field in its pose messages. Treat native peer identity as a separate compatibility check before promising parity.
- Rehearse rollback on test data. Earn progress in the updated version and create a new profile, then switch back to the previous server and Web build and verify both profiles still work.

## Deployment

Follow the [deployment guide](../../../deploy/DOCKER.md#updates-and-backups) on each hosted installation. Stop the service cleanly and privately back up `willowbrook-state`. Keep the previous server and matching Web export together. Pilot on one installation, confirm login, progress and multiplayer appearance, then update the others. Check whether browsers need to refresh cached assets.

Stop rollout on login failures, lost progress, missing models or inconsistent assignments. Roll back the server and Web export together while keeping the current data volume. Reserve backup recovery for confirmed data damage, since restoring an older save can discard new progress.
