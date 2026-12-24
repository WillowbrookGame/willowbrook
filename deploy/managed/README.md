# Willowbrook Family Server

## First setup

For an **existing world**, use [migration](#migrating-a-family-desk). For a **new online server**, use [VPS setup](#hosting-on-a-vps). For a **new local server**, follow the steps below.

1. Extract the entire installer into a folder you want to keep. On Windows double-click **Start Willowbrook.cmd**. On Linux run `./start.sh` as your regular user. Leave the server window open.
2. A setup page opens on that computer. Choose your private owner password. Your username is **family_owner**.
3. Sign into the Parent Desk, make a player invite and give the code privately to your player. Use the same launcher next time. It opens the existing household.

The default address is [Parent Desk](http://127.0.0.1:24863/parent.html) on the host computer. Other devices require a configured private HTTPS edge. Local setup leaves firewall rules unchanged and does not install a voice relay.

## One-command Linux setup

After downloading the Linux x64 installer, run this in its folder as a regular user on a glibc-based Linux system with Bash, tar and sha256sum.

```bash
bash Willowbrook-Linux-x64.run
```

This checks the embedded archive, installs the launcher and bundled Node runtime in `~/.local/share/willowbrook-server`, and starts setup. On a headless server the console shows a private setup link. When connected over SSH, follow the displayed port-forwarding example on your own computer. Keep the server process running. Start it again with `~/.local/share/willowbrook-server/start.sh`. The installer does not overwrite a previous installation.

## Hosting on a VPS

Use a **fresh, dedicated Ubuntu 24.04 x86-64** machine with systemd, an interactive SSH login with sudo and one directly assigned public IPv4 address. Choose the signed Linux installer that includes multiplayer Paintball. Keep a copy of that installer for retries. The game uses invite-only accounts. Voice starts off. An existing installation or a VPS with a web server needs a separate [migration plan](#migrating-a-family-desk).

### What you configure

1. Point a single DNS A record for `play.example.com` directly at the VPS. With same-server voice also point `voice.example.com` at the same address. Replace both examples below. Use distinct names with no AAAA records, proxy/CDN, load balancer or NAT for this setup.
2. Keep SSH restricted to your administrator addresses. Configure **both** the provider firewall and the Ubuntu firewall. The installer does not edit them. Allow outbound DNS, clock synchronization, Ubuntu packages, HTTPS downloads, ACME certificate issuance and connections from the VPS to its own public names. Keep the server clock correct and allow a publicly trusted certificate for each name.
3. Copy the trusted installer to the VPS. Check its release checksum before running it with sudo. Preflight checks the signed archive, DNS against local interfaces, service conflicts and listener ports. It reports firewall requirements. Only a client outside the VPS can prove inbound reachability.

| Inbound access | Purpose |
| --- | --- |
| TCP 80 and 443 | Caddy handles certificate issuance, redirects and HTTPS/WSS for both names |
| UDP 7882 only with voice | LiveKit ICE media on one multiplexed UDP port |
| TCP 7881 only with voice | Direct encrypted ICE/TCP fallback when UDP is blocked |
| Keep TCP 24863, 7880 and 2019 private | Game, LiveKit API/signaling and Caddy administration stay on loopback. Paintball uses inherited pipes and has no listening port |

Caddy proxies signaling. Media travels directly to LiveKit. This installer does not enable TURN or a UDP port range. Networks permitting only HTTPS can still fail voice. For that audience use an [external relay](../../browser-preview/FAMILY-VOICE.md) with TURN/TLS, its own hostname and certificate, and a separate listener capable of serving TCP 443. Do not point TURN at this game's HTTPS listener. See [LiveKit ports](https://docs.livekit.io/transport/self-hosting/ports-firewall/), [LiveKit deployment and TURN](https://docs.livekit.io/transport/self-hosting/deployment/) and [Caddy HTTPS](https://caddyserver.com/docs/automatic-https).

### Quick start

For the game and online Paintball only, run these commands in the download folder.

```bash
sudo bash Willowbrook-Linux-x64.run --vps play.example.com --preflight
sudo bash Willowbrook-Linux-x64.run --vps play.example.com
```

For the game, online Paintball and same-server voice, use this pair instead.

```bash
sudo bash Willowbrook-Linux-x64.run --vps play.example.com --voice voice.example.com --preflight
sudo bash Willowbrook-Linux-x64.run --vps play.example.com --voice voice.example.com
```

Confirm firewall readiness and enter the owner password twice at the hidden prompts. The game starts first. The optional voice step installs LiveKit 1.14.1 with a pinned archive checksum and Google Chrome for synthetic audio verification. It generates the relay credentials privately on the host. The separate relay service reads its configuration through systemd credentials. No recording or transcription service is installed. Enabling voice restarts the game, so wait for setup to finish before inviting anyone.

Sign in as **family_owner** at `https://play.example.com/parent.html`. Give each invited player a private code and the link `https://play.example.com/`. A parent must explicitly allow voice for each player. Household room boundaries still apply. Each player chooses whether to join and allow microphone access.

### Verify and recover

```bash
sudo systemctl status willowbrook willowbrook-edge --no-pager
curl -fsS https://play.example.com/ready
# With voice only
sudo systemctl status willowbrook-voice --no-pager
curl -fsS https://play.example.com/voice-ready
```

Expect **Willowbrook ready**. With voice enabled expect **Voice ready** after the server audio check. Test after reboot too. Use two invited players in the same household with voice allowed, including a browser on mobile data away from the host network. Check both directions with a real microphone, mute, leave and revoke access. In browser WebRTC statistics check incoming audio packets and the selected remote candidate port, normally UDP 7882 or TCP 7881 on fallback. Play two- and four-player multiplayer rounds, check each spawn and jump, then confirm the rankings. Before an update, earn Stars and paint a home. After signing back in, verify the wallet, home and permissions.

For capacity testing, use an authorized disposable host of the intended size. Run two consecutive four-player rounds with all microphones active. Collect CPU, memory and swap with `vmstat 1` and `systemd-cgtop`, and record movement stalls, packet loss, jitter and audible interruptions. Loopback checks cannot predict performance on a shared CPU.

- If interrupted, rerun the **same installer and names** with `--retry` appended. Add `--preflight` to inspect first. Use the same approach to add voice later during idle time. A retry preserves the owner, saves, existing key and policy. It refuses changes to managed service definitions. Never remove the household or regenerate keys to fix a failed retry.
- Ubuntu may start automatic updates on first boot. Package installation waits up to five minutes for the package manager. If it is still busy, let it finish and use `--retry`. Never remove APT lock files. A shared `javascript-common` Apache configuration snippet by itself is fine. An installed web server or existing site needs a separate host.
- Check `sudo journalctl -u willowbrook-edge -u willowbrook -u willowbrook-voice -n 100`. Correct the DNS, certificate, occupied port or package download problem first. A failed optional voice check at startup leaves the base game available and pauses updates until voice is repaired. A failed voice check during an update still triggers rollback. Keep Chrome patched. Do not disable its sandbox.
- The launcher is in `/opt/willowbrook-server`. Stop the game with `sudo systemctl stop willowbrook` before making an encrypted backup of `/var/lib/willowbrook/family` and `/etc/willowbrook-managed`. Preserve file ownership and permissions. The second directory contains private relay credentials. Never upload it with a release or support request. Start with `sudo systemctl start willowbrook`. Caddy uses a dedicated service and configuration. Leave the distribution's stock Caddy service disabled.
- For a failed game update, check the previous version in Parent Desk. Use **Recovery** to return to the previous software with your current household. If the relay or DNS itself is down, repairing it is still necessary.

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

   For local play only, set `WILLOWBROOK_HTTPS_ORIGIN=`. If voice is off, set `WILLOWBROOK_VOICE_POLICY=` and omit the other voice lines. Match the existing chat and neighborhood flags. On Linux x64, set `WILLOWBROOK_MANAGED_PAINTBALL=1` for a release with the bundled worker. Omit legacy executable and project overrides in this mode. Keep your existing external relay and credentials when migrating.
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

For a VPS, connect over SSH and stop both the proxy and the game. Run recovery as the service user.

```bash
sudo systemctl stop willowbrook willowbrook-edge
sudo -u willowbrook env WILLOWBROOK_HOME=/var/lib/willowbrook/family WILLOWBROOK_NO_BROWSER=1 /opt/willowbrook-server/start.sh --recover
```

Forward the printed random port over SSH from your computer using `ssh -N -L PORT:127.0.0.1:PORT user@play.example.com`, replacing both PORT values and the SSH login. Open the printed private link on your computer. Never share that link. After the reset succeeds, stop the temporary launcher with Ctrl+C and run `sudo systemctl start willowbrook-edge willowbrook` on the VPS. Return to the normal HTTPS Parent Desk.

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
- `WILLOWBROOK_CHAT=1` enables the Family Chat feature. `WILLOWBROOK_NEIGHBORHOODS=1` enables neighborhoods. Both are off by default. The VPS service requires `WILLOWBROOK_MANAGED_PAINTBALL=1`. This selects the private supervised worker inside each signed release, including the previous version during recovery.
- Follow the [voice guide](../../browser-preview/FAMILY-VOICE.md) to configure an external relay. Set `WILLOWBROOK_VOICE_POLICY` to the absolute policy path, `WILLOWBROOK_VOICE_SECRET_FILE` to an absolute private secret file, and supply `WILLOWBROOK_VOICE_KEY` and `WILLOWBROOK_VOICE_URL`. Store these outside the game downloads. Signaling credentials, room assignments and voice opt-ins stay private. The updater verifies the voice SDK, compares the files during a switch and retains account permissions. Relay uptime and network access still depend on the operator.
- The active pointer is `active.json`. Switching writes a fresh data generation before atomically replacing the pointer. Preserve the entire folder on recovery. Never combine a new empty household with an existing save directory.

## Release maintainers

Use a protected Ed25519 signing key stored outside all release folders. Keep using the same publisher key for future updates. Never distribute the private key. Key changes require an explicit trust migration.

1. Build a clean `deploy/make-release.ps1` archive from the release commit with `-RequireFamilyVoice` and its verified SDK and media test arguments. This includes the browser SDK even on servers where voice is disabled.
2. On an unprivileged Linux x64 build host, run the commands below with the official [Godot 4.7.2 archive](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable). Use the trusted build from step 1. The packaging script verifies the engine checksum, imports the matching project and includes its collision assets. The signing tool additionally runs full two- and four-player rounds through the packaged pipe and requires rankings before signing. Use a new output folder and increasing integer version. Keep the signing key on the trusted signing host.

   ```bash
   bash deploy/managed/with-worker.sh game.tar.gz Godot_v4.7.2-stable_linux.x86_64.zip full-game.tar.gz
   WILLOWBROOK_SIGNING_KEY=/private/publisher-key.pem node deploy/managed/publish.mjs full-game.tar.gz 1 signed "Release notes"
   ```

   A standalone package without a qualified worker remains usable for local-only households. Managed VPS installs and updates reject it. Startup on the VPS checks the revision, runtime pin, worker handshake and actual two- and four-player spawning, jumping and landing before admitting players.
3. On each target OS, use the matching official Node 24 runtime and license. Run `node deploy/managed/bundle.mjs signed /path/to/node/LICENSE Willowbrook-Windows-x64.zip` on Windows or change the output name to `Willowbrook-Linux-x64.run` on Linux x64. To cross-package Linux, supply the verified Linux Node executable as the fourth argument with its matching license. The bundle includes Node, its license, the launcher, the signed game and the public key.
4. Publish the platform installers plus the exact files `willowbrook-family.json` and `willowbrook-family.tar.gz` from the signed folder on the latest stable GitHub release of WillowbrookGame/willowbrook. Until these assets are published, online updates are unavailable. Release checks contact GitHub from the server without including account or save data.
5. For isolated rehearsals, set the launcher environment variable `WILLOWBROOK_UPDATE_FOLDER` to a local signed folder. The same signature and content checks apply. Run `node deploy/managed/test.mjs` from a checkout for the disposable upgrade and rollback suite.
