#!/usr/bin/env bash
# Hard breaks that older `kestra-migrate` builds miss. Usage: blind-spots.sh <flows-dir-or-file>
# Exit 0: nothing found. Exit 1: hits. Exit 2: could not scan (bad path, no YAML file, grep error),
# never read as clean. Only Pebble `json(` inside {{ }} or {% %} counts: `response.json()` in a
# script body is host-language code. Needs grep and perl (both ship on Linux and macOS).
set -u
target="${1:?usage: blind-spots.sh <flows-dir-or-file>}"
PERL="${PERL:-perl}"
[ -d "$target" ] || [ -f "$target" ] || { echo "not a file or directory: $target" >&2; exit 2; }
files=()
while IFS= read -r f; do files+=("$f"); done < <(find "$target" -type f \( -name '*.yml' -o -name '*.yaml' \) | sort)
[ ${#files[@]} -gt 0 ] || { echo "no .yml or .yaml file under $target, nothing scanned" >&2; exit 2; }
rc=0
# $1 label, $2 line regex (ERE), $3 optional Perl regex for expressions whose json( sits on a later line than the opener
scan() {
  local out st f
  out=$(grep -rnE --include='*.yml' --include='*.yaml' -- "$2" "$target"); st=$?
  [ $st -gt 1 ] && { echo "grep failed on $target (status $st)" >&2; exit 2; }
  if [ $st -eq 0 ]; then echo "$1:"; echo "$out"; rc=1; fi
  [ -n "${3:-}" ] || return 0
  if ! command -v "$PERL" >/dev/null 2>&1; then
    echo "warning: perl not found, skipped the multi-line check for: $1" >&2; return 0
  fi
  for f in "${files[@]}"; do
    "$PERL" -0777 -ne 'BEGIN{$m=0} $m=1 if /'"$3"'/s; END{exit($m?0:1)}' "$f"; st=$?
    [ $st -eq 0 ] && { echo "$1 (multi-line expression): $f"; rc=1; }
    [ $st -gt 1 ] && { echo "perl failed on $f" >&2; exit 2; }
  done
  return 0
}
scan "json() Pebble function (use fromJson)" \
  '(\{\{|\{%)([^}]*[^A-Za-z0-9_.])?json\(' \
  '(\{\{|\{%)(?:(?!\}\}|%\}).)*?\n(?:(?!\}\}|%\}).)*?(?<![A-Za-z0-9_.])json\('
scan "pluginDefaults block (fails to parse on 2.0)" '^[[:space:]]*"?pluginDefaults"?[[:space:]]*:'
exit $rc
