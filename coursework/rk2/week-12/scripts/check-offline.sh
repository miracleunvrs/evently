#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT
rustc --edition 2021 --test programs/evently_treasury/src/event.rs -o "$TMP_DIR/event-tests"
"$TMP_DIR/event-tests"
if [ -f programs/evently_treasury/src/math.rs ]; then
  rustc --edition 2021 --test programs/evently_treasury/src/math.rs -o "$TMP_DIR/math-tests"
  "$TMP_DIR/math-tests"
fi
if [ -d app ]; then node --experimental-strip-types --test tests/frontend.test.mjs; fi
echo "Offline checks passed. This does not confirm a Solana build or deployment."
