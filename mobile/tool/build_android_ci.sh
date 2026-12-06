#!/usr/bin/env bash
set -euo pipefail

# Flutter retries Gradle after only 100 ms. Preserve a useful backoff for
# dependency-service throttling, but never retry a compiler/test failure.
evently_build_log="$(mktemp)"
trap 'rm -f "$evently_build_log"' EXIT
for evently_attempt in 1 2 3; do
  if flutter "$@" 2>&1 | tee "$evently_build_log"; then
    exit 0
  fi
  if (( evently_attempt < 3 )) && grep -Eq 'Received status code (429|503)|HTTP (429|503)' "$evently_build_log"; then
    echo "Dependency service is temporarily unavailable; retry $evently_attempt/2."
    sleep "$((evently_attempt * 20))"
  else
    exit 1
  fi
done
exit 1
