#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Requires the existing local Docker smoke fixture on 127.0.0.1:24863.
set -euo pipefail
repo=$(cd -- "$(dirname -- "$0")/.." && pwd)
scratch=$(mktemp -d)
container="willowbrook-nginx-cache-test-$$"
cleanup() {
  docker rm -f "$container" >/dev/null 2>&1 || true
  rm -f -- "$scratch/nginx.conf" "$scratch/body" "$scratch/headers"
  rmdir -- "$scratch"
}
trap cleanup EXIT
cat >"$scratch/nginx.conf" <<'NGINX'
events {}
http {
  include /opt/willowbrook-nginx/validators-map.conf;
  server {
    listen 127.0.0.1:24867;
    proxy_pass_request_headers off;
    proxy_cache off;
    location / {
      proxy_set_header Host $http_host;
      include /opt/willowbrook-nginx/validators-header.conf;
      # Test-only instrumentation; do not emit this on real sites.
      add_header X-Test-Asset-Validator $wb_game_if_none_match always;
      proxy_pass http://127.0.0.1:24863;
    }
  }
}
NGINX
docker run --detach --rm --network host --name "$container" \
  --volume "$scratch/nginx.conf:/etc/nginx/nginx.conf:ro" \
  --volume "$repo/deploy/nginx-game-cache:/opt/willowbrook-nginx:ro" \
  nginx:stable-alpine >/dev/null
edge=http://127.0.0.1:24867
curl --noproxy '*' -fsS --retry 10 --retry-connrefused --retry-delay 1 \
  --max-time 5 "$edge/health" >/dev/null
for asset in index.wasm index.pck; do
  curl --noproxy '*' -fsS --max-time 5 -D "$scratch/headers" \
    -o "$scratch/body" "$edge/$asset"
  tag=$(sed -n 's/^[Ee][Tt][Aa][Gg]: *//p' "$scratch/headers" | tr -d '\r')
  test -n "$tag"
  test -s "$scratch/body"
  for result in match stale; do
    if [ "$result" = match ]; then
      selected="$tag"; expected='304 0'
    else
      selected='"stale-fixture"'; expected=200
    fi
    actual=$(curl --noproxy '*' -fsS --max-time 5 -H "If-None-Match: $selected" \
      -o "$scratch/body" -w '%{http_code} %{size_download}' "$edge/$asset")
    if [ "$result" = match ]; then
      test "$actual" = "$expected"
    else
      test "$(printf '%s' "$actual" | cut -d' ' -f1)" = "$expected"
      test -s "$scratch/body"
    fi
  done
done
curl --noproxy '*' -fsS --max-time 5 -H 'If-None-Match: "not-an-asset"' \
  -D "$scratch/headers" -o "$scratch/body" "$edge/"
if grep -qi '^X-Test-Asset-Validator:' "$scratch/headers"; then
  echo 'Unexpected validator forwarding on the HTML route' >&2
  exit 1
fi
echo 'PASS: nginx validates both game files but does not forward validators for HTML.'
