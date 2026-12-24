#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Run only on a trusted release build host, before signing.
set -euo pipefail
[[ $# == 3 && $(uname -sm) == 'Linux x86_64' && $EUID != 0 ]] || exit 2
archive=$(realpath -e "$1")
zip=$(realpath -e "$2")
out=$(realpath -m "$3")
[[ ! -e $out && ! -L $out ]]
engine=Godot_v4.7.2-stable_linux.x86_64
printf '%s  %s\n' cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4 "$zip" | sha256sum --strict -c -
[[ $(unzip -Z1 "$zip") == "$engine" ]]
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
tar -xzf "$archive" -C "$stage" --no-same-owner
root="$stage/willowbrook"
runtime="$root/paintball-runtime"
mkdir "$runtime"
unzip -p "$zip" "$engine" > "$runtime/$engine"
chmod 755 "$runtime/$engine"
install -m 755 "$root/deploy/godot-paintball-stdio" "$runtime/"
bash "$root/deploy/prepare-paintball-worker-project.sh" "$root" "$runtime/$engine" "$stage/project"
mv "$stage/project" "$runtime/project"
# Strip editor session files and local paths. Only imported project data ships.
rm -rf -- "$runtime/project/.godot/editor"
cp "$root/web-export/GODOT-NOTICES.txt" "$runtime/"
echo 'Official Godot 4.7.2 Linux x86-64 https://github.com/godotengine/godot/tree/4.7.2-stable' > "$runtime/GODOT-SOURCE.txt"
(cd "$root" && find . -type f ! -path ./SHA256SUMS -printf '%P\0' | LC_ALL=C sort -z | xargs -0 sha256sum) > "$stage/manifest"
mv "$stage/manifest" "$root/SHA256SUMS"
tar -czf "$stage/game.tar.gz" -C "$stage" willowbrook
( set -C; cat "$stage/game.tar.gz" > "$out" )
