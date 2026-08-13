#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CONFIG_DIR="$ROOT_DIR/tds-config"
MANIFEST="$CONFIG_DIR/manifest.json"
TEMPLATE="$CONFIG_DIR/credentials.env.example"

if ! command -v jq >/dev/null 2>&1; then
  echo "Error: jq is required to verify the TDS secret boundary" >&2
  exit 1
fi

sha256_file() {
  if command -v shasum >/dev/null 2>&1; then
    LC_ALL=C shasum -a 256 "$1" | awk '{print $1}'
  else
    sha256sum "$1" | awk '{print $1}'
  fi
}

expected_sha256() {
  case "$1" in
    README.md)
      printf '%s%s\n' '4740b189a00e571a1a90c65f90d64bfd' '20bef301462322fc36a5e47a871a713f'
      ;;
    credentials.env.example)
      printf '%s%s\n' '4861fca5234f690a318db498a87a7d63' '737add3f5f5b74edeffd44b9cc342cce'
      ;;
    providers.json)
      printf '%s%s\n' '0822903d90b8b2af84a0aaaa1e2494b6' '1537e6d35337dfc200d5062659689a70'
      ;;
    settings.json)
      printf '%s%s\n' '9f5286d660b7e186f4da1ad026ebad9c' '7dbd4620ce0bdc1d7a2589606d4d87d7'
      ;;
    state.json)
      printf '%s%s\n' 'db98013f944ec5cdd3d2fc0927e87651' '4f560dee6520a3042d816ef6166ed917'
      ;;
    *)
      return 1
      ;;
  esac
}

is_portable_file() {
  case "$1" in
    README.md|credentials.env.example|manifest.json|providers.json|settings.json|state.json)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

while IFS= read -r -d '' config_entry; do
  relative_path="${config_entry#"$CONFIG_DIR"/}"
  if [[ -L "$config_entry" || ! -f "$config_entry" ]] || ! is_portable_file "$relative_path"; then
    echo "Error: non-portable entry in tds-config: $relative_path" >&2
    exit 1
  fi
done < <(find "$CONFIG_DIR" -mindepth 1 -print0 | sort -z)

for config_name in README.md credentials.env.example manifest.json providers.json settings.json state.json; do
  if [[ ! -f "$CONFIG_DIR/$config_name" || -L "$CONFIG_DIR/$config_name" ]]; then
    echo "Error: required portable file is missing or not a regular file: $config_name" >&2
    exit 1
  fi
done

jq -e '
  type == "object" and
  (keys == [
    "default_model",
    "distribution_version",
    "live_runtime_revision",
    "live_runtime_version",
    "overlay_model_count",
    "provider_count",
    "upstream_commit",
    "upstream_version"
  ]) and
  .distribution_version == "v0.5.7-tds.1" and
  .upstream_version == "v0.5.7" and
  .upstream_commit == "7290c61af700b3db983c166168c3873511425e70" and
  .live_runtime_version == "v0.5.7" and
  .live_runtime_revision == "7290c61af700b3db983c166168c3873511425e70" and
  .default_model == "kimi-coding/k3" and
  .provider_count == 8 and
  .overlay_model_count == 110
' "$MANIFEST" >/dev/null

for config_name in README.md credentials.env.example providers.json settings.json state.json; do
  expected_hash="$(expected_sha256 "$config_name")"
  actual_hash="$(sha256_file "$CONFIG_DIR/$config_name")"
  if [[ "$actual_hash" != "$expected_hash" ]]; then
    echo "Error: portable file hash does not match manifest: $config_name" >&2
    exit 1
  fi
done

if ! actual_env_vars="$(awk '
  /^[[:space:]]*$/ || /^[[:space:]]*#/ { next }
  /^[A-Z][A-Z0-9_]*=$/ { print substr($0, 1, length($0) - 1); next }
  { exit 1 }
' "$TEMPLATE")"; then
  echo "Error: credentials.env.example must contain only comments, blank lines, and blank NAME= assignments" >&2
  exit 1
fi

expected_env_vars="$(jq -r '.. | objects | .env_var? // empty' "$CONFIG_DIR/providers.json" | LC_ALL=C sort)"
if [[ "$(printf '%s\n' "$actual_env_vars" | LC_ALL=C sort)" != "$expected_env_vars" ]]; then
  echo "Error: credentials.env.example placeholders do not match provider environment variables" >&2
  exit 1
fi

echo "Verified TDS configuration contains only pinned portable files and blank credential placeholders"
