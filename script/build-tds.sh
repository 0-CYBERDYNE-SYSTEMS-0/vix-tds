#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
MANIFEST="$ROOT_DIR/tds-config/manifest.json"
OUT_DIR="$ROOT_DIR/bin/tds"

while [[ $# -gt 0 ]]; do
  case "$1" in
    -o|--output)
      OUT_DIR="$2"
      shift 2
      ;;
    -h|--help)
      echo "Usage: $0 [-o|--output DIRECTORY]"
      exit 0
      ;;
    *)
      echo "Error: unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

VERSION="$(sed -n 's/.*"distribution_version": "\([^"]*\)".*/\1/p' "$MANIFEST")"
UPSTREAM_COMMIT="$(sed -n 's/.*"upstream_commit": "\([^"]*\)".*/\1/p' "$MANIFEST")"

if [[ -z "$VERSION" || -z "$UPSTREAM_COMMIT" ]]; then
  echo "Error: invalid TDS manifest: $MANIFEST" >&2
  exit 1
fi

if git -C "$ROOT_DIR" rev-parse --git-dir >/dev/null 2>&1; then
  if [[ -n "$(git -C "$ROOT_DIR" status --porcelain --untracked-files=all)" ]]; then
    echo "Error: refusing to build from a dirty worktree" >&2
    git -C "$ROOT_DIR" status --short >&2
    exit 1
  fi

  if ! git -C "$ROOT_DIR" cat-file -e "${UPSTREAM_COMMIT}^{commit}" 2>/dev/null; then
    echo "Error: upstream commit $UPSTREAM_COMMIT is missing" >&2
    exit 1
  fi

  while IFS= read -r changed_path; do
    case "$changed_path" in
      .github/workflows/tds-release.yml|.gitignore|TDS.md|script/build-tds.sh|script/check-tds-secret-boundary.sh|script/install-tds.sh|script/verify-tds.sh|tds-config/*)
        ;;
      *)
        echo "Error: program source differs from pinned upstream commit: $changed_path" >&2
        exit 1
        ;;
    esac
  done < <(git -C "$ROOT_DIR" diff --name-only "$UPSTREAM_COMMIT" --)
fi

"$ROOT_DIR/script/check-tds-secret-boundary.sh"

mkdir -p "$OUT_DIR"

GOOS="$(go env GOOS)"
GOARCH="$(go env GOARCH)"
BUILD_ARGS=(-trimpath)
LDFLAGS="-s -w -X main.Version=$VERSION"

if [[ "$GOOS" = "linux" ]]; then
  BUILD_ARGS+=(-tags "netgo osusergo")
  LDFLAGS="-s -w -linkmode external -extldflags '-static' -X main.Version=$VERSION"
fi

echo "Building VIX $VERSION for $GOOS/$GOARCH"
CGO_ENABLED=1 go build -C "$ROOT_DIR" "${BUILD_ARGS[@]}" \
  -ldflags="$LDFLAGS" \
  -o "$OUT_DIR/vix" ./cmd/vix
CGO_ENABLED=1 go build -C "$ROOT_DIR" "${BUILD_ARGS[@]}" \
  -ldflags="$LDFLAGS" \
  -o "$OUT_DIR/vixd" ./cmd/vixd

test "$("$OUT_DIR/vix" --version)" = "vix $VERSION"
echo "Built $OUT_DIR/vix and $OUT_DIR/vixd"
