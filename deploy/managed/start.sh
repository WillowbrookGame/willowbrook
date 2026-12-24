#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ -x ./node ]; then exec ./node start.mjs "$@"; fi
exec node start.mjs "$@"
