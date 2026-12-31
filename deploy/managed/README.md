# Willowbrook Family Server

## First setup

For an **existing world**, use [migration](#migrating-a-family-desk). For a **new online server**, use [VPS setup](#hosting-on-a-vps). For a **new local server**, follow the steps below.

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

## Hosting on a VPS

Use a fresh Ubuntu 24.04 x64 server with systemd and the Linux installer from a trusted Willowbrook release. This is a dedicated server setup. It installs Caddy, creates a restricted service account and starts the game automatically at boot.

1. Point a domain you control at the server. Check both IPv4 and IPv6 records. Allow inbound TCP 80 and 443 in your provider and host firewalls. Keep SSH access private and do not expose the game's internal port 24863. See [Caddy's HTTPS requirements](https://caddyserver.com/docs/automatic-https).
2. Copy the installer to the VPS. Connect over SSH and run this in the download folder, replacing the example name.

   ```bash
   sudo bash Willowbrook-Linux-x64.run --vps play.example.com
   ```

3. Enter the owner password twice at the hidden prompts. Wait for the verified links. Open `https://play.example.com/parent.html` as **family_owner** and send each invited player a private code and the link `https://play.example.com/`. Anyone can reach the sign-in page. Only approved players can enter the game. Test from another network before inviting everyone.

Setup leaves DNS, firewall rules and SSH unchanged. It provides HTTPS and game WebSockets. Voice remains off until you configure a separate relay. The VPS launcher lives in `/opt/willowbrook-server` and the private data folder is `/var/lib/willowbrook/family`. Back up the latter while stopped. Use `sudo systemctl stop willowbrook` and `sudo systemctl start willowbrook`. If startup verification fails, check `sudo journalctl -u caddy -u willowbrook` and the DNS and firewall settings. The service retries automatically. Do not reinstall over a household.

## Migrating a Family Desk

This copies a compatible Family Desk household into a new managed folder on the same host. It requires the existing owner, opt-in marker, SQLite writer lock file and account saves. It does not edit containers, service definitions, proxy settings or relay files.

1. Back up the original saves, voice settings and service configuration. Use the same OS account that can read them. On Windows extract the new installer without running first setup. On Linux, run `bash Willowbrook-Linux-x64.run --verify` to check the download. Step 3 extracts the launcher without starting it.
2. Prepare a private environment file using the current service's exact values. Quote paths, especially those containing spaces or #. Keep the policy and secret outside the old and new release trees. Do not paste a relay secret into this file.

   ```dotenv
   WILLOWBROOK_PORT=24863
   WILLOWBROOK_HTTPS_ORIGIN=https://play.example.com
   WILLOWBROOK_VOICE_POLICY='/etc/willowbrook/voice.json'
   WILLOWBROOK_VOICE_SECRET_FILE='/etc/willowbrook/relay.secret'
   WILLOWBROOK_VOICE_KEY=replace_with_current_key
   WILLOWBROOK_VOICE_URL=wss://voice.example.com
   WILLOWBROOK_CHAT=1
   WILLOWBROOK_NEIGHBORHOODS=1
   ```

   For local play only, set `WILLOWBROOK_HTTPS_ORIGIN=`. If voice is off, set `WILLOWBROOK_VOICE_POLICY=` and omit the other voice lines. Match the existing chat and neighborhood flags. For an existing Paintball worker, include absolute paths in `WILLOWBROOK_PAINTBALL_EXE` and `WILLOWBROOK_PAINTBALL_PROJECT`. Keep that project available.
3. Have everyone leave, stop the original game service and keep its reverse proxy and voice relay running. Choose a **new** destination under an existing private directory. Run the following with your own paths.

   ```bash
   bash Willowbrook-Linux-x64.run --extract
   export WILLOWBROOK_HOME="$HOME/Willowbrook Family"
   ~/.local/share/willowbrook-server/start.sh --migrate /srv/willowbrook-family-desk-live "$HOME/migration.env"
   ```

   On Windows, open PowerShell in the extracted installer folder.

   ```powershell
   $env:WILLOWBROOK_HOME = "$HOME\Willowbrook Family"
   .\node.exe .\start.mjs --migrate 'D:\saves\willowbrook-family-desk-live' "$HOME\migration.env"
   ```

4. Wait for **Copy verified**. If verification fails, restart the original service. The original data stays in place. Protect any incomplete copy and retry with a new destination. On success, keep the old service stopped, disable its automatic startup and run the launcher normally with the same `WILLOWBROOK_HOME`. Check the roster, progress and voice from a second network. Keep the original backup. It will not contain progress made after the move.

## Forgotten owner password

Close the running server. On the host, open **Recover Owner Password.cmd** or run `~/.local/share/willowbrook-server/start.sh --recover`. The local recovery page expires after ten minutes. Enter the new password twice and sign in as **family_owner**. Recovery verifies a separate copy of the household before activating it and restarting. The sign-in page provides instructions only. Keep host account access private.

## Updating

Sign in as **family_owner**. The Server updates card checks for a signed release. When everyone has left, click **Update**. Keep the tab open and sign in again after the restart. If anyone joins during the download, the server waits for a new click.

The launcher checks the running version before switching. It repeats the checks on the candidate while player admission is closed. It downloads game assets through the configured HTTPS address, checks their contents and signs two disposable players into an isolated world over the game WebSocket. With voice enabled it also verifies the SDK and checks audio packets in both directions in a private test room. Install Chrome, Edge or Chromium for the service account and set `WILLOWBROOK_CHECK_BROWSER` to its absolute executable path if necessary. The check uses synthetic microphones. No family passwords, real microphones or family rooms are used.

A failed initial check leaves the running version alone. A failed candidate check starts the previous version with its original saves and repeats the checks. If recovery cannot be verified, check the server logs, proxy and relay. These tests run from the host during a switch. They cannot detect every external network problem or repair a separate DNS or relay outage. Allow for two full game downloads through the public address per successful update.

**Recovery → Restore previous version** starts the preceding software with a copy of the latest household, including progress made since the update. If it cannot read that data without changes, the switch is refused. If the computer loses power, start the launcher again.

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
   For a Linux package that also bundles the matching Paintball worker, stage the verified worker and use
   `bash deploy/assemble-linux-release.sh --require-voice --compact STAGED_WILLOWBROOK_DIR game.tar.gz`
   before signing. Compact assembly works on a separate copy, retains identity Web files and the exact worker,
   and omits only the optional precompressed WASM/PCK variants. The account server still serves dynamic gzip
   and content validators normally. The 512 MiB managed archive and existing disk-space gates are unchanged;
   the assembly refuses an oversized result. Leave `--compact` off for a manual deployment that should retain
   the prepared download sidecars. The portable top-level manifest covers all included files.
2. Set `WILLOWBROOK_SIGNING_KEY` to the private PEM path. Run `node deploy/managed/publish.mjs game.tar.gz 1 signed "Release notes"`. Use a new output folder and an increasing integer version on every release.
3. On each target OS, use the matching official Node 24 runtime and license. Run `node deploy/managed/bundle.mjs signed /path/to/node/LICENSE Willowbrook-Windows-x64.zip` on Windows or change the output name to `Willowbrook-Linux-x64.run` on Linux x64. To cross-package Linux, supply the verified Linux Node executable as the fourth argument with its matching license. The bundle includes Node, its license, the launcher, the signed game and the public key.
4. Publish the platform installers plus the exact files `willowbrook-family.json` and `willowbrook-family.tar.gz` from the signed folder on the latest stable GitHub release of WillowbrookGame/willowbrook. Until these assets are published, online updates are unavailable. Release checks contact GitHub from the server without including account or save data.
5. For isolated rehearsals, set the launcher environment variable `WILLOWBROOK_UPDATE_FOLDER` to a local signed folder. The same signature and content checks apply. Run `node deploy/managed/test.mjs` from a checkout for the disposable upgrade and rollback suite.
