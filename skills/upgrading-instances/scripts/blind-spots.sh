#!/usr/bin/env bash
# Hard breaks that older `kestra-migrate` builds miss. Usage: blind-spots.sh <flows-dir-or-file>
# Exit 0: nothing found. Exit 1: hits. Exit 2: could not scan (bad path or grep error), never read as clean.
# Only Pebble `json(` inside {{ }} or {% %} counts: `response.json()` in a script body is host-language code.
set -u
target="${1:?usage: blind-spots.sh <flows-dir-or-file>}"
[ -d "$target" ] || [ -f "$target" ] || { echo "not a file or directory: $target" >&2; exit 2; }
rc=0
# $1 label, $2 line regex (ERE), $3 optional multi-line regex (PCRE, files only)
scan() {
  local out st
  out=$(grep -rnE --include='*.yml' --include='*.yaml' -- "$2" "$target"); st=$?
  [ $st -eq 2 ] && { echo "grep failed on $target" >&2; exit 2; }
  [ $st -eq 0 ] && { echo "$1:"; echo "$out"; rc=1; }
  [ -n "${3:-}" ] || return 0
  out=$(grep -rPzl --include='*.yml' --include='*.yaml' -- "$3" "$target"); st=$?
  [ $st -eq 2 ] && { echo "grep failed on $target" >&2; exit 2; }
  [ $st -eq 0 ] && { echo "$1 (multi-line expression, see file):"; echo "$out"; rc=1; }
  return 0
}
scan "json() Pebble function (use fromJson)" \
  '(\{\{|\{%)([^}]*[^A-Za-z0-9_.])?json\(' \
  '(?s)(\{\{|\{%)(?:(?!\}\}|%\}).)*?(?<![A-Za-z0-9_.])json\('
scan "pluginDefaults block (fails to parse on 2.0)" '^[[:space:]]*"?pluginDefaults"?[[:space:]]*:'
exit $rc
