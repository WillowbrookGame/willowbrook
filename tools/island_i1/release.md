# Shared world account package

Use Node 24, Godot 4.7.2 and the normal account build. Start from a clean
revision. The Windows account build and Linux Web build both call
`browser-preview/stage-shared-world.mjs` before Godot import. Both Linux
Paintball worker builders use the same staging step. Keep the repository
layout when copying source. The server needs the runtime modules and chart
files in `tools/island_i1`. Docker copies the allowlisted subset.

The export stamps the game shell with a digest of the seven chart inputs.
The ordinary account server checks that digest before opening the account
store. A mismatch fails startup. The digest identifies shared geometry only.
Keep the normal package checksums, update verification and matched worker.
A legacy shell or a dedicated classic build has no chart marker. Those
launches retain the earlier service defaults. Do not run `connected_preview.mjs`
as an account service. It creates disposable accounts.

Use the existing family launcher, state location, Family Desk, HTTPS,
Paintball and voice settings. The matching export enables the local-time
clock, ocean entry, surveyed moving jumps and travel on account servers.
Home Visits and neighborhoods retain their existing authorization switches.
The direct CLI needs `--enable-home-visits` and `--enable-neighborhoods`
for both features. Private HTTPS neighborhoods still require the Family Desk.
The container and managed launcher retain their neighborhood setting.

## Rehearsal

1. Run `node browser-preview/test-shared-world-package.mjs WEB_EXPORT` from
   the same revision. It uses only temporary accounts and a loopback server.
   The Windows release builder runs it automatically for the normal build.
   Check chart rejection, the old shell, a two-player charter and restart.
2. Verify the Linux worker project import and both Paintball floor tests.
   Keep the required voice preflight and media checks. Use disposable state
   for home permissions, saved progress and the full package rehearsal.
3. Open two real browsers on the plain URL. Before each login, bring the
   page to the foreground and wait for the new document and a visible sign-in
   form. A hidden tab can stall before its first Town frame. Check the welcome
   packet for `islandTravel`, `progress.openOcean`, `worldClock` and the
   configured home flags. Verify peer visibility, actual travel and reconnect.
4. Finish dives, settle rewards, dock, leave crews and return to Town.
   On the same origin, test `?shared-world=0`, `?classic=1` and the plain
   URL. These change the client route only. Separately rehearse restoring
   the previous complete package and its compatible disposable state.
   Never run an older writer against the only copy of newer saves.

## Chart changes

The committed `survey.json`, `coast.json` and `connected_routes.json`
are baked data from the W9 connected stage. Regenerate them together with
the [survey procedure](README.md#i9---connected-game-preview) when geometry
changes. Review the ocean grid against the new transforms. The server and
client use the same compact routes. Keep `routes.json` and its survey replay
paths outside the release. The original Jetpack texture is checked in beside
its GLB so a clean first import can resolve it before the editor extracts it.
