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

python - <<'PY'
import hashlib
import json
from pathlib import Path

manifest = json.loads(Path("build/manifest.json").read_text(encoding="utf-8"))
artifacts = manifest.get("artifacts", [])
if len(artifacts) != 1:
    raise SystemExit("manifest must contain exactly one artifact")

artifact = artifacts[0]
path = artifact.get("path")
expected = artifact.get("sha256")
if path != "build/module.wasm":
    raise SystemExit(f"unexpected artifact path: {path!r}")

actual = hashlib.sha256(Path(path).read_bytes()).hexdigest()
if actual != expected:
    raise SystemExit("manifest.json sha256 does not match build/module.wasm")
PY

if [[ -f "$SIGNATURE" ]]; then
  test -f "$PUBLIC_KEY"
  openssl pkeyutl -verify -rawin \
    -pubin \
    -inkey "$PUBLIC_KEY" \
    -sigfile "$SIGNATURE" \
    -in "$MANIFEST_JSON"
fi
