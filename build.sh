#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
cd "$ROOT_DIR"

BUILD_DIR="$ROOT_DIR/build"
PRIVATE_KEY="$ROOT_DIR/capsule/private.pem"
SIGNATURE="$BUILD_DIR/signature.bin"

mkdir -p "$BUILD_DIR"
rm -f "$BUILD_DIR/module.wasm" "$BUILD_DIR/manifest.sha256" "$BUILD_DIR/manifest.json" "$SIGNATURE"

GOOS=js GOARCH=wasm go build \
  -trimpath \
  -ldflags='-buildid=' \
  -o "$BUILD_DIR/module.wasm" \
  ./src

(
  cd "$ROOT_DIR"
  sha256sum build/module.wasm > build/manifest.sha256
)

MODULE_SHA256="$(cut -d ' ' -f 1 "$BUILD_DIR/manifest.sha256")"
cat > "$BUILD_DIR/manifest.json" <<EOF_MANIFEST
{
  "schemaVersion": 1,
  "name": "svca-inescapavel",
  "artifacts": [
    {
      "path": "build/module.wasm",
      "sha256": "$MODULE_SHA256"
    }
  ]
}
EOF_MANIFEST

if [[ -f "$PRIVATE_KEY" ]]; then
  openssl pkeyutl -sign -rawin \
    -inkey "$PRIVATE_KEY" \
    -in "$BUILD_DIR/manifest.json" \
    -out "$SIGNATURE"
fi
