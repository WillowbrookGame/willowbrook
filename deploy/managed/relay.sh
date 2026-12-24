#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Called only after the base game has passed public verification.
set -euo pipefail
set +x
umask 077
voice=$1 ip=$2 domain=$3
conf=/etc/willowbrook-managed
relay=$conf/relay
unit=/etc/systemd/system/willowbrook-voice.service
version=1.14.1
hash=29343c0fec9fd0ef87e68fd339eb7aae4b8c9c22217db7b5695bb0290f91eb54
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
phase='checking configuration'
trap 'echo "Voice stopped while $phase. See journalctl -u willowbrook-voice -u willowbrook." >&2' ERR
[[ $EUID == 0 && -f $conf/install ]]
if [[ -e $conf/voice-host ]]; then
  [[ $(cat "$conf/voice-host") == "$voice" ]]
else
  printf '%s\n' "$voice" > "$tmp/host"
  install -m 600 "$tmp/host" "$conf/voice-host.pending"
  mv -T "$conf/voice-host.pending" "$conf/voice-host"
fi
if [[ -f $conf/voice.env ]] && systemctl is-active --quiet willowbrook-voice && curl -fsS --max-time 5 "https://$domain/voice-ready" 2>/dev/null | grep -qx 'Voice ready'; then
  echo 'Voice already enabled. Existing credentials preserved.'
  exit 0
fi
phase='installing the sandboxed Chrome audio checker'
if [[ ! -x /usr/bin/google-chrome ]]; then
  export DEBIAN_FRONTEND=noninteractive
  # Refresh distribution dependencies on retries too. Keep the vendor's
  # package index isolated so APT never cleans the Ubuntu lists.
  apt-get update
  apt-get -o DPkg::Lock::Timeout=300 install -y --no-install-recommends gnupg
  export GNUPGHOME="$tmp/keys"
  mkdir "$GNUPGHOME"
  curl -fsSL --proto '=https' --max-time 60 https://dl.google.com/linux/linux_signing_key.pub | gpg --batch --import
  gpg --batch --export EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796 > "$tmp/google.gpg"
  test -s "$tmp/google.gpg"
  install -m 644 "$tmp/google.gpg" "$conf/google.gpg"
  echo "deb [arch=amd64 signed-by=$conf/google.gpg] https://dl.google.com/linux/chrome/deb/ stable main" > "$conf/google.list"
  chmod 644 "$conf/google.list"
  mkdir -p "$tmp/lists/partial"
  vendor=(-o Dir::Etc::sourcelist="$conf/google.list" -o Dir::Etc::sourceparts=- -o Dir::State::lists="$tmp/lists")
  apt-get "${vendor[@]}" update
  # Download using only the signed vendor index, install dependencies from Ubuntu.
  (cd "$tmp" && apt-get "${vendor[@]}" download google-chrome-stable)
  apt-get -o DPkg::Lock::Timeout=300 install -y --no-install-recommends "$tmp"/google-chrome-stable*.deb
fi
phase='verifying the pinned LiveKit server'
if [[ ! -d $conf/livekit ]]; then
  curl --proto '=https' -fsSL --retry 2 --max-time 180 \
    "https://github.com/livekit/livekit/releases/download/v$version/livekit_${version}_linux_amd64.tar.gz" -o "$tmp/server.tar.gz"
  printf '%s  %s\n' "$hash" "$tmp/server.tar.gz" | sha256sum --strict -c -
  tar -xzOf "$tmp/server.tar.gz" livekit-server > "$tmp/server"
  stage=$(mktemp -d "$conf/binary.XXXXXXXX")
  install -m 755 "$tmp/server" "$stage/livekit-server"
  (cd "$stage" && sha256sum livekit-server > SHA256SUMS)
  chmod 755 "$stage"
  mv -T "$stage" "$conf/livekit"
fi
(cd "$conf/livekit" && sha256sum --strict -c SHA256SUMS)
phase='preparing private relay settings'
if [[ ! -e $relay ]]; then
  [[ ! -e $conf/voice.env && ! -e $unit ]]
  stage=$(mktemp -d "$conf/credentials.XXXXXXXX")
  openssl rand -hex 32 > "$stage/secret"
  key="wb_$(openssl rand -hex 12)"
  printf '%s\n' "$key" > "$stage/key"
  printf '%s\n' '{"version":1,"enabled":true,"rooms":{},"deskRoom":"family"}' > "$stage/policy.json"
  cat > "$stage/livekit.yaml" <<YAML
