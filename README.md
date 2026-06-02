# svca-inescapavel

Projeto mínimo para produzir uma cápsula WebAssembly determinística, com manifesto verificável, teste semântico básico, evidence pack e assinatura Ed25519 opcional.

## Requisitos

* Go 1.24.3 para reprodutibilidade forte dos bytes gerados (`go.mod` declara `toolchain go1.24.3`)
* Node.js 20 ou compatível para executar o teste semântico do WASM
* `sha256sum` do GNU coreutils
* `jq` 1.7 ou compatível para validar o manifesto e gerar relatórios
* `zip` 3.x para gerar `build/evidence_pack.zip`
* OpenSSL 3.x para assinar ou verificar assinaturas Ed25519

## Build determinístico

Execute:

```bash
./build.sh
```

O script:

* limpa `build/` inteiro antes de gerar novos artefatos;
* compila `src/module.go` para `build/module.wasm` com flags determinísticas:
  * `GOOS=js`
  * `GOARCH=wasm`
  * `-buildvcs=false`
  * `-trimpath`
  * `-buildid=`
* gera `build/manifest.sha256` com o hash SHA-256 do WASM;
* gera `build/manifest.json` estático, sem timestamp ou dados do ambiente;
* não acessa rede;
* não depende de data ou hora;
* assina `build/manifest.json` somente quando `capsule/private.pem` existir.

## Verificação de integridade e assinatura

Execute:

```bash
./verify.sh
```

O verificador:

* valida `build/manifest.sha256` com `sha256sum --check`;
* valida o schema mínimo de `build/manifest.json` com `jq`;
* confirma que o hash em `build/manifest.json` corresponde a `build/module.wasm`;
* verifica `build/signature.bin` com `capsule/pubkey.pem` quando a assinatura existir.

## Teste semântico do WASM

Depois do build, execute:

```bash
node scripts/behavior_test.mjs build/module.wasm
```

Esse teste carrega `build/module.wasm` com o runtime `wasm_exec.js` da própria toolchain Go, confirma que o export JavaScript `svcaInescapavelInfo` foi registrado e valida a resposta esperada:

```json
{
  "name": "svca-inescapavel",
  "message": "svca-inescapavel wasm capsule ready",
  "version": 1
}
```

## Evidence pack, replay e ledger

Para gerar o pacote de evidências mínimo, execute:

```bash
./evidence_pack.sh
```

O script roda `./verify.sh`, executa o teste semântico do WASM e gera:

* `build/report.json` com hashes, decisão, toolchain e resultado comportamental;
* `build/replay_report.json` com o replay das verificações executadas;
* `build/receipt.json` com a decisão `GO` e os hashes principais;
* `build/ledger.jsonl` com linhas JSON append-only para ancoragem externa;
* `build/evidence_pack.zip` contendo os artefatos, relatórios, ledger e a chave pública quando existir;
* `build/evidence_pack.zip.sha256` com o hash do pacote.

O timestamp dos relatórios é normalizado por `SOURCE_DATE_EPOCH` e usa `1970-01-01T00:00:00Z` por padrão.

## Assinatura opcional

A chave privada não deve ser versionada. O arquivo `capsule/private.pem` está ignorado pelo Git.

Para criar uma chave Ed25519 local:

```bash
mkdir -p capsule
openssl genpkey -algorithm ED25519 -out capsule/private.pem
openssl pkey -in capsule/private.pem -pubout -out capsule/pubkey.pem
```

Depois disso, `./build.sh` criará `build/signature.bin`, `./verify.sh` validará a assinatura e `./evidence_pack.sh` incluirá `build/signature.bin` e `capsule/pubkey.pem` no pacote de evidências.

## Determinismo formal

Sem assinatura local, dois usuários com a mesma versão exata de Go (`go1.24.3`), mesma toolchain e mesmo código-fonte devem obter hashes idênticos para os artefatos determinísticos:

```bash
./build.sh
sha256sum build/module.wasm build/manifest.sha256 build/manifest.json
```

Com uma chave privada local, a assinatura Ed25519 também é determinística para o mesmo manifesto e a mesma chave.

O CI executa testes Go em `./internal/...`, compila o entrypoint WASM separadamente, gera uma chave Ed25519 efêmera, executa dois builds assinados consecutivos, verifica integridade, assinatura e comportamento, compara os hashes gerados com ordenação estável (`LC_ALL=C sort`) e gera o evidence pack mínimo.
