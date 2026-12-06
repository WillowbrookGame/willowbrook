# Willowbrook family voice pilot

Voice is independent of the game transport. It works across maps and is off by
default. The only supported client for this pilot is the Web export. On an
enabled account, click **Join Voice**, approve the browser mic prompt, then
talk and listen hands-free. **Mute Mic** stops capture when supported by the
browser/SDK; **Leave Voice**, sign-out, lost game connection and page exit stop
and disconnect the mic. Switching tabs mutes locally; returning does not
automatically unmute. No recording, transcription, camera or screen sharing.

## Disposable local test

- Build the Godot Web export as usual. Get **livekit-client 2.26.2** from npm
  (`npm pack livekit-client@2.26.2 --ignore-scripts`) and unpack the archive
  into a disposable directory. Run
  `node browser-preview/stage-voice-sdk.mjs <unpacked-package-directory> <web-export-directory>`.
  This verifies and copies only the browser bundle and its license, not the
  source map or arbitrary package code. The browser never loads a CDN script.
- Run `node game/network/browser/test_family_voice.mjs`.
- For the real media smoke, run
  `node game/network/browser/test_family_voice_media.mjs <web-export-directory> <playwright-index.mjs> <livekit-server> <chromium>`.
  Set WB_VOICE_LOAD=1 to add fourteen lightweight audio listeners to the two full game browsers.
  It uses new disposable accounts, a loopback-only relay and synthetic browser
  microphones, not the public game or a human microphone. Do not point it at
  a production relay.

## Production preflight (separate go/no-go)

Use the normal Willowbrook link and accounts. Keep access restricted to the
operator-approved room membership and off until a scheduled pilot window.
Select and approve the relay first; the relay processes live voice and sees
the in-game nickname, not passwords or gameplay state. Do not activate
recording/egress or transcription for the test. Review applicable privacy
settings before enabling for children. Never paste keys into chat or the
policy file, or publish them with the game. Use the service’s protected
environment to supply `WILLOWBROOK_VOICE_URL` (exact `wss://` origin),
`WILLOWBROOK_VOICE_KEY`, and `WILLOWBROOK_VOICE_SECRET` (32+ characters).
Start with the optional `--voice-policy /absolute/path/voice-policy.json`
argument. Keep the policy outside the Web root, separate from account data,
readable by the game service and writable only by the operator. Example:

```json
{"version":1,"enabled":false,"rooms":{"family_room":["pilot_one","pilot_two"]}}
```

### Docker Compose / Dockge

Use your own relay hostname and API key (the key is an identifier, not the
secret). Put the previously shown policy in `policy.json` and the relay
secret alone in `relay-secret`, in one private directory **outside** the
checkout and the Web export. Keep both files readable by the game container
user (UID 1000) but not other users, and keep the policy writable only by the
operator. Mount the directory, not individual files, so atomic policy
replacement is visible to the running game.

```sh
export WILLOWBROOK_VOICE_CONFIG_DIR=/absolute/path/to/private/voice
export WILLOWBROOK_VOICE_URL=wss://voice.example.net
export WILLOWBROOK_VOICE_KEY=your_relay_key_id
docker compose -f compose.yaml -f compose.voice.yaml up -d --build
```

For a private LAN HTTPS install, include `-f compose.https-lan.yaml` before
the voice override and choose a relay address that all players can reach and
whose certificate they trust. A direct Node launch may also set the absolute
`WILLOWBROOK_VOICE_SECRET_FILE` instead of storing the secret in its environment.
Never use the local test key or package a real policy or secret with a release.

