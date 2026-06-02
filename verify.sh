#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
cd "$ROOT_DIR"

BUILD_DIR="$ROOT_DIR/build"
MANIFEST_SHA="$BUILD_DIR/manifest.sha256"
MANIFEST_JSON="$BUILD_DIR/manifest.json"
MODULE="$BUILD_DIR/module.wasm"
SIGNATURE="$BUILD_DIR/signature.bin"
PUBLIC_KEY="$ROOT_DIR/capsule/pubkey.pem"

test -f "$MODULE"
test -f "$MANIFEST_SHA"
test -f "$MANIFEST_JSON"

sha256sum --check "$MANIFEST_SHA"

if ! jq -e '
  .schemaVersion == 1 and
  .name == "svca-inescapavel" and
  (.artifacts | type == "array") and
  (.artifacts | length == 1) and
  .artifacts[0].path == "build/module.wasm" and
  (.artifacts[0].sha256 | type == "string") and
  (.artifacts[0].sha256 | test("^[0-9a-f]{64}$"))
' "$MANIFEST_JSON" > /dev/null; then
  echo "ERROR: manifest.json schema inválido"
  exit 1
fi

EXPECTED_HASH="$(jq -r '.artifacts[0].sha256' "$MANIFEST_JSON")"
ACTUAL_HASH="$(sha256sum "$MODULE" | cut -d ' ' -f 1)"

if [[ "$ACTUAL_HASH" != "$EXPECTED_HASH" ]]; then
  echo "ERROR: manifest.json sha256 mismatch"
  echo "  expected: $EXPECTED_HASH"
  echo "  actual:   $ACTUAL_HASH"
  exit 1
fi

if [[ -f "$SIGNATURE" ]]; then
  test -f "$PUBLIC_KEY"
  if ! openssl pkeyutl -verify -rawin \
    -pubin \
    -inkey "$PUBLIC_KEY" \
    -sigfile "$SIGNATURE" \
    -in "$MANIFEST_JSON" > /dev/null 2>&1; then
    echo "ERROR: assinatura Ed25519 inválida"
    exit 1
  fi
  echo "OK: assinatura verificada com $PUBLIC_KEY"
else
  echo "INFO: nenhuma assinatura encontrada (modo não assinado)"
fi

echo "VERIFICATION PASSED"
