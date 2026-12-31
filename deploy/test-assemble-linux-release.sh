#!/bin/bash
# SPDX-License-Identifier: MIT
set -euo pipefail
script=$(realpath "$(dirname "$0")/assemble-linux-release.sh")
w=$(mktemp -d)
trap 'rm -rf -- "$w"' EXIT
src="$w/source/willowbrook"
mkdir -p "$src/web-export/.gzip" "$src/paintball-runtime/project" "$w/out" "$w/full" "$w/compact"
printf '%040d\n' 1 > "$src/BUILD-REVISION"
cp "$src/BUILD-REVISION" "$src/paintball-runtime/BUILD-REVISION"
printf 'identity wasm\n' > "$src/web-export/index.wasm"
printf 'identity pack\n' > "$src/web-export/index.pck"
gzip -c "$src/web-export/index.wasm" > "$src/web-export/.gzip/index.wasm.gz"
gzip -c "$src/web-export/index.pck" > "$src/web-export/.gzip/index.pck.gz"
printf 'worker fixture\n' > "$src/paintball-runtime/project/model file.txt"
(cd "$src/paintball-runtime" && find . -type f -print0 | sort -z | xargs -0 sha256sum) > "$w/worker.sums"
cp "$w/worker.sums" "$src/paintball-runtime/WORKER-SHA256SUMS"
(cd "$src" && find . -type f -print0 | sort -z | xargs -0 sha256sum) > "$w/source.sums"
cp "$w/source.sums" "$src/SHA256SUMS"
bash "$script" --compact "$src" "$w/out/compact.tar.gz"
cmp "$w/source.sums" "$src/SHA256SUMS"
test -f "$src/web-export/.gzip/index.pck.gz"
test -f "$src/web-export/.gzip/index.wasm.gz"
bash "$script" "$src" "$w/out/full.tar.gz"
for mode in full compact; do
  tar -xzf "$w/out/$mode.tar.gz" -C "$w/$mode"
  r="$w/$mode/willowbrook"
  (cd "$r" && sha256sum --strict --quiet -c SHA256SUMS)
  (cd "$r/paintball-runtime" && sha256sum --strict --quiet -c WORKER-SHA256SUMS)
  if grep -Fq '  ./' "$r/SHA256SUMS"; then echo 'Nonportable manifest'; exit 1; fi
  cmp "$src/web-export/index.pck" "$r/web-export/index.pck"
  cmp "$src/web-export/index.wasm" "$r/web-export/index.wasm"
  cmp "$src/paintball-runtime/project/model file.txt" "$r/paintball-runtime/project/model file.txt"
done
test -d "$w/full/willowbrook/web-export/.gzip"
test ! -e "$w/compact/willowbrook/web-export/.gzip"
# Bad source integrity must fail before creating a compact artifact.
printf 'corrupt\n' >> "$src/web-export/index.pck"
if bash "$script" --compact "$src" "$w/out/rejected.tar.gz"; then exit 1; fi
test ! -e "$w/out/rejected.tar.gz"
echo 'PASS compact and full Linux packaging, portable manifests, intact identity assets and worker, source preservation and corruption rejection.'
