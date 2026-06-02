#!/usr/bin/env node
import { readFileSync } from 'node:fs';
import { execSync } from 'node:child_process';
import { webcrypto } from 'node:crypto';
import { setTimeout as sleep } from 'node:timers/promises';
import vm from 'node:vm';

const wasmPath = process.argv[2] ?? 'build/module.wasm';
const expected = {
  name: 'svca-inescapavel',
  message: 'svca-inescapavel wasm capsule ready',
  version: 1,
};

globalThis.crypto ??= webcrypto;

const goroot = execSync('go env GOROOT', { encoding: 'utf8' }).trim();
const wasmExec = readFileSync(`${goroot}/lib/wasm/wasm_exec.js`, 'utf8');
vm.runInThisContext(wasmExec, { filename: 'wasm_exec.js' });

const go = new globalThis.Go();
const wasmBytes = readFileSync(wasmPath);
const { instance } = await WebAssembly.instantiate(wasmBytes, go.importObject);

go.run(instance).catch((error) => {
  if (!go.exited) {
    console.error(`ERROR: Go WASM runtime failed: ${error.message}`);
    process.exit(1);
  }
});

for (let i = 0; i < 100; i += 1) {
  if (typeof globalThis.svcaInescapavelInfo === 'function') {
    break;
  }
  await sleep(10);
}

if (typeof globalThis.svcaInescapavelInfo !== 'function') {
  console.error('ERROR: svcaInescapavelInfo export was not registered');
  process.exit(1);
}

const actual = globalThis.svcaInescapavelInfo();
for (const [key, expectedValue] of Object.entries(expected)) {
  if (actual?.[key] !== expectedValue) {
    console.error(`ERROR: unexpected ${key}: expected ${JSON.stringify(expectedValue)}, got ${JSON.stringify(actual?.[key])}`);
    process.exit(1);
  }
}

console.log(JSON.stringify({
  status: 'PASS',
  export: 'svcaInescapavelInfo',
  actual,
}));
process.exit(0);
