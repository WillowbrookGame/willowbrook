#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Dedicated host only. Never edit the distribution Caddyfile or a household.
set -euo pipefail
set +x
umask 022
fail(){ echo "$*" >&2; exit 1; }
. /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == 24.04 && $EUID == 0 && $(uname -m) == x86_64 && -d /run/systemd/system ]] || fail 'Use a fresh Ubuntu 24.04 x64 VPS with systemd.'
domain=$1
shift
voice='' dry=0 retry=0 skipped=0
while (($#)); do
  case "$1" in
    --voice) [[ $# -gt 1 && -z $voice ]] || fail 'Specify one voice hostname.'; voice=$2; shift ;;
    --preflight) dry=1 ;;
    --retry) retry=1 ;;
    *) fail 'Use --vps GAME_DOMAIN [--voice VOICE_DOMAIN] [--preflight] [--retry]' ;;
  esac
  shift
done
src=$(cd "$(dirname "$0")" && pwd)
app=/opt/willowbrook-server
state=/var/lib/willowbrook
conf=/etc/willowbrook-managed
units=/etc/systemd/system
family="$state/family"
"$src/node" "$src/start.mjs" --check-vps
bundle=$(sha256sum < "$src/willowbrook-family.json")
valid_name(){ [[ $1 =~ ^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$ && ${#1} -le 253 ]]; }
valid_name "$domain" || fail 'Enter a lowercase game hostname.'
if [[ -n $voice ]]; then
  valid_name "$voice" && [[ $voice != "$domain" ]] || fail 'Voice requires a second, distinct hostname.'
fi
# This topology uses one directly assigned IPv4, without a CDN or NAT.
address(){
  "$src/node" --input-type=module - "$1" <<'JS'
import {resolve4,resolve6} from 'node:dns/promises';
import {networkInterfaces} from 'node:os';
const host=process.argv[2];
const v4=await resolve4(host),v6=await resolve6(host).catch(e=>{if(e.code!=='ENODATA')throw e;return [];});
const privateIp=/^(0|10|127|169\.254|172\.(1[6-9]|2\d|3[01])|192\.168|100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7]))\./;
if(v4.length!==1||v6.length||privateIp.test(v4[0])||!Object.values(networkInterfaces()).flat().some(i=>i.address===v4[0]&&!i.internal))
 throw Error('Use one direct A record on this VPS and no AAAA record for '+host);
console.log(v4[0]);
JS
}
ip=$(address "$domain") || fail 'Check the game DNS record and local public IPv4 address.'
if [[ -e $conf ]]; then
  [[ $retry == 1 && -f $conf/install && $(cat "$conf/install") == "$domain $bundle" ]] ||
    fail 'Existing setup found. Retry with the original installer, same domain and --retry.'
  if [[ -e $conf/voice-host && -n $voice ]]; then
    [[ $(cat "$conf/voice-host") == "$voice" ]] || fail 'Retry with the original voice hostname.'
  fi
  if [[ ( -e $family || -f $conf/initialized ) && ! -f $family/active.json ]]; then fail 'Incomplete household. Preserve the folder and recover from backup.'; fi
else
  # Ubuntu's javascript-common package installs a shared Apache snippet
  # even on machines without an Apache server or a configured site.
  for path in "$app" "$state" /etc/caddy /opt/willowbrook /etc/nginx /etc/apache2/apache2.conf /etc/apache2/sites-available /etc/apache2/sites-enabled; do
    [[ ! -e $path && ! -L $path ]] || fail "Existing $path detected. Use a fresh VPS or migrate."
  done
  for service in willowbrook willowbrook-edge willowbrook-voice caddy apache2 nginx; do
    if systemctl cat "$service.service" >/dev/null 2>&1; then fail "Existing $service service detected."; fi
  done
  if id willowbrook >/dev/null 2>&1 || command -v caddy >/dev/null || command -v apache2 >/dev/null || command -v nginx >/dev/null; then
    fail 'Existing Willowbrook or web server detected.'
  fi
  listeners=$(ss -Hlt 'sport = :80 or sport = :443 or sport = :24863 or sport = :2019')
  [[ -z $listeners ]] || fail 'TCP 80, 443, 2019 or 24863 is already in use.'
fi
echo "Game $domain -> $ip. Allow public TCP 80/443 for certificates, HTTPS and WSS. Keep TCP 24863 private."
if [[ -n $voice ]]; then
  echo "Voice $voice needs HTTPS/WSS on 443, direct UDP 7882 and TCP 7881. Keep TCP 7880 private. No TURN."
  if ! voiceip=$(address "$voice") || [[ $voiceip != "$ip" ]]; then
    echo 'Voice DNS must match the game IPv4. Continuing without new voice setup.' >&2
    skipped=1
    voice=''
    if ((dry)); then exit 1; fi
  elif ! systemctl is-active --quiet willowbrook-voice && [[ -n $(ss -Hlt 'sport = :7880 or sport = :7881')$(ss -Hlu 'sport = :7882') ]]; then
    echo 'Voice ports are occupied. Continuing without new voice setup.' >&2
    skipped=1
    voice=''
    if ((dry)); then exit 1; fi
  fi
fi
echo 'Check provider and host firewall rules manually. This host cannot verify inbound Internet access.'
if command -v ufw >/dev/null; then ufw status; fi
if ((dry)); then echo 'Preflight complete. No installation changes.'; exit 0; fi
read -r -p 'Have you checked these firewall rules? [y/N] ' answer </dev/tty
[[ $answer == y || $answer == Y ]] || fail 'Check firewall access before continuing.'
if [[ ! -e $family ]]; then
  read -rs -p 'Choose a family_owner password (10 to 100 characters): ' password </dev/tty
  echo
  read -rs -p 'Repeat password: ' again </dev/tty
  echo
  [[ $password == "$again" && ${#password} -ge 10 && ${#password} -le 100 ]] || fail 'Passwords must match and be 10 to 100 characters long.'
  unset again
fi
if [[ ! -e $conf ]]; then
  initial=$(mktemp -d /etc/willowbrook-managed.XXXXXXXX)
  printf '%s %s\n' "$domain" "$bundle" > "$initial/install"
  chmod 755 "$initial"
  mv -T --no-clobber "$initial" "$conf"
  [[ ! -e $initial ]] || fail 'Concurrent setup detected.'
fi
trap 'echo "Installation interrupted. Fix the reported problem and rerun the same command with --retry." >&2' ERR
if [[ ! -f $conf/packages ]]; then
  apt-get update
  # Fresh cloud images often start unattended-upgrades during first boot.
  DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=300 install -y --no-install-recommends caddy ca-certificates curl
  systemctl disable --now caddy
  touch "$conf/packages"
fi
if ! id willowbrook >/dev/null 2>&1; then
  useradd --system --create-home --home-dir "$state" --user-group --shell /usr/sbin/nologin willowbrook
fi
[[ $(getent passwd willowbrook | cut -d: -f6) == "$state" ]] || fail 'Unexpected service account home.'
chmod 700 "$state"
if [[ ! -e $app ]]; then
  stage=$(mktemp -d /opt/willowbrook-install.XXXXXXXX)
  install -m 644 "$src"/* "$stage/"
  chmod 755 "$stage" "$stage/node" "$stage/start.sh"
  mv -T "$stage" "$app"
fi
cmp "$app/willowbrook-family.json" "$src/willowbrook-family.json"
cd "$app"
if [[ ! -e $family ]]; then
  printf '%s\n' "$password" | runuser -u willowbrook -- env WILLOWBROOK_HOME="$family" "$app/node" "$app/start.mjs" --init-owner
  unset password
fi
touch "$conf/initialized"
# Only write new files. Refuse drift instead of replacing operator edits.
managed_file(){
  local tmp
  tmp=$(mktemp "$conf/new.XXXXXXXX")
  cat > "$tmp"
  if [[ -e $1 || -L $1 ]]; then
    cmp -s "$tmp" "$1" || fail "Unexpected configuration in $1. Review it before retrying."
    rm -- "$tmp"
  else
    chmod 644 "$tmp"
    mv -T "$tmp" "$1"
  fi
}
managed_file "$units/willowbrook.service" <<UNIT
[Unit]
Description=Willowbrook Family Server
Wants=network-online.target willowbrook-edge.service
After=network-online.target willowbrook-edge.service willowbrook-voice.service

[Service]
User=willowbrook
Group=willowbrook
Environment=WILLOWBROOK_HOME=$family
Environment=WILLOWBROOK_HTTPS_ORIGIN=https://$domain
Environment=WILLOWBROOK_MANAGED_PAINTBALL=1
EnvironmentFile=-$conf/voice.env
WorkingDirectory=$app
ExecStart=$app/node $app/start.mjs --verify-start
Restart=on-failure
RestartSec=15
UMask=0077
PrivateTmp=true
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=$state

[Install]
WantedBy=multi-user.target
UNIT
managed_file "$units/willowbrook-edge.service" <<UNIT
[Unit]
Description=Willowbrook HTTPS
After=network-online.target

[Service]
User=caddy
Group=caddy
ExecStart=/usr/bin/caddy run --config $conf/Caddyfile
ExecReload=/usr/bin/caddy reload --config $conf/Caddyfile
AmbientCapabilities=CAP_NET_BIND_SERVICE
Restart=on-failure
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
UNIT
managed_file "$conf/Caddyfile" <<CADDY
{
  log {
    exclude http.log.error
  }
}
$domain {
  reverse_proxy 127.0.0.1:24863 {
    header_up -Forwarded
    header_up -X-Forwarded-*
    header_up -X-Original-Host
    header_up -X-Original-Url
    header_up -X-Rewrite-Url
  }
}
import $conf/*.site
CADDY
caddy validate --config "$conf/Caddyfile"
systemctl daemon-reload
systemctl enable --now willowbrook-edge willowbrook
ready(){
  for attempt in {1..120}; do
    if curl -fsS --max-time 3 "https://$domain/ready" 2>/dev/null | grep -qx 'Willowbrook ready'; then return 0; fi
    sleep 2
  done
  return 1
}
ready || fail 'Game verification failed. Check DNS, firewall and journalctl -u willowbrook-edge -u willowbrook then use --retry.'
echo "Parent Desk https://$domain/parent.html (family_owner). Player link https://$domain/"
if ((skipped)); then fail 'The game is ready. Fix the voice preflight error and rerun the same command with --retry.'; fi
if [[ -n $voice ]]; then
  # Retry using the helper shipped with this verified installer. Leave
  # the installed launcher and household untouched.
  bash "$src/relay.sh" "$voice" "$ip" "$domain" || {
    echo 'Optional voice setup failed. Fix the reported issue and repeat with --retry. Game credentials are unchanged.' >&2
    exit 1
  }
fi
