#!/usr/bin/env bash
#
# ensure-kestractl.sh - check for kestractl and, on request, install/upgrade it
# using the official published installer.
#
# Dry-run by default: prints status and, if action is needed, the exact PLAN it
# WOULD run. Nothing is installed until you pass --install.
#
# Usage:
#   ensure-kestractl.sh                       # report status + plan (no changes)
#   ensure-kestractl.sh --install                         # installs into ~/.local/bin
#   ensure-kestractl.sh --install --install-dir ~/bin
#
# Env (all optional):
#   KESTRACTL_MIN_VERSION   minimum acceptable version   (default: 3.0.0)
#   KESTRACTL_VERSION       release to install, e.g. 3.15.0 (default: pinned below)
#   KESTRACTL_INSTALL_DIR   install target               (same as --install-dir)
#
# Install dir: ~/.local/bin by default, or --install-dir. Never a system path unless you
# pass one explicitly. No sudo.
#
# The binary comes from the pinned GitHub release of kestra-io/kestractl over HTTPS
# and is checked against the release's checksums.txt before it is installed. No
# remote script is piped to a shell. Bump DEFAULT_VERSION when a new release is vetted.
set -euo pipefail

MIN_VERSION="${KESTRACTL_MIN_VERSION:-3.0.0}"
WANT_VERSION="${KESTRACTL_VERSION:-}"
INSTALL_DIR="${KESTRACTL_INSTALL_DIR:-$HOME/.local/bin}"
DEFAULT_VERSION="3.15.0"   # pinned release
RELEASE_BASE="https://github.com/kestra-io/kestractl/releases/download"
APPLY=0

while [ $# -gt 0 ]; do
  case "$1" in
    --install)      APPLY=1 ;;
    --install-dir)  INSTALL_DIR="${2:-}"; shift ;;
    --install-dir=*) INSTALL_DIR="${1#*=}" ;;
    -h|--help)      sed -n '2,32p' "$0"; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done

say() { printf '%s\n' "$*"; }

# Return 0 if $1 >= $2 (dotted numeric versions).
version_ge() {
  [ "$1" = "$2" ] && return 0
  local lo
  lo="$(printf '%s\n%s\n' "$1" "$2" | sort -t. -k1,1n -k2,2n -k3,3n | head -n1)"
  [ "$lo" = "$2" ]
}

current_version() {
  command -v kestractl >/dev/null 2>&1 || return 1
  # First line looks like: "kestractl v1.15.0"
  kestractl version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*//; s/[^0-9.].*$//'
}

resolved_report() {
  local v
  v="$(current_version || true)"
  if [ -n "$v" ]; then
    say "Resolved: kestractl $v ($(command -v kestractl))"
  else
    say "Resolved: kestractl NOT on PATH"
  fi
}

path_warning() {
  case ":${PATH}:" in
    *":$1:"*) : ;;
    *) say "NOTE: $1 is not on your PATH - add it:  export PATH=\"$1:\$PATH\"" ;;
  esac
}

CUR="$(current_version || true)"

if [ -n "$CUR" ] && version_ge "$CUR" "$MIN_VERSION"; then
  say "OK: kestractl $CUR is installed and >= minimum $MIN_VERSION."
  resolved_report
  exit 0
fi

if [ -z "$CUR" ]; then
  say "kestractl is not on PATH."
else
  say "kestractl $CUR is older than the minimum ($MIN_VERSION) this skill expects."
fi

# --- action needed ---------------------------------------------------------
plan_dir_hint() {
  say "  Install dir: $INSTALL_DIR (change with --install-dir)"
}

VERSION_TO_INSTALL="${WANT_VERSION:-$DEFAULT_VERSION}"
VERSION_TO_INSTALL="${VERSION_TO_INSTALL#v}"

if [ "$APPLY" -ne 1 ]; then
  say ""
  say "PLAN (dry-run - nothing changed). To apply, re-run with --install:"
  say "  download kestractl v$VERSION_TO_INSTALL for this OS/arch from $RELEASE_BASE/v$VERSION_TO_INSTALL/,"
  say "  verify it against checksums.txt (sha256), then install it as <dir>/kestractl"
  plan_dir_hint
  say ""
  say "After install, set up a connection context (you will be asked which):"
  say "  # OSS (basic auth): export KESTRACTL_HOST, KESTRACTL_TENANT, KESTRACTL_USERNAME, KESTRACTL_PASSWORD"
  say "  # Enterprise (API token):"
  say "  kestractl config add default https://kestra.example.com production --token \"\$KESTRA_TOKEN\" --default"
  say "  # config file: ~/.kestractl/config.yaml   env: KESTRACTL_HOST/TENANT/TOKEN/USERNAME/PASSWORD"
  exit 0
fi

# --- apply ---------------------------------------------------------------
case "$INSTALL_DIR" in
  "~"/*) INSTALL_DIR="$HOME/${INSTALL_DIR#\~/}" ;;
esac
mkdir -p "$INSTALL_DIR"

say "Installing kestractl v$VERSION_TO_INSTALL into $INSTALL_DIR ..."
case "$(uname -s)" in Linux) OS=linux ;; Darwin) OS=darwin ;; *) say "ERROR: unsupported OS $(uname -s)"; exit 1 ;; esac
case "$(uname -m)" in x86_64|amd64) ARCH=amd64 ;; arm64|aarch64) ARCH=arm64 ;; *) say "ERROR: unsupported arch $(uname -m)"; exit 1 ;; esac
ASSET="kestractl_${VERSION_TO_INSTALL}_${OS}_${ARCH}"
URL="$RELEASE_BASE/v$VERSION_TO_INSTALL"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
curl -fsSL -o "$TMP/$ASSET" "$URL/$ASSET"
curl -fsSL -o "$TMP/checksums.txt" "$URL/checksums.txt"
EXPECTED="$(awk -v a="$ASSET" '$2==a {print $1}' "$TMP/checksums.txt")"
[ -n "$EXPECTED" ] || { say "ERROR: $ASSET not listed in checksums.txt"; exit 1; }
if command -v sha256sum >/dev/null 2>&1; then ACTUAL="$(sha256sum "$TMP/$ASSET" | awk '{print $1}')"; else ACTUAL="$(shasum -a 256 "$TMP/$ASSET" | awk '{print $1}')"; fi
[ "$EXPECTED" = "$ACTUAL" ] || { say "ERROR: sha256 mismatch for $ASSET, nothing installed."; exit 1; }
install -m 0755 "$TMP/$ASSET" "$INSTALL_DIR/kestractl"

export PATH="$INSTALL_DIR:$PATH"
hash -r 2>/dev/null || true

NEW="$(current_version || true)"
if [ -z "$NEW" ]; then
  say "ERROR: kestractl still not runnable after install."
  exit 1
fi
if ! version_ge "$NEW" "$MIN_VERSION"; then
  say "WARNING: installed kestractl $NEW is still below the minimum $MIN_VERSION."
fi
resolved_report
path_warning "$INSTALL_DIR"
say ""
say "Next: set up a connection context (ask the user which edition/auth):"
say "  OSS (basic auth): export KESTRACTL_HOST, KESTRACTL_TENANT, KESTRACTL_USERNAME, KESTRACTL_PASSWORD"
say "  kestractl config add default https://kestra.example.com production --token \"\$KESTRA_TOKEN\" --default   # Enterprise"
