# Self-host Willowbrook for a household (Linux / Dockge)

Run Docker Engine and Compose on Linux. The host does not need Godot, Node.js,
or PowerShell installed. Put a **clean prebuilt Web export from the same
Willowbrook revision as this server** in the stack's `web-export/` directory
(`index.html`, `index.pck`, `index.wasm`, the notices, and all sibling folders).
If using a release archive, extract it to a fresh directory and run "sha256sum -c SHA256SUMS" there before starting.

The export is read-only and separate from the private account volume. Set
`WILLOWBROOK_WEB_EXPORT` only if it lives at another local absolute path.

## First start

From the directory containing `compose.yaml`:

```bash
docker compose build willowbrook
read -rsp 'Choose the owner password (10+ characters): ' willowbrook_pw; printf '\n'
printf '%s\n' "$willowbrook_pw" | docker compose run --rm -T --entrypoint node willowbrook /app/deploy/bootstrap-owner.mjs family_owner
unset willowbrook_pw
docker compose up -d
```

This is a one-time owner setup for a new named volume. The password goes through
stdin, not Compose, shell history, environment files, or a command argument.
Open `http://127.0.0.1:24863/parent.html` on the Linux host. Sign in as
`family_owner` and choose **Make player invite** under **Your household players**.
Open **Player invite** in a separate browser profile (or after signing out),
redeem the code, choose a nickname and character, and sign into the game at
`http://127.0.0.1:24863/`. To give another parent a separate household, use
**Make parent invite**; that parent redeems the code under **Parent invite**
and can then invite players into their own household. Local HTTP is not a LAN
address. To administer remotely
without opening ingress, use a local SSH port-forward to the same loopback port
from an authorized administrator computer and open the same URL there.

This default stack does **not** publish a container port or bind a LAN address.
It uses Linux host networking so Willowbrook can continue to listen on
`127.0.0.1`. Other users with local access to the Linux host still need the
owner/player credentials. The default does not configure a tunnel, port forward,
or LAN account access.

### If your custom Nginx edge filters request headers

The stock LAN template does not drop all client request headers. For a custom
edge using `proxy_pass_request_headers off`, use the two files under
`deploy/nginx-game-cache/` to keep browser revalidation working without
forwarding unrelated headers:

- Include `validators-map.conf` once in the Nginx `http` context.
- Include `validators-header.conf` inside the existing location that proxies
  the public game files, alongside its other `proxy_set_header` directives.
  Use paths appropriate to your installed configuration.

The map only forwards `If-None-Match` for `/index.wasm` and `/index.pck`.
Keep your existing authority, Origin, and forwarded-header restrictions.
Do not turn on shared proxy caching or change the Parent Desk/API locations.
Run `nginx -t` before reloading. Through the actual HTTPS player URL, compare
each file's response `ETag` with a conditional GET. Expect HTTP 304 and no
body for the current tag, and a full HTTP 200 response after the file changes.
An ordinary warm reopen is also worth checking on the actual device.

## Optional: private LAN HTTPS for a second device

Use the extra Compose file only on a trusted household network. It adds Nginx,
binding HTTPS to exactly the assigned RFC1918 LAN IPv4 on **8443**. There is no
HTTP LAN listener or public exposure by default. Before enabling it:

- Choose a household DNS name (e.g. `willowbrook.home.arpa`) and configure it in
  your local DNS to resolve to the Linux host's private IP on every device.
- Supply a TLS certificate with that exact DNS name and a private key under an
  **external private directory** as `cert.pem` and `key.pem`. Both must be
  readable by the container's numeric UID 1000; keep the key permissions narrow,
  do not add it to the repository, and keep the issuing CA private key off this
  host. All playing devices need to already trust the certificate's issuer.
  Do not click through certificate warnings.
- Do not forward router ports or attach a public tunnel. Restrict access to your
  household through your existing firewall policy and verify this separately.

Example non-secret environment variables (substitute your actual values):

```bash
export WILLOWBROOK_PRIVATE_HOST=willowbrook.home.arpa
export WILLOWBROOK_PRIVATE_IP=192.168.50.10
export WILLOWBROOK_TLS_DIR=/path/to/private/willowbrook-tls
docker compose -f compose.yaml -f compose.https-lan.yaml up -d
```

