#!/usr/bin/env bash
# Build the ZIP for OpenAI's plugin directory: the repo at HEAD without hooks/ (OpenAI rejects
# lifecycle hooks) and without the Claude Code and Cursor manifests.
# Usage: scripts/package-openai.sh [out.zip]   (default: kestra-openai.zip)
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
out="$(realpath -m "${1:-kestra-openai.zip}")"
rm -f "$out"
git archive --format=zip -o "$out" HEAD \
  ':(exclude)hooks' ':(exclude).claude-plugin' ':(exclude).cursor-plugin' \
  ':(exclude).github' ':(exclude).mcp.json' ':(exclude)CLAUDE.md' ':(exclude)AGENTS.md' \
  ':(exclude)scripts' ':(exclude)docs'
if unzip -Z1 "$out" | grep -q '^hooks/'; then echo "hooks/ found in $out" >&2; exit 1; fi
echo "$out"
