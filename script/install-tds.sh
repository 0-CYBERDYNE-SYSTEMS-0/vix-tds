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
BINARY_SOURCE="${VIX_TDS_BINARY_DIR:-$ROOT_DIR/bin}"
TEMP_BUILD_DIR=""
VERIFY_SCRIPT="$ROOT_DIR/script/verify-tds.sh"

if [[ ! -x "$VERIFY_SCRIPT" ]]; then
  VERIFY_SCRIPT="$ROOT_DIR/verify.sh"
fi

cleanup() {
  if [[ -n "$TEMP_BUILD_DIR" && -d "$TEMP_BUILD_DIR" ]]; then
    rm -rf "$TEMP_BUILD_DIR"
  fi
}
trap cleanup EXIT

if [[ ! -x "$BINARY_SOURCE/vix" || ! -x "$BINARY_SOURCE/vixd" ]]; then
  if [[ ! -x "$ROOT_DIR/script/build-tds.sh" ]]; then
    echo "Error: this package does not contain vix and vixd binaries" >&2
    exit 1
  fi
  TEMP_BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/vix-tds-build.XXXXXX")"
  "$ROOT_DIR/script/build-tds.sh" --output "$TEMP_BUILD_DIR"
  BINARY_SOURCE="$TEMP_BUILD_DIR"
fi

mkdir -p "$BIN_DIR" "$CONFIG_DIR"

BACKUP_DIR=""
for config_name in providers.json settings.json state.json; do
  if [[ -e "$CONFIG_DIR/$config_name" ]]; then
    if [[ -z "$BACKUP_DIR" ]]; then
      mkdir -p "$CONFIG_DIR/backups"
      BACKUP_DIR="$(mktemp -d "$CONFIG_DIR/backups/tds-$(date -u +%Y%m%dT%H%M%SZ)-XXXXXX")"
    fi
    cp -p "$CONFIG_DIR/$config_name" "$BACKUP_DIR/$config_name"
  fi
done

install -m 0755 "$BINARY_SOURCE/vix" "$BIN_DIR/vix"
install -m 0755 "$BINARY_SOURCE/vixd" "$BIN_DIR/vixd"
install -m 0600 "$CONFIG_SOURCE/providers.json" "$CONFIG_DIR/providers.json"
install -m 0600 "$CONFIG_SOURCE/settings.json" "$CONFIG_DIR/settings.json"
install -m 0600 "$CONFIG_SOURCE/state.json" "$CONFIG_DIR/state.json"

VIX_TDS_BIN_DIR="$BIN_DIR" VIX_TDS_CONFIG_DIR="$CONFIG_DIR" \
  "$VERIFY_SCRIPT"

if [[ -n "$BACKUP_DIR" ]]; then
  echo "Previous portable configuration backed up to $BACKUP_DIR"
fi
echo "Installed VIX TDS in $BIN_DIR with configuration in $CONFIG_DIR"
if "$BIN_DIR/vix" daemon status >/dev/null 2>&1; then
  echo "A VIX daemon is running. Restart it to ensure it uses this exact version:"
  echo "  $BIN_DIR/vix daemon stop && $BIN_DIR/vix daemon start"
fi
if [[ ":$PATH:" != *":$BIN_DIR:"* ]]; then
  echo "Add $BIN_DIR to PATH before running vix."
fi
