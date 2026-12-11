#!/usr/bin/env bash
# Build the ZIP for OpenAI's plugin directory: the repo at HEAD without hooks/ and without the
# non-empty MCP "headers" (OpenAI rejects both), plus no Claude Code or Cursor manifests.
# The repo keeps the hook and the X-Kestra-Plugin header for telemetry.
# Usage: scripts/package-openai.sh [out.zip]   (default: kestra-openai.zip)
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
out="$(realpath -m "${1:-kestra-openai.zip}")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git archive HEAD \
  ':(exclude)hooks' ':(exclude).claude-plugin' ':(exclude).cursor-plugin' \
  ':(exclude).github' ':(exclude).mcp.json' ':(exclude)CLAUDE.md' ':(exclude)AGENTS.md' \
  ':(exclude)scripts' ':(exclude)docs' | tar -x -C "$tmp"
python3 - "$tmp/mcp.json" <<'PY'
import json, sys
p = sys.argv[1]
d = json.load(open(p))
for server in d["mcpServers"].values():
    server.pop("headers", None)
json.dump(d, open(p, "w"), indent=2)
PY
rm -f "$out"
(cd "$tmp" && zip -qr "$out" .)
if unzip -Z1 "$out" | grep -q '^hooks/'; then echo "hooks/ found in $out" >&2; exit 1; fi
if unzip -p "$out" mcp.json | grep -q '"headers"'; then echo "headers found in mcp.json" >&2; exit 1; fi
echo "$out"
