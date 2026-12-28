# Willowbrook

**A cozy, invite-only 3D browser town that families host themselves.** Kids can play together on PCs and tablets, with no public lobbies, no ads, and no tracking. The game does not send player data to the Willowbrook project.

> Looking for the family overview? Visit **[willowbrookgame.com](https://willowbrookgame.com)**.
>
> This repository does not contain any server accounts, credentials, or player saves.

<table>
  <tr>
    <td><img src="https://willowbrookgame.com/media/card-town.webp" alt="Willowbrook Town Square" width="100%" /></td>
    <td><img src="https://willowbrookgame.com/media/card-beach.webp" alt="Fishing from the beach pier" width="100%" /></td>
  </tr>
  <tr>
    <td><img src="https://willowbrookgame.com/media/card-arcade.webp" alt="Retro arcade cabinets and an Air Hockey table" width="100%" /></td>
    <td><img src="https://willowbrookgame.com/media/card-play.webp" alt="Warehouse Paintball Arena" width="100%" /></td>
  </tr>
</table>

**[Host Willowbrook](#quick-start-host-the-prebuilt-game-on-linux)** · [See what’s playable](#whats-playable-today-early-alpha) · [Contribute](#ideas-and-contributions)

## What's playable today (Early Alpha)

- **Town & Jobs:** Explore Town, take jobs, earn Stars, and claim and decorate a home.
- **Beach, Fishing & Scuba:** Cast from the pier, sell your catch at Marina's shop, or go diving offshore.
- **Retro Arcade:** Play solo cabinets or challenge an invited friend to Air Hockey or HOOPS '88.
- **Hide & Seek and Paintball:** Play Hide & Seek around Town or head to the warehouse for solo Paintball. Online Paintball is [optional and needs the matching worker](deploy/DOCKER.md#optional-online-paintball).
- **Parent Desk:** Create one-time invites for your household's players or for other trusted parents. Accounts are managed on your own host.

In builds from source, find the blue mail van beside the Airfield gate for [Air Mail Dash](game/mail_dash/README.md). Run solo, race together, chase a weekly ghost or tackle ten deliveries as a team.

Walk to the striped balloon between the garden and playground for [Balloon Climb and Skydive](game/balloon_climb/README.md). Race friends to orbit, steer through rings and land back in Town for up to 255 Stars per trip.

## Quick start: host a family world

[Early Alpha 7 downloads](https://github.com/WillowbrookGame/willowbrook/releases/tag/v0.1.0-alpha.7) include the [Windows x64 ZIP](https://github.com/WillowbrookGame/willowbrook/releases/download/v0.1.0-alpha.7/Willowbrook-Windows-x64.zip), [Linux x64 installer](https://github.com/WillowbrookGame/willowbrook/releases/download/v0.1.0-alpha.7/Willowbrook-Linux-x64.run), and [SHA-256 checksums](https://github.com/WillowbrookGame/willowbrook/releases/download/v0.1.0-alpha.7/SHA256SUMS.txt). Alpha 7 is a prerelease; it is not offered as an automatic update.

The [managed installer preview](deploy/managed/README.md) offers owner-only updates from the Parent Desk, [Ubuntu VPS setup](deploy/managed/README.md#hosting-on-a-vps) and [migration from an existing Family Desk](deploy/managed/README.md#migrating-a-family-desk). Existing installations keep their current update process until you migrate.

### Linux Docker bundle (includes online Paintball)

**No PowerShell, Godot, or Node.js installation is needed on the host.**
Use a 64-bit Intel or AMD Linux machine with Docker Engine and Docker Compose.

1. From [Early Alpha 7](https://github.com/WillowbrookGame/willowbrook/releases/tag/v0.1.0-alpha.7), download the [Linux x86-64 Docker bundle](https://github.com/WillowbrookGame/willowbrook/releases/download/v0.1.0-alpha.7/willowbrook-linux-x86-64-alpha.7.tar.gz) and its [SHA-256 checksum file](https://github.com/WillowbrookGame/willowbrook/releases/download/v0.1.0-alpha.7/willowbrook-linux-x86-64-alpha.7.tar.gz.sha256) into the same directory. The automatically generated source archives are not install bundles.
2. In the download directory, run `sha256sum -c willowbrook-linux-x86-64-alpha.7.tar.gz.sha256` before extracting. Once it reports `OK`, extract the bundle to a fresh directory, open a terminal in the extracted `willowbrook/` folder, and run `sha256sum -c SHA256SUMS` to verify the extracted files.
3. Follow the [first-start instructions](https://github.com/WillowbrookGame/willowbrook/blob/v0.1.0-alpha.7/deploy/DOCKER.md#first-start) to create your owner account, start Willowbrook, and invite players from Parent Desk. If you're upgrading, [back up your saves first](https://github.com/WillowbrookGame/willowbrook/blob/v0.1.0-alpha.7/deploy/DOCKER.md#updates-and-backups).

Players only need a web browser. The default setup is reachable only on the
Linux host. To play on other devices in your household, follow the
[private LAN HTTPS instructions](https://github.com/WillowbrookGame/willowbrook/blob/v0.1.0-alpha.7/deploy/DOCKER.md#optional-private-lan-https-for-a-second-device).

## Developer setup

The following steps are for building and testing changes from source. Skip
them if you're using the release bundle above.

### Build the browser files on Linux

Install Bash, Git, GNU coreutils, the standard **Godot 4.7.2** editor, and
its matching standard export templates, including the Web release template.
Get the editor and template package from the [Godot 4.7.2 release](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable),
then install the templates in Godot using **Editor → Manage Export Templates**.
No PowerShell is required.

From the root of a Git checkout, use a new output directory outside it:

```sh
export_dir="$(mktemp -d)/web"
./browser-preview/build-web.sh /path/to/Godot_v4.7.2-stable_linux.x86_64 "$export_dir"
```

Use `godot` in place of the executable path if the correct version is on your
`PATH`. The build stages tracked working files (including local edits), so add
new source files to Git before building. No temporary Godot cache is written
inside the checkout. Start the preview with the Node.js command below, using
`"$export_dir"` as the web root.

### Build the browser files on Windows

PowerShell is used in these build instructions, not to run the server. A host
using an existing web export does not need PowerShell, Godot, or export templates.

Prerequisites for this Windows build: standard Godot 4.7.2, the matching Web
export templates, and PowerShell 7. From the project root:

```powershell
$godot = Read-Host 'Full path to the Godot 4.7.2 console executable'
$export = Join-Path $env:TEMP ('willowbrook-web-' + [Guid]::NewGuid().ToString('N'))
& ./browser-preview/build-account.ps1 -Godot $godot -Out $export
```

Use an empty output directory outside the project.

### Browser launch and rollback

See the [integration checkpoint and remaining checks](game/TOWN_STREAMING.md#connected-browser-milestone-and-follow-up-work) before packaging a release.

The normal game link opens connected Town, Firefly Woods and Wildwater, the Island ferry, the Dive Shop, the Airfield and the nine public Town interiors. Use matching game and server revisions. Native and editor runs keep their existing defaults.

- Open `/?classic=1` to restore the separate travel routes, full Town detail and eager shader compilation for this page. This takes precedence over earlier test flags. For a URL with a query string, append `&classic=1`. Removing the parameter and reloading restores connected play.
- Use `/?lazy-scene=0` to compare eager shaders while keeping the connected map.
- To build a stock classic export for everyone, pass `-Classic` to the Windows account builder or set `WILLOWBROOK_CLASSIC=1` for the build process on either platform. This also works with the Windows release builder through its environment.

The [on-demand shader template](browser-preview/shader-experiment/README.md) is a local build dependency. Without it, the builders warn and use stock shaders with the connected world. The launch options do not change the server save format. Check them with `node browser-preview/test-world-launch.mjs`.

### Run a local preview on Linux or Windows

With Node.js 24, run the command below from the repository root. Replace
`/path/to/web-export` with the export directory from the same revision as the
server source (`$export` in the Windows example).

```sh
node ./game/network/browser/server.mjs --web-root "/path/to/web-export" --port 24862
```

Open **http://127.0.0.1:24862/** on the server itself. This is a loopback-only
preview, not a LAN or internet deployment. No accounts directory is supplied, so
it does not reuse existing player accounts. Stop the preview with Ctrl+C.

For account and Parent Desk tests, use a fresh disposable accounts directory
and the explicit Parent Desk opt-in. Never run tests against the live server.

### Install Willowbrook from a server

Open the server's HTTPS address in a regular Chrome window on Android, a
Chromebook or a desktop computer. Choose **Install Willowbrook** on the sign-in
screen when offered, or use the browser's install menu. On Windows, Edge also
supports installation. No Play Store account is needed. Managed devices can
restrict installation. You can still play in the browser.

The installed game requests fullscreen at launch. If it opens in a window,
choose **Multiplayer (M) → Toggle fullscreen** to enter or leave fullscreen
where the browser allows it. The button is hidden when the operating system
already controls fullscreen. Chat and voice stay inside the game window.

Each server hosts its own app. To play on another server, open its address
and install from there. The installed sign-in screen shows the server host.
Accounts, saves and voice access stay with that server. Only enter credentials
on servers you trust. The game still needs an online connection.

Hosts should serve the complete web export at the root of a dedicated HTTPS
origin. The Windows and Linux builds include the manifest, icons and worker.
Keep the manifest and worker publicly readable at their exported paths.
Loopback HTTP works for local testing. The worker caches only the public
`index.wasm` and `index.pck` downloads and revalidates them with that server
on each launch. Close and reopen to pick up a deployment or rollback.
If storage is unavailable the game can download normally.

Run the installation and update test on a local web export with a regular
Chromium executable and a disposable browser profile created by the test.

```sh
node browser-preview/test-install.mjs WEB_ROOT PLAYWRIGHT_INDEX CHROMIUM_EXE
```

### Browser startup on slower devices

The web build uses vertex lighting. Town also turns off real-time sun shadows
and simplifies balloon lighting when the browser reports at most 4 GB of
memory or four logical processors. Add `?lite=1` to the game URL to try these
settings on any device, or `?lite=0` to keep the usual Town shadows and balloons.

To compare exports, run this in each matching checkout with Node 24,
Playwright's index.mjs and a local Chromium executable.

```sh
node game/network/browser/benchmark_startup.mjs WEB_ROOT PLAYWRIGHT_INDEX CHROMIUM_EXE lite
```

The benchmark disables service workers to measure the network under browser
throttling. It uses disposable accounts and measures sign-in and automatic
resume at 1366×768 with a 2× CPU slowdown, 40 Mbps download and 40 ms latency.
It reports the time to a visible Town chat button, longest browser task, WebGL
program links and bytes transferred for the engine and game pack. The `walk`
results cover two seconds of forward movement after entry, including new
program links and the longest gap between animation frames. Compare
on the same machine. A real device may have different graphics and caching.

## Arcade and assets

The browser build does not require a separate Three.js project or privately
downloaded arcade packs. It excludes two arcade templates whose public-source
terms are unresolved. Willowbrook's original code is [MIT licensed](LICENSE).
Bundled art, audio, the engine, and other third-party software keep their own
terms. See [Licensing](LICENSING.md) before changing what ships.

## Get help or report a problem

- [Get help with Willowbrook](https://github.com/WillowbrookGame/willowbrook/issues/new?template=00-help.yml) for setup, tablets, controls, and hosting questions.
- [Report a bug](https://github.com/WillowbrookGame/willowbrook/issues/new?template=bug.yml) if something in the game isn't working. Both issue forms are public and require a GitHub account. Leave out children's names, invite codes, logs with private information, save files, and private server addresses.
- For a security or privacy concern, follow the [Security Policy](SECURITY.md) to report privately. It includes an email option if you cannot use GitHub.

[Discussions](https://github.com/WillowbrookGame/willowbrook/discussions) is for community conversation and sharing what you're building, not for support requests or private reports.

## Ideas and contributions

Willowbrook is in **Early Alpha**. We're looking for contributors to make the game better, easier to host, and ready for more families.

- **Godot 4 / GDScript:** Gameplay polish, browser and tablet performance, and making scenes easier to change and test.
- **Self-hosting:** Help validate the source build on macOS, prebuilt `amd64` and `arm64` container images, or simpler private LAN HTTPS for tablets. These are areas for future work, not requirements for running the current bundle.
- **3D art, animation & audio:** Cozy low-poly props, furniture, fish, gentle sound effects, and a proposed toy-style character rig. No Git experience needed. Start with the [Art & Asset Guide](ART_GUIDE.md).
- **Testing & docs:** Browser and tablet playtesting, and clearer setup instructions for parents.

[Open and test a local clone](CONTRIBUTING.md#quick-start-for-contributors), or pick an
open [good first issue](https://github.com/WillowbrookGame/willowbrook/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22)
or [help wanted](https://github.com/WillowbrookGame/willowbrook/issues?q=is%3Aissue+is%3Aopen+label%3A%22help+wanted%22)
task. See [Contributing](CONTRIBUTING.md) and the [Roadmap](ROADMAP.md), or [suggest an idea](https://github.com/WillowbrookGame/willowbrook/issues/new/choose). Read the [Code of Conduct](CODE_OF_CONDUCT.md) and report security concerns privately as described in the [Security Policy](SECURITY.md).
