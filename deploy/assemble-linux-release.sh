#!/bin/bash
# SPDX-License-Identifier: MIT
set -euo pipefail
require_voice=0
compact=0
while [[ ${1-} == --require-voice || ${1-} == --compact ]]; do
  if [[ $1 == --require-voice ]]; then require_voice=1; else compact=1; fi
  shift
done
if [[ $# != 2 ]]; then
  echo 'Usage: assemble-linux-release.sh [--require-voice] [--compact] STAGED_WILLOWBROOK_DIR NEW_ARCHIVE.tar.gz' >&2
  exit 2
fi
src=$(realpath -e -- "$1")
base=$(realpath -e -- "$(dirname -- "$2")")
out="$base/$(basename -- "$2")"
[[ $(basename -- "$src") == willowbrook && $out == *.tar.gz && $out != "$src"/* && ! -e $out && ! -L $out ]]
[[ -f $src/BUILD-REVISION && -f $src/SHA256SUMS && -f $src/paintball-runtime/WORKER-SHA256SUMS ]]
cmp -- "$src/BUILD-REVISION" "$src/paintball-runtime/BUILD-REVISION"
(cd "$src" && sha256sum --quiet -c SHA256SUMS)
(cd "$src/paintball-runtime" && sha256sum --quiet -c WORKER-SHA256SUMS)
if find "$src" \( ! -type f -a ! -type d \) -print -quit | grep -q .; then
  echo 'Unexpected link or special file in release' >&2
  exit 1
fi
if ((require_voice)) || [[ -e "$src/web-export/voice-sdk" || -L "$src/web-export/voice-sdk" ]]; then
  node "$src/browser-preview/check-family-voice-release.mjs" preflight "$src/web-export"
fi
# Staged source contains no live data. Rebuild the top-level manifest to cover
# the same-revision Godot worker as well as source and prebuilt browser files.
stage=$(mktemp -d -- "$base/.willowbrook-package.XXXXXXXX")
cleanup() { if [[ $stage == "$base"/.willowbrook-package.* && -d $stage && ! -L $stage ]]; then rm -rf -- "$stage"; fi; }
trap cleanup EXIT
pack="$src"
if ((compact)); then
  # The compressed download variants are optional: serve dynamic gzip when
  # absent. Do not remove them from the normal, independently staged release.
  pack="$stage/willowbrook"
  cp -a -- "$src" "$pack"
  gzip_dir="$pack/web-export/.gzip"
  if [[ -e "$gzip_dir" ]]; then
    [[ -d "$gzip_dir" ]]
    rm -f -- "$gzip_dir/index.wasm.gz" "$gzip_dir/index.pck.gz"
    rmdir -- "$gzip_dir" # refuse unexpected entries instead of dropping them
  fi
fi
# Managed verifyTree requires portable relative names, never ./ prefixes.
(cd "$pack" && find . -type f ! -path ./SHA256SUMS -printf '%P\0' | LC_ALL=C sort -z | xargs -0 sha256sum --) > "$stage/manifest"
install -m 0644 -- "$stage/manifest" "$pack/SHA256SUMS"
(cd "$pack" && sha256sum --quiet -c SHA256SUMS)
tar --sort=name --owner=0 --group=0 --numeric-owner -czf "$stage/release.tar.gz" -C "$(dirname -- "$pack")" willowbrook
if ((compact)); then
  # Match the existing managed release validator (512 MiB), including older
  # installed launchers. Fail closed if content growth exceeds the limit.
  bytes=$(stat -c %s -- "$stage/release.tar.gz")
  if ((bytes > 512*1024*1024)); then
    echo "Compact release still exceeds the managed archive limit: $bytes bytes" >&2
    exit 1
  fi
fi
mv -T --no-clobber -- "$stage/release.tar.gz" "$out"
test ! -e "$stage/release.tar.gz"
sha256sum -- "$out"
