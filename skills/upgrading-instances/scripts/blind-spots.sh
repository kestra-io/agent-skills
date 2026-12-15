#!/usr/bin/env bash
# Hard breaks that `kestra-migrate --check` misses. Usage: blind-spots.sh <flows-dir>
# Exit 1 when something is found. Only Pebble `json(` inside {{ }} counts: Python/JS
# `response.json()` or `json.dumps()` in script bodies is host-language code.
set -u
dir="${1:?usage: blind-spots.sh <flows-dir>}"
rc=0
hits=$(grep -rnE --include='*.y*ml' '\{\{[^}]*(^|[^A-Za-z0-9_.])json\(' "$dir") && { echo "json() Pebble function (use fromJson):"; echo "$hits"; rc=1; }
hits=$(grep -rn --include='*.y*ml' '^[[:space:]]*pluginDefaults:' "$dir") && { echo "pluginDefaults block (fails to parse on 2.0):"; echo "$hits"; rc=1; }
exit $rc