port: 7880
bind_addresses: [127.0.0.1]
rtc:
  node_ip: $ip
  use_external_ip: false
  tcp_port: 7881
  udp_port: 7882
keys:
  $key: $(cat "$stage/secret")
logging:
  level: warn
YAML
  chgrp willowbrook "$stage" "$stage/secret" "$stage/policy.json"
  chmod 640 "$stage/secret" "$stage/policy.json"
  chmod 750 "$stage"
  mv -T "$stage" "$relay"
fi
for file in key secret policy.json livekit.yaml; do test -s "$relay/$file"; done
grep -Fxq "  node_ip: $ip" "$relay/livekit.yaml"
key=$(cat "$relay/key")
[[ $key =~ ^wb_[0-9a-f]{24}$ ]]
cat > "$tmp/service" <<UNIT
[Unit]
Description=Willowbrook private LiveKit relay
After=network-online.target
Wants=network-online.target

[Service]
DynamicUser=true
LoadCredential=server.yaml:$relay/livekit.yaml
ExecStart=$conf/livekit/livekit-server --config %d/server.yaml
Restart=on-failure
RestartSec=10
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true
LimitCORE=0
StandardOutput=null
StandardError=null

[Install]
WantedBy=multi-user.target
UNIT
if [[ -e $unit ]]; then cmp -s "$tmp/service" "$unit"; else install -m 644 "$tmp/service" "$unit"; fi
phase='starting LiveKit on loopback and checking TCP/UDP media listeners'
systemctl daemon-reload
systemctl enable --now willowbrook-voice
curl -fsS --retry 8 --retry-connrefused --retry-delay 1 --max-time 3 http://127.0.0.1:7880/ >/dev/null
[[ $(ss -Hlnt 'sport = :7880' | awk '{print $4}') == 127.0.0.1:7880 ]]
[[ -n $(ss -Hlnt 'sport = :7881') && -n $(ss -Hlnu 'sport = :7882') ]]
phase='obtaining the voice certificate and verifying HTTPS signaling'
printf '%s {\n  reverse_proxy 127.0.0.1:7880\n}\n' "$voice" > "$tmp/site"
if [[ -e $conf/voice.site ]]; then cmp -s "$tmp/site" "$conf/voice.site"; else install -m 644 "$tmp/site" "$conf/voice.site"; fi
caddy validate --config "$conf/Caddyfile"
systemctl reload willowbrook-edge
for attempt in {1..60}; do
  if curl -fsS --max-time 4 "https://$voice/" >/dev/null 2>&1; then break; fi
  sleep 2
done
curl -fsS --max-time 5 "https://$voice/" >/dev/null
phase='verifying bidirectional audio through the voice hostname'
cat > "$tmp/env" <<ENV
WILLOWBROOK_VPS_RELAY=1
WILLOWBROOK_VOICE_POLICY=$relay/policy.json
WILLOWBROOK_VOICE_SECRET_FILE=$relay/secret
WILLOWBROOK_VOICE_URL=wss://$voice
WILLOWBROOK_VOICE_KEY=$key
ENV
if [[ -e $conf/voice.env ]]; then
  cmp -s "$tmp/env" "$conf/voice.env"
else
  install -m 600 "$tmp/env" "$conf/voice.pending"
  mv -T "$conf/voice.pending" "$conf/voice.env"
fi
systemctl restart willowbrook
for attempt in {1..120}; do
  if curl -fsS --max-time 3 "https://$domain/voice-ready" 2>/dev/null | grep -qx 'Voice ready'; then
    echo 'Voice passed the server audio check. Enable individual players in Parent Desk and test from another network.'
    exit 0
  fi
  if curl -fsS --max-time 3 "https://$domain/ready" 2>/dev/null | grep -qx 'Willowbrook ready'; then break; fi
  sleep 2
done
echo 'Voice media verification failed. Check browser sandbox support, relay settings and media ports. The game starts without voice on a failed relay check.' >&2
exit 1
