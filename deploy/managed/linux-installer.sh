#!/usr/bin/env bash
# This launcher is followed by a compressed runtime and a signed game.
set -euo pipefail
umask 077
(
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  tail -n +@LINE@ "$0" > "$tmp/server.tar.gz"
  printf '%s  %s\n' '@SHA@' "$tmp/server.tar.gz" | sha256sum -c -
  tar -tzf "$tmp/server.tar.gz" >/dev/null
  if [[ ${1:-} == --verify ]]; then exit 0; fi
  if [[ ${1:-} == --vps ]]; then
    [[ $# -ge 2 && $(uname -sm) == 'Linux x86_64' && $EUID == 0 ]] || { echo 'Use sudo bash Willowbrook-Linux-x64.run --vps play.example.com on a fresh Ubuntu 24.04 x64 VPS.'; exit 1; }
    mkdir "$tmp/server"
    tar -xzf "$tmp/server.tar.gz" -C "$tmp/server" --no-same-owner --no-same-permissions
    chmod 700 "$tmp/server/node"
    bash "$tmp/server/vps.sh" "${@:2}"
    exit 0
  fi
  [[ $# == 0 || ( $# == 1 && $1 == --extract ) ]] || { echo 'Unknown installation option.'; exit 1; }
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
if [[ ${1:-} == --verify || ${1:-} == --vps ]]; then exit 0; fi
echo 'To start again, run ~/.local/share/willowbrook-server/start.sh'
if [[ ${1:-} == --extract ]]; then exit 0; fi
exec "$HOME/.local/share/willowbrook-server/start.sh"
exit 1
