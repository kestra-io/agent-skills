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
echo "$out" | grep -q 'multi-line expression): .*bad-forms.yml' && ok "multi-line form" || no "multi-line form missed"
t3=$(mktemp -d); cp "$f/bad-quoted.yml" "$t3/"; "$s" "$t3" >/dev/null; [ $? -eq 1 ] && ok "quoted pluginDefaults" || no "quoted pluginDefaults missed"
rm -rf "$t2" "$t3"
# single-line hits must not also be reported as multi-line
cp "$f/bad.yml" "$t/"; "$s" "$t" | grep -q 'multi-line' && no "single-line hit listed as multi-line" || ok "single-line not listed as multi-line"
# nothing scanned is not clean
e=$(mktemp -d); "$s" "$e" >/dev/null 2>&1; [ $? -eq 2 ] && ok "empty dir exits 2" || no "empty dir not exit 2"
echo "id: x" > "$e/notes.txt"; "$s" "$e/notes.txt" >/dev/null 2>&1; [ $? -eq 2 ] && ok "non-YAML target exits 2" || no "non-YAML not exit 2"
# no perl: warn, still scan single-line, never exit 2
t4=$(mktemp -d); cp "$f/bad.yml" "$t4/"; PERL=/nonexistent "$s" "$t4" >/dev/null 2>"$e/err"; [ $? -eq 1 ] && grep -q 'perl not found' "$e/err" && ok "no perl: warns, still reports hits" || no "no perl handling"
cp "$f/clean.yml" "$e/"; PERL=/nonexistent "$s" "$e/clean.yml" >/dev/null 2>&1; [ $? -eq 0 ] && ok "no perl: clean stays clean" || no "no perl clean broken"
# any grep failure (not only status 2, e.g. 126 argument list too long) must not read as clean
sh=$(mktemp -d); printf '#!/bin/sh\nexit 126\n' > "$sh/grep"; chmod +x "$sh/grep"
cp "$f/bad.yml" "$e/"; PATH="$sh:$PATH" "$s" "$e" >/dev/null 2>&1; [ $? -eq 2 ] && ok "grep status 126 exits 2" || no "grep failure read as clean or hits"
rm -rf "$sh"
rm -rf "$e" "$t4"
exit $fail
