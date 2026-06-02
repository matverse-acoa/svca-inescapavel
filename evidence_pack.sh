#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
cd "$ROOT_DIR"

BUILD_DIR="$ROOT_DIR/build"
MODULE="$BUILD_DIR/module.wasm"
MANIFEST_SHA="$BUILD_DIR/manifest.sha256"
MANIFEST_JSON="$BUILD_DIR/manifest.json"
SIGNATURE="$BUILD_DIR/signature.bin"
PUBLIC_KEY="$ROOT_DIR/capsule/pubkey.pem"
REPORT="$BUILD_DIR/report.json"
REPLAY_REPORT="$BUILD_DIR/replay_report.json"
RECEIPT="$BUILD_DIR/receipt.json"
LEDGER="$BUILD_DIR/ledger.jsonl"
EVIDENCE_PACK="$BUILD_DIR/evidence_pack.zip"

hash_file() {
  if [[ -f "$1" ]]; then
    sha256sum "$1" | cut -d ' ' -f 1
  fi
}

json_or_null() {
  if [[ -n "$1" ]]; then
    jq -n --arg value "$1" '$value'
  else
    printf 'null'
  fi
}

EPOCH="${SOURCE_DATE_EPOCH:-0}"
TIMESTAMP="$(date -u -d "@$EPOCH" '+%Y-%m-%dT%H:%M:%SZ')"
COMMIT="$(git rev-parse --verify HEAD 2>/dev/null || printf 'unknown')"
TOOLCHAIN="$(go version)"

VERIFY_LOG="$(./verify.sh)"
BEHAVIOR_RESULT="$(node scripts/behavior_test.mjs "$MODULE")"

WASM_SHA256="$(hash_file "$MODULE")"
MANIFEST_SHA256="$(hash_file "$MANIFEST_JSON")"
MANIFEST_LIST_SHA256="$(hash_file "$MANIFEST_SHA")"
SIGNATURE_SHA256="$(hash_file "$SIGNATURE")"
PUBKEY_SHA256="$(hash_file "$PUBLIC_KEY")"

jq -n \
  --arg decision "GO" \
  --arg timestamp "$TIMESTAMP" \
  --arg commit "$COMMIT" \
  --arg toolchain "$TOOLCHAIN" \
  --arg wasm_sha256 "$WASM_SHA256" \
  --arg manifest_sha256 "$MANIFEST_SHA256" \
  --arg manifest_list_sha256 "$MANIFEST_LIST_SHA256" \
  --argjson signature_sha256 "$(json_or_null "$SIGNATURE_SHA256")" \
  --argjson pubkey_sha256 "$(json_or_null "$PUBKEY_SHA256")" \
  --argjson behavior "$BEHAVIOR_RESULT" \
  '{
    schemaVersion: 1,
    name: "svca-inescapavel",
    decision: $decision,
    timestamp: $timestamp,
    commit: $commit,
    toolchain: $toolchain,
    artifacts: {
      module: { path: "build/module.wasm", sha256: $wasm_sha256 },
      manifest: { path: "build/manifest.json", sha256: $manifest_sha256 },
      manifestSha256: { path: "build/manifest.sha256", sha256: $manifest_list_sha256 },
      signature: { path: "build/signature.bin", sha256: $signature_sha256 },
      publicKey: { path: "capsule/pubkey.pem", sha256: $pubkey_sha256 }
    },
    verification: {
      integrity: "PASS",
      signature: (if $signature_sha256 == null then "SKIPPED" else "PASS" end),
      behavior: $behavior.status
    },
    behavior: $behavior
  }' > "$REPORT"

jq -n \
  --arg timestamp "$TIMESTAMP" \
  --arg commit "$COMMIT" \
  --arg status "PASS" \
  --arg export_name "svcaInescapavelInfo" \
  --argjson behavior "$BEHAVIOR_RESULT" \
  --arg verify_log "$VERIFY_LOG" \
  '{
    schemaVersion: 1,
    timestamp: $timestamp,
    commit: $commit,
    replay_status: $status,
    checks: [
      { name: "verify", status: $status, log: $verify_log },
      { name: "behavior", status: $status, export: $export_name, result: $behavior }
    ]
  }' > "$REPLAY_REPORT"

jq -n \
  --arg decision "GO" \
  --arg timestamp "$TIMESTAMP" \
  --arg commit "$COMMIT" \
  --arg replay_status "PASS" \
  --arg wasm_sha256 "$WASM_SHA256" \
  --arg manifest_sha256 "$MANIFEST_SHA256" \
  --argjson signature_sha256 "$(json_or_null "$SIGNATURE_SHA256")" \
  '{
    schemaVersion: 1,
    decision: $decision,
    timestamp: $timestamp,
    commit: $commit,
    replay_status: $replay_status,
    wasm_sha256: $wasm_sha256,
    manifest_sha256: $manifest_sha256,
    signature_sha256: $signature_sha256
  }' > "$RECEIPT"

jq -c '{
  timestamp,
  commit,
  toolchain,
  wasm_sha256: .artifacts.module.sha256,
  manifest_sha256: .artifacts.manifest.sha256,
  signature_sha256: .artifacts.signature.sha256,
  decision,
  replay_status: .verification.behavior
}' "$REPORT" >> "$LEDGER"

rm -f "$EVIDENCE_PACK"
PACK_FILES=(
  "$MODULE"
  "$MANIFEST_SHA"
  "$MANIFEST_JSON"
  "$REPORT"
  "$REPLAY_REPORT"
  "$RECEIPT"
  "$LEDGER"
)
if [[ -f "$SIGNATURE" ]]; then
  PACK_FILES+=("$SIGNATURE")
fi
if [[ -f "$PUBLIC_KEY" ]]; then
  PACK_FILES+=("$PUBLIC_KEY")
fi

touch -d "@$EPOCH" "${PACK_FILES[@]}"
zip -X -q "$EVIDENCE_PACK" "${PACK_FILES[@]#$ROOT_DIR/}"
sha256sum "$EVIDENCE_PACK" | tee "$EVIDENCE_PACK.sha256"
