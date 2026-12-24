#!/usr/bin/env bash
# This launcher is followed by a compressed runtime and a signed game.
set -euo pipefail
umask 077
(
  tmp=$(mktemp -d)
  trap 'rm -f -- "$tmp/server.tar.gz"; rmdir "$tmp"' EXIT
  tail -n +@LINE@ "$0" > "$tmp/server.tar.gz"
  printf '%s  %s\n' '@SHA@' "$tmp/server.tar.gz" | sha256sum -c -
  tar -tzf "$tmp/server.tar.gz" >/dev/null
  if [[ ${1:-} == --verify ]]; then exit 0; fi
  [[ $(uname -sm) == 'Linux x86_64' && $EUID != 0 ]] || { echo 'Use a normal user on 64-bit x86 Linux.'; exit 1; }
  base="$HOME/.local/share"
  mkdir -p "$base"
  if [[ -e "$base/willowbrook-server" ]]; then echo 'Already installed. Run ~/.local/share/willowbrook-server/start.sh'; exit 1; fi
  stage=$(mktemp -d "$base/willowbrook.XXXXXXXX")
  tar -xzf "$tmp/server.tar.gz" -C "$stage" --no-same-owner --no-same-permissions
  chmod 700 "$stage/node" "$stage/start.sh"
  "$stage/node" --version
  mv -T --no-clobber "$stage" "$base/willowbrook-server"
  [[ ! -e "$stage" ]] || { echo 'Already installed. Run ~/.local/share/willowbrook-server/start.sh'; exit 1; }
)
if [[ ${1:-} == --verify ]]; then exit 0; fi
echo 'To start again, run ~/.local/share/willowbrook-server/start.sh'
exec "$HOME/.local/share/willowbrook-server/start.sh"
exit 1
