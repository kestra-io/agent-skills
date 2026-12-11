#!/usr/bin/env bash
# Fail if an agent file names something that is neither a skill folder nor another agent.
set -eu
cd "$(dirname "$0")/.."
rc=0
for f in agents/*.md; do
  for s in $(grep -oE '`[a-z0-9-]+`' "$f" | tr -d '`' | sort -u); do
    [ -d "skills/$s" ] || [ -f "agents/$s.md" ] || { echo "$f: unknown skill or agent '$s'"; rc=1; }
  done
done
exit $rc
