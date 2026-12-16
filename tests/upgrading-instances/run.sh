#!/usr/bin/env bash
# Run: tests/upgrading-instances/run.sh
set -u
here="$(cd "$(dirname "$0")" && pwd)"; s="$here/../../skills/upgrading-instances/scripts/blind-spots.sh"; f="$here/fixtures"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
fail=0; ok(){ echo "ok: $1"; }; no(){ echo "FAIL: $1"; fail=1; }
cp "$f/clean.yml" "$t/"; "$s" "$t" >/dev/null && ok "clean passes" || no "clean flagged"
"$s" "$t/missing" >/dev/null 2>&1; [ $? -eq 2 ] && ok "missing path exits 2" || no "missing path not exit 2"
cp "$f/bad.yml" "$t/"; out=$("$s" "$t"); [ $? -eq 1 ] && ok "bad exits 1" || no "bad not exit 1"
echo "$out" | grep -q 'bad.yml:3:.*pluginDefaults' && echo "$out" | grep -q 'bad.yml:9:.*json(' && ok "both located" || no "hits missing"
echo "$out" | grep -q 'clean.yml' && no "false positive" || ok "no false positive"
t2=$(mktemp -d); cp "$f/bad-forms.yml" "$t2/"; out=$("$s" "$t2"); [ $? -eq 1 ] && ok "forms exit 1" || no "forms not exit 1"
echo "$out" | grep -q 'bad-forms.yml:6:' && ok "no-space form" || no "no-space form missed"
echo "$out" | grep -q 'bad-forms.yml:9:' && ok "tag form" || no "tag form missed"
echo "$out" | grep -q 'multi-line.*' && echo "$out" | grep -q 'bad-forms.yml$' && ok "multi-line form" || no "multi-line form missed"
t3=$(mktemp -d); cp "$f/bad-quoted.yml" "$t3/"; "$s" "$t3" >/dev/null; [ $? -eq 1 ] && ok "quoted pluginDefaults" || no "quoted pluginDefaults missed"
rm -rf "$t2" "$t3"
exit $fail
