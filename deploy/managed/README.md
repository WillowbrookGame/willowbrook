# Willowbrook Family Server

## First setup

Use the managed installer for a **new** family server. It is a separate preview from Docker, Dockge and custom system services. Starting it alongside an existing server creates a separate household. Keep using your existing deployment for a live world until you have a migration plan.

1. Extract the entire installer into a folder you want to keep. On Windows double-click **Start Willowbrook.cmd**. On Linux run `./start.sh` as your regular user. Leave the server window open.
2. A setup page opens on that computer. Choose your private owner password. Your username is **family_owner**.
3. Sign into the Parent Desk, make a player invite and give the code privately to your player. Use the same launcher next time. It opens the existing household.

The default address is [Parent Desk](http://127.0.0.1:24863/parent.html) on the host computer. Other devices require a configured private HTTPS edge. The installer does not open firewall ports or provide a voice relay.

## One-command Linux setup

After downloading the Linux x64 installer, run this in its folder as a regular user on a glibc-based Linux system with Bash, tar and sha256sum.

```bash
bash Willowbrook-Linux-x64.run
```

This checks the embedded archive, installs the launcher and bundled Node runtime in `~/.local/share/willowbrook-server`, and starts setup. On a headless server the console shows a private setup link. When connected over SSH, follow the displayed port-forwarding example on your own computer. Keep the server process running. Start it again with `~/.local/share/willowbrook-server/start.sh`. The installer does not overwrite a previous installation.

## Forgotten owner password

Close the running server. On the host, open **Recover Owner Password.cmd** or run `~/.local/share/willowbrook-server/start.sh --recover`. The local recovery page expires after ten minutes. Enter the new password twice and sign in as **family_owner**. Recovery verifies a separate copy of the household before activating it and restarting. The sign-in page provides instructions only. Keep host account access private.

## Updating

Sign in as **family_owner**. The Server updates card checks for a signed release. When everyone has left, click **Update**. Keep the tab open and sign in again after the restart. If anyone joins during the download, the server waits for a new click.

**Recovery → Restore previous version** starts the preceding software with a copy of the latest household, including progress made since the update. If it cannot read that data without changes, the switch is refused. A failed download leaves the server running. If the candidate cannot start, the launcher starts the previous version again. If the computer loses power, start the launcher again.

Keep the private **Willowbrook Family** folder in your home directory. Back it up with the server stopped. It contains accounts, parent permissions, saves, previous copies and the file selecting the current version. Restoring the software never intentionally rewinds player progress. Old releases and snapshots are retained, so check disk space periodically.

## Operators

The launcher uses Node 24 and the system tar tool. The bundled runtime takes precedence. Keep it current by replacing the extracted launcher folder with a trusted newer installer. The in-game updater changes game releases only.

The optional private `server.env` in the data folder is read on every start. Existing process environment variables take precedence. Keep secrets outside the release tree and out of source control.

- `WILLOWBROOK_HOME` in the launching environment selects a dedicated folder. For first setup the folder must not exist. `WILLOWBROOK_PORT` defaults to 24863.
- `WILLOWBROOK_HTTPS_ORIGIN` selects the exact HTTPS origin for an existing trusted reverse proxy. Preserve Host and Origin and strip forwarding headers, following the [private LAN guidance](../DOCKER.md). Initial setup still uses a one-time loopback link. On a headless host forward that port privately and open the printed link.
- `WILLOWBROOK_CHAT=1` enables the Family Chat feature. `WILLOWBROOK_NEIGHBORHOODS=1` enables neighborhoods. Both are off by default. This launcher does not provision the separate multiplayer Paintball worker.
- Follow the [voice guide](../../browser-preview/FAMILY-VOICE.md) to configure an external relay. Set `WILLOWBROOK_VOICE_POLICY` to the absolute policy path, `WILLOWBROOK_VOICE_SECRET_FILE` to an absolute private secret file, and supply `WILLOWBROOK_VOICE_KEY` and `WILLOWBROOK_VOICE_URL`. Store these outside the game downloads. Signaling credentials, room assignments and voice opt-ins stay private. The updater verifies the voice SDK, compares the files during a switch and retains account permissions. Relay uptime and network access still depend on the operator.
- The active pointer is `active.json`. Switching writes a fresh data generation before atomically replacing the pointer. Preserve the entire folder on recovery. Never combine a new empty household with an existing save directory.

## Release maintainers

Use a protected Ed25519 signing key stored outside all release folders. Keep using the same publisher key for future updates. Never distribute the private key. Key changes require an explicit trust migration.

1. Build a clean `deploy/make-release.ps1` archive from the release commit with `-RequireFamilyVoice` and its verified SDK and media test arguments. This includes the browser SDK even on servers where voice is disabled.
2. Set `WILLOWBROOK_SIGNING_KEY` to the private PEM path. Run `node deploy/managed/publish.mjs game.tar.gz 1 signed "Release notes"`. Use a new output folder and an increasing integer version on every release.
3. On each target OS, use the matching official Node 24 runtime and license. Run `node deploy/managed/bundle.mjs signed /path/to/node/LICENSE Willowbrook-Windows-x64.zip` on Windows or change the output name to `Willowbrook-Linux-x64.run` on Linux x64. To cross-package Linux, supply the verified Linux Node executable as the fourth argument with its matching license. The bundle includes Node, its license, the launcher, the signed game and the public key.
4. Publish the platform installers plus the exact files `willowbrook-family.json` and `willowbrook-family.tar.gz` from the signed folder on the latest stable GitHub release of WillowbrookGame/willowbrook. Until these assets are published, online updates are unavailable. Release checks contact GitHub from the server without including account or save data.
5. For isolated rehearsals, set the launcher environment variable `WILLOWBROOK_UPDATE_FOLDER` to a local signed folder. The same signature and content checks apply. Run `node deploy/managed/test.mjs` from a checkout for the disposable upgrade and rollback suite.
