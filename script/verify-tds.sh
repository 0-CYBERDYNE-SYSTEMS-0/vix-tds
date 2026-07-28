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
CONFIG_DIR="$HOME/.vix"
EXPECTED_BINARY_DIR="${VIX_TDS_EXPECTED_BINARY_DIR:-}"
VERSION="$(sed -n 's/.*"distribution_version": "\([^"]*\)".*/\1/p' "$CONFIG_SOURCE/manifest.json")"
DEFAULT_MODEL="$(sed -n 's/.*"default_model": "\([^"]*\)".*/\1/p' "$CONFIG_SOURCE/manifest.json")"
RUNTIME_DIR="$(mktemp -d "${TMPDIR:-/tmp}/vix-tds-verify.XXXXXX")"
SOCKET_PATH="$RUNTIME_DIR/vixd.sock"
DAEMON_STARTED=0
DAEMON_PID=""

cleanup() {
  if [[ "$DAEMON_STARTED" -eq 1 ]]; then
    env -i HOME="$HOME" PATH="$PATH" TMPDIR="${TMPDIR:-/tmp}" \
      VIX_SOCKET_PATH="$SOCKET_PATH" \
      "$BIN_DIR/vix" daemon stop --socket-path "$SOCKET_PATH" >/dev/null 2>&1 || true
    for _ in {1..50}; do
      if ! kill -0 "$DAEMON_PID" >/dev/null 2>&1; then
        break
      fi
      sleep 0.1
    done
    if kill -0 "$DAEMON_PID" >/dev/null 2>&1; then
      kill "$DAEMON_PID" >/dev/null 2>&1 || true
    fi
    for _ in {1..50}; do
      if ! kill -0 "$DAEMON_PID" >/dev/null 2>&1; then
        break
      fi
      sleep 0.1
    done
    if kill -0 "$DAEMON_PID" >/dev/null 2>&1; then
      kill -KILL "$DAEMON_PID" >/dev/null 2>&1 || true
    fi
    wait "$DAEMON_PID" >/dev/null 2>&1 || true
  fi
  rm -rf "$RUNTIME_DIR"
}
trap cleanup EXIT

test -x "$BIN_DIR/vix"
test -x "$BIN_DIR/vixd"
test "$("$BIN_DIR/vix" --version)" = "vix $VERSION"
if [[ -n "$EXPECTED_BINARY_DIR" ]]; then
  cmp -s "$EXPECTED_BINARY_DIR/vix" "$BIN_DIR/vix"
  cmp -s "$EXPECTED_BINARY_DIR/vixd" "$BIN_DIR/vixd"
fi
cmp -s "$CONFIG_SOURCE/providers.json" "$CONFIG_DIR/providers.json"
cmp -s "$CONFIG_SOURCE/settings.json" "$CONFIG_DIR/settings.json"
test -f "$CONFIG_DIR/credentials.env.example"

DAEMON_COMMAND=("$BIN_DIR/vixd")
if [[ "$(uname -s)" == "Darwin" ]]; then
  if [[ ! -x /usr/bin/sandbox-exec ]]; then
    echo "Error: macOS verification requires /usr/bin/sandbox-exec" >&2
    exit 1
  fi
  DAEMON_COMMAND=(
    /usr/bin/sandbox-exec
    -p
    '(version 1)(allow default)(deny process-exec (literal "/usr/bin/security"))'
    "$BIN_DIR/vixd"
  )
fi

env -i HOME="$HOME" PATH="$PATH" TMPDIR="${TMPDIR:-/tmp}" \
  ANTHROPIC_API_KEY="vix-tds-verification-placeholder" VIX_TELEMETRY="off" \
  "${DAEMON_COMMAND[@]}" \
    --socket-path "$SOCKET_PATH" \
    --log-dir "$RUNTIME_DIR/logs" \
    --no-mission-control \
    >"$RUNTIME_DIR/vixd.stdout.log" 2>&1 &
DAEMON_PID=$!
DAEMON_STARTED=1

STATUS_OUTPUT=""
for _ in {1..50}; do
  if STATUS_OUTPUT="$(
    env -i HOME="$HOME" PATH="$PATH" TMPDIR="${TMPDIR:-/tmp}" \
      VIX_SOCKET_PATH="$SOCKET_PATH" \
      "$BIN_DIR/vix" daemon status --socket-path "$SOCKET_PATH"
  )"; then
    break
  fi
  sleep 0.1
done
echo "$STATUS_OUTPUT"
grep -Fq "vixd is running (version $VERSION) on $SOCKET_PATH" <<<"$STATUS_OUTPUT"
if grep -Fq "WARNING:" <<<"$STATUS_OUTPUT"; then
  echo "Error: client and daemon versions do not match" >&2
  exit 1
fi

grep -Eq '"model"[[:space:]]*:[[:space:]]*"'"$DEFAULT_MODEL"'"' "$CONFIG_DIR/state.json"
grep -Eq '"defaults_version"[[:space:]]*:[[:space:]]*"'"$VERSION"'"' "$CONFIG_DIR/state.json"
test -f "$CONFIG_DIR/agents/general.md"
test -f "$CONFIG_DIR/skills/vix-help/SKILL.md"
test -f "$CONFIG_DIR/config/workflow.json"

echo "Verified VIX $VERSION, portable configuration, and default model $DEFAULT_MODEL"
