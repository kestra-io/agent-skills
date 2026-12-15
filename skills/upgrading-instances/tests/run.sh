#!/usr/bin/env bash
# Run: skills/upgrading-instances/tests/run.sh
set -u
here="$(cd "$(dirname "$0")" && pwd)"; s="$here/../scripts/blind-spots.sh"; f="$here/fixtures"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
fail=0
cp "$f/clean.yml" "$t/"; "$s" "$t" >/dev/null && echo "ok: clean passes" || { echo "FAIL: clean flagged"; fail=1; }
cp "$f/bad.yml" "$t/";   out=$("$s" "$t"); [ $? -eq 1 ] && echo "ok: bad fails" || { echo "FAIL: bad not flagged"; fail=1; }
echo "$out" | grep -q 'bad.yml:3:.*pluginDefaults' && echo "$out" | grep -q 'bad.yml:9:.*json(' && echo "ok: both located" || { echo "FAIL: hits missing"; fail=1; }
echo "$out" | grep -q 'clean.yml' && { echo "FAIL: false positive"; fail=1; } || echo "ok: no false positive"
exit $fail
