#!/bin/bash
# SPDX-License-Identifier: MIT
# Import a fresh, private worker project for a non-container Willowbrook install.
# This does not change a launcher, restart a service, or read an account store.
set -euo pipefail
umask 077
if [[ ( $# != 3 && $# != 4 ) || $(uname -s) != Linux || $EUID == 0 ]]; then
  echo 'Usage (unprivileged Linux): prepare-paintball-worker-project.sh VERIFIED_RELEASE GODOT NEW_PROJECT [FLOOR_TEST]' >&2
  exit 2
fi
src=$(realpath -e -- "$1")
godot=$(realpath -e -- "$2")
parent=$(realpath -e -- "$(dirname -- "$3")")
name=$(basename -- "$3")
[[ "$name" != . && "$name" != .. ]]
out="$parent/$name"
[[ -x "$godot" && ! -e "$out" && ! -L "$out" ]]
test_src=${4:-$src/game/test_paintball_worker_floor.gd}
test_src=$(realpath -e -- "$test_src")
[[ -f "$test_src" ]]
rev=$(cat -- "$src/BUILD-REVISION")
[[ $rev =~ ^[0-9a-f]{40}$ ]]
(cd -- "$src" && sha256sum --quiet --check --strict SHA256SUMS)
[[ $("$godot" --version) == 4.7.2.stable.official.ed1daf0bf ]]
stage=$(mktemp -d -- "$parent/.paintball-project.XXXXXXXX")
cleanup() {
  [[ "$stage" == "$parent"/.paintball-project.* && -d "$stage" && ! -L "$stage" ]] &&
    rm -rf -- "$stage"
}
trap cleanup EXIT
project="$stage/project"
mkdir -p -- "$project" "$stage/home"
cp -a -- "$src/game" "$src/browser-preview" "$src/project.godot" "$src/BUILD-REVISION" "$project/"
node "$src/browser-preview/stage-shared-world.mjs" "$project" worker
install -m 0644 -- "$test_src" "$project/game/test_paintball_worker_floor.gd"
export HOME="$stage/home" XDG_DATA_HOME="$stage/data" XDG_CONFIG_HOME="$stage/config" XDG_CACHE_HOME="$stage/cache"
cd -- "$stage"
timeout 180 "$godot" --headless --path "$project" --editor --import --quit > import.log 2>&1 || {
  tail -n 40 import.log >&2
  exit 1
}
if grep -E 'SCRIPT ERROR|ERROR: Failed to (load|import)' import.log; then exit 1; fi
timeout 30 "$godot" --headless --path "$project" --script res://game/test_paintball_worker_floor.gd | tee floor.log
grep -Fx 'PASS: Paintball worker 2-player round start, jump, and landing' floor.log
grep -Fx 'PASS: Paintball worker 4-player round start, jump, and landing' floor.log
cd -- "$parent"
mv -T --no-clobber -- "$project" "$out"
[[ ! -e "$project" && -d "$out" && ! -L "$out" ]]
printf 'PAINTBALL_WORKER_PROJECT_READY=%s\nWORKER_REVISION=%s\n' "$out" "$rev"
