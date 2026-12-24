#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Run from the verified Linux installer on a dedicated, fresh VPS.
set -euo pipefail
set +x
umask 022
fail(){ echo "$*" >&2; exit 1; }
. /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == 24.04 && $EUID == 0 && -d /run/systemd/system ]] || fail 'Use a fresh Ubuntu 24.04 VPS with systemd.'
domain=$1
[[ $domain =~ ^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$ ]] || fail 'Enter a lowercase domain such as play.example.com.'
getent ahosts "$domain" >/dev/null || fail 'Set the DNS record for your game address first.'
app=/opt/willowbrook-server
state=/var/lib/willowbrook
unit=/etc/systemd/system/willowbrook.service
for path in "$app" "$state" "$unit" /etc/caddy /opt/willowbrook /etc/nginx /etc/apache2; do
  [[ ! -e $path && ! -L $path ]] || fail "Existing $path detected. Use a fresh VPS or the migration instructions."
done
if id willowbrook >/dev/null 2>&1 || command -v caddy >/dev/null || systemctl cat willowbrook.service >/dev/null 2>&1; then
  fail 'Existing Willowbrook or Caddy setup found. No changes made.'
fi
listeners=$(ss -Hlt 'sport = :80 or sport = :443 or sport = :24863')
[[ -z $listeners ]] || fail 'A required port is already in use.'
echo "Setting up https://$domain for invited players. Allow TCP 80 and 443 in the provider firewall."
read -rs -p 'Choose a family_owner password (10 to 100 characters): ' password </dev/tty
echo
read -rs -p 'Repeat password: ' again </dev/tty
echo
[[ $password == "$again" && ${#password} -ge 10 && ${#password} -le 100 ]] || fail 'Passwords must match and be 10 to 100 characters long.'
unset again
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends caddy ca-certificates curl
useradd --system --create-home --home-dir "$state" --user-group --shell /usr/sbin/nologin willowbrook
chmod 700 "$state"
install -d -m 755 "$app"
install -m 644 "$(dirname "$0")"/* "$app/"
chmod 755 "$app/node" "$app/start.sh"
cd "$app"
printf '%s\n' "$password" | runuser -u willowbrook -- env WILLOWBROOK_HOME="$state/family" "$app/node" "$app/start.mjs" --init-owner
unset password
printf 'WILLOWBROOK_HTTPS_ORIGIN=https://%s\n' "$domain" > "$state/family/server.env"
chmod 600 "$state/family/server.env"
chown willowbrook:willowbrook "$state/family/server.env"
cat > "$unit" <<'UNIT'
[Unit]
Description=Willowbrook Family Server
Wants=network-online.target caddy.service
After=network-online.target caddy.service

[Service]
User=willowbrook
Group=willowbrook
Environment=WILLOWBROOK_HOME=/var/lib/willowbrook/family
WorkingDirectory=/opt/willowbrook-server
ExecStart=/opt/willowbrook-server/node /opt/willowbrook-server/start.mjs --verify-start
Restart=on-failure
RestartSec=15
UMask=0077
PrivateTmp=true
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=/var/lib/willowbrook

[Install]
WantedBy=multi-user.target
UNIT
cp /etc/caddy/Caddyfile /etc/caddy/Caddyfile.stock
cat > /etc/caddy/Caddyfile <<CADDY
$domain {
  reverse_proxy 127.0.0.1:24863 {
    header_up -Forwarded
    header_up -X-Forwarded-*
    header_up -X-Original-Host
    header_up -X-Original-Url
    header_up -X-Rewrite-Url
  }
}
CADDY
caddy validate --config /etc/caddy/Caddyfile
systemctl daemon-reload
systemctl enable --now caddy
systemctl reload caddy
systemctl enable --now willowbrook
for attempt in {1..90}; do
  if curl -fsS --max-time 3 "https://$domain/ready" 2>/dev/null | grep -qx 'Willowbrook ready'; then
    echo "Sign in as family_owner at https://$domain/parent.html and invite your players."
    echo "Player link: https://$domain/"
    exit 0
  fi
  sleep 2
done
fail 'Installed, but verification has not passed. Check DNS and ports 80/443, then see journalctl -u caddy -u willowbrook. Do not reinstall.'
