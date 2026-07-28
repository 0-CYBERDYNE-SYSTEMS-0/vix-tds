#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
if [[ -d "$SCRIPT_DIR/tds-config" ]]; then
  ROOT_DIR="$SCRIPT_DIR"
else
  ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
fi

CONFIG_SOURCE="$ROOT_DIR/tds-config"
BIN_DIR="${VIX_TDS_BIN_DIR:-$HOME/.local/bin}"
CONFIG_DIR="${VIX_TDS_CONFIG_DIR:-$HOME/.vix}"
VERSION="$(sed -n 's/.*"distribution_version": "\([^"]*\)".*/\1/p' "$CONFIG_SOURCE/manifest.json")"
DEFAULT_MODEL="$(sed -n 's/.*"default_model": "\([^"]*\)".*/\1/p' "$CONFIG_SOURCE/manifest.json")"

test -x "$BIN_DIR/vix"
test -x "$BIN_DIR/vixd"
test "$("$BIN_DIR/vix" --version)" = "vix $VERSION"
cmp -s "$CONFIG_SOURCE/providers.json" "$CONFIG_DIR/providers.json"
cmp -s "$CONFIG_SOURCE/settings.json" "$CONFIG_DIR/settings.json"
grep -Eq '"model"[[:space:]]*:[[:space:]]*"'"$DEFAULT_MODEL"'"' "$CONFIG_DIR/state.json"
grep -Eq '"defaults_version"[[:space:]]*:[[:space:]]*"'"$VERSION"'"' "$CONFIG_DIR/state.json"

if [[ "${VIX_TDS_VERIFY_DAEMON:-0}" = "1" ]]; then
  "$BIN_DIR/vix" daemon status
fi

echo "Verified VIX $VERSION, portable configuration, and default model $DEFAULT_MODEL"