Open `https://willowbrook.home.arpa:8443/` and append `parent.html` for Parent
Desk. Use this exact name and port; an IP-address URL is intentionally not
accepted. The Node origin still binds loopback, checks HTTP authority and WebSocket
Origin, and uses a Secure parent cookie. Do not use a proxy which rewrites browser
Host/Origin or makes the loopback origin publicly reachable. An optional private
DNS/certificate setup is separate from the game and not performed by this stack.

## Optional: use your own family voice relay

Voice is off in the default stack. See [family voice setup](../browser-preview/FAMILY-VOICE.md)
for a host-owned LiveKit server, TLS, UDP, a Web export with the voice bundle,
and the account allowlist. Cloudflare is optional. Set your own relay URL and
API key, and keep the relay secret and policy in a private directory outside
the repository. The opt-in Compose override neither runs a relay nor opens
ports or changes the game's address.

## Updates and backups

Before replacing the server or export, stop the stack and back up its named
`willowbrook-state` volume in private storage. Keep the previous source and Web
export together for rollback. Use a fresh static export directory and validate the
browser build there before copying it to the runtime path. `docker compose down`
leaves account data intact; **do not use `down -v` unless deleting the account data
is intended**. Keep the volume on a local filesystem that supports file locks.
The empty `.willowbrook-family-desk-lock.sqlite` file stays in the volume.
The operating system releases its lock when the server exits, even after a
crash. Leave that file in place.

Older releases used a separate `.willowbrook-family-desk-writer` file.
If it remains after an upgrade, startup stops because the old file cannot
identify a live writer. Stop all servers and owner setup processes using the
volume and back it up before removing only that legacy file. To roll back to
an older release, restore the pre-upgrade volume backup.

For Dockge, put the same files inside a new dedicated stack directory and use the
Compose files above. Use the terminal for one-time provisioning and the explicit
two-file HTTPS command; do not paste a password into the stack editor. The starter stack leaves optional Family Chat off.

## Optional housing neighborhoods

Set WILLOWBROOK_NEIGHBORHOODS=1 when running Compose to enable Neighborhood
Lane and Cedar Grove for signed-in players. This works on loopback and private
LAN HTTPS. New lots are allocated only after the first six Town homes are
claimed. Connection and household account limits do not change.

Back up the volume before opting in. After an additional lot has been allocated,
keep the option enabled when restarting or rolling back to a compatible build.
Older builds and instances without the option will not open the expanded save.

## Included household features

Both Docker configurations enable shared Town weather, Home Visits, and Hide
and Seek for signed-in household players. Homeowners can lock their doors to prevent or end visits. Hide and Seek takes place in Town and its public buildings;
it does not open private homes or use the Beach or Paintball arena.

Family Chat is off in the Docker launchers. Setting an individual player's chat
permission in Parent Desk does not turn on the server-wide chat service.

## Optional: online Paintball

Use the matching Linux x86-64 Paintball runtime for this release in
`paintball-runtime/` alongside the Compose files. It contains the pinned Godot
4.7.2 executable, the executable `godot-paintball-stdio` wrapper, and the imported
worker project. Keep the archive's executable permissions when extracting it.
Use `WILLOWBROOK_PAINTBALL_RUNTIME` only to override that directory.

A source/Web tarball is not an imported worker project. Godot can start with
the spawn markers but without the floor collision, so a successful process
start is not sufficient. Both worker preparation paths require two- and
four-player countdown, jump, and landing checks. For a non-container Linux
install, run `bash deploy/prepare-paintball-worker-project.sh RELEASE GODOT
NEW_PROJECT` as an unprivileged user with the pinned Godot executable, then
point the broker at the verified imported project. Build and rehearse a fresh
worker project for each source revision before switching any live service.

```bash
docker compose -f compose.yaml -f compose.https-lan.yaml -f compose.paintball.yaml up -d --build
```

Omit the HTTPS overlay for play on the server computer only. The worker uses
local pipes and adds no network listener or publishable port. Two signed-in
players can meet at the Paintball entrance and select Multiplayer; solo play
remains available if the worker is disabled or unavailable.