Change the file atomically to enable. Disable by atomically replacing it
with the same policy and `"enabled":false`. Valid room names and usernames
are 3–20 characters (lowercase letters, digits, underscore, or hyphen).
At most 16 accounts per room. Invalid, missing, duplicate, or oversized
policies fail closed. This pilot uses an operator allowlist, not a new
Parent Desk interface. A signed-in game socket gets a 45-second,
room-bound microphone-only join token. The browser renews its voice lease
over the current game connection. The live switch, removal from the room,
or loss of the game lease stops the client mic and requests removal of the
participant from the relay. Removing or moving an account also retires its
previous relay room for everyone. Remaining members use **Join Voice** to
enter the replacement room; an earlier credential is scoped to the retired
room and cannot authorize access to current family audio. This is room
isolation, not global token revocation at the relay. Turning voice off
retires every active room. The game stays connected throughout, and no
save migration is introduced. Preserve account state during code rollback.

## Optional: manage voice in Parent Desk

After configuring a trusted relay, the server operator may add a
`deskRoom` to the existing policy. This opens the per-player **Voice Chat**
switch on Parent Desk player cards. Use the current pilot room name as
`deskRoom` if the owner's household should share that existing room:

```json
{"version":1,"enabled":true,"deskRoom":"family_pilot","rooms":{"family_pilot":["previous_pilot_player"]}}
```

Use `"rooms":{}` if there are no existing operator-assigned players. A
player without an explicit setting or prior operator assignment stays off.
A parent's switch affects only players already on that parent's roster.
The operator's existing room assignments still apply unless overridden by
a player's explicit **Off**. Invited parents' newly opted-in players use
separate household rooms and do not automatically share with the owner
or each other. The effective limit remains 16 per voice room; Play
suspension and password reset still prevent voice access. Turning off voice
does not affect text chat, the game session, or player progress. The
operator's `enabled:false` always takes precedence and turns voice off
for everyone without clearing their preferences.

Local regression: `node game/network/browser/test_family_desk_voice.mjs`.
Add a local Playwright index and Chromium executable as the two arguments
to exercise the actual Parent Desk switch too.

Verify a real hands-free call with co-located devices for echo, the low-end
Chromebook and the Phoenix connection. Then load-test the 16-player target,
including overlapping talkers and low-end device load. Two automated
browser clients or a 16-account allowlist check are not a 16-device
performance benchmark. Do not use the local relay's loopback settings or
test credentials on the Internet.

## Kids server release gate (voice-enabled)

Keep the legacy live release and saves untouched during packaging. For a
voice-enabled Windows release, pass `-RequireFamilyVoice -VoiceSdkSource PATH`
to `deploy/make-release.ps1`. PATH is either the unpacked pinned npm package
or the web-export directory of a known working prior release; for the latter,
also pass `-VoiceSdkSourceIsExport`. No production secret or account data is
used to package the two browser assets. The required voice build also runs
the isolated real-browser test using -VoiceSmokePlaywright (index.mjs),
-VoiceSmokeRelay (verified LiveKit binary), and -VoiceSmokeChromium.

Use these commands in the per-release dmz1 activation script, not just in
manual notes. The public check uses the exact browser URL (no cache bypass):

1. Immediately after unpacking and verifying the archive, before switching
   services: `node "$src/browser-preview/check-family-voice-release.mjs" preflight "$src/web-export"`.
2. Before switching services, run the existing real browser join/leave test
   described above against that staged export and an isolated LiveKit with
   disposable accounts. Do not use the kids' accounts or live save directory.
3. In the activation script, after the edge and tunnel are healthy but **inside**
   the code-only rollback trap:
   `node "$release/browser-preview/check-family-voice-release.mjs" public "https://$host"`.
   A nonzero result must trigger rollback without restoring older save data.
   Do not mark the release complete until an approved voice account can join
   and leave through the public game.
4. If Cloudflare overrides origin headers, set cache bypass only for the
   Willowbrook hostname's `/voice-sdk/` paths and honor the origin's
   `Cache-Control: no-store` on the voice loader. Purge a stale 404 by exact URL,
   not the whole zone. The version is in the URL so a new SDK does not reuse
   an earlier version's cache entry.

For Linux-only packaging, stage the verified files before producing
`SHA256SUMS`, and pass `--require-voice` to `assemble-linux-release.sh`.
Voice-disabled exports remain supported without an SDK.
