#!/usr/bin/env bash
# Usage: next-version.sh <latest-tag-or-empty> < NUL-separated commit messages (first = head, newest first)
# Prints the next tag, or nothing when no release is due. Rules: see .github/workflows/bump-version.yml.
set -euo pipefail
latest=${1:-}
if [ -z "$latest" ]; then echo "v1.0.0"; exit 0; fi
printf '%s' "$latest" | grep -qE '^v[0-9]+\.[0-9]+\.[0-9]+(-.+)?$' \
  || { echo "Base tag $latest is not vX.Y.Z[-prerelease]" >&2; exit 1; }
rank() { case "$1" in none) echo 0 ;; patch) echo 1 ;; minor) echo 2 ;; *) echo 3 ;; esac; }
bump=none; skip=0; i=0
while IFS= read -r -d '' rec; do
  subj=$(printf '%s' "$rec" | sed -n '/./{p;q;}')
  if [ "$i" -eq 0 ] && { printf '%s' "$subj" | grep -qF '[skip release]' \
       || printf '%s' "$rec" | grep -qE '^[[:space:]]*\[skip release\][[:space:]]*$'; }; then skip=1; fi
  i=$((i + 1))
  this=none
  if printf '%s' "$subj" | grep -qE '^[a-z]+(\([^)]*\))?!?:[[:space:]]'; then
    type=$(printf '%s' "$subj" | sed -E 's/^([a-z]+).*/\1/')
    scope=$(printf '%s' "$subj" | sed -nE 's/^[a-z]+\(([^)]*)\).*/\1/p')
    case "$type" in
      feat) this=minor ;;
      fix|perf|build|refactor) this=patch ;;
      chore) [ "$scope" = deps ] && this=patch ;;
    esac
    printf '%s' "$subj" | grep -qE '^[a-z]+(\([^)]*\))?!:' && this=major
    # BREAKING CHANGE counts only in the last paragraph (the footer), and only on a commit that already bumps
    if [ "$this" != none ]; then
      printf '%s\n' "$rec" | awk 'BEGIN{RS=""} END{print}' | grep -qE '^BREAKING[ -]CHANGE:' && this=major
    fi
  fi
  [ "$(rank "$this")" -gt "$(rank "$bump")" ] && bump=$this
done
if [ "$skip" -eq 1 ] || [ "$bump" = none ]; then exit 0; fi
core=${latest#v}; core=${core%%-*}
IFS=. read -r maj min pat <<< "$core"
case "$latest" in
  *-*)
    n=$(printf '%s' "${latest#*-}" | sed -nE 's/^rc\.?([0-9]+)$/\1/p')
    [ -n "$n" ] || { echo "Unrecognised prerelease tag $latest, tag GA by hand" >&2; exit 1; }
    echo "v$core-rc.$((n + 1))" ;;
  *)
    case "$bump" in
      major) echo "v$((maj + 1)).0.0" ;;
      minor) echo "v$maj.$((min + 1)).0" ;;
      patch) echo "v$maj.$min.$((pat + 1))" ;;
    esac ;;
esac
