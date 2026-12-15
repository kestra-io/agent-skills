#!/usr/bin/env bash
# Skills install one folder at a time, so each skill carries a copy of the root references.md.
# Usage: scripts/sync-references.sh [--check]   (--check fails when a copy has drifted)
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
rc=0
for d in skills/*/; do
  dst="${d}references/sources.md"
  if [ "${1:-}" = "--check" ]; then
    cmp -s references.md "$dst" || { echo "out of date: $dst" >&2; rc=1; }
  else
    mkdir -p "${d}references"; cp references.md "$dst"
  fi
done
exit $rc
