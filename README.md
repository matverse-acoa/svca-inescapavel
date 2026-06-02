# svca-inescapavel

Projeto mínimo para produzir uma cápsula WebAssembly determinística, com manifesto verificável e assinatura Ed25519 opcional.

## Requisitos

* Go 1.24 ou superior
* `sha256sum` do GNU coreutils
* OpenSSL 3.x para assinar ou verificar assinaturas Ed25519

## Build determinístico

Execute:

```bash
./build.sh
```

O script:

* compila `src/module.go` para `build/module.wasm` com flags determinísticas:
  * `GOOS=js`
  * `GOARCH=wasm`
  * `-trimpath`
  * `-buildid=`
* gera `build/manifest.sha256` com o hash SHA-256 do WASM;
* gera `build/manifest.json` estático, sem timestamp ou dados do ambiente;
* não acessa rede;
* não depende de data ou hora;
* assina `build/manifest.json` somente quando `capsule/private.pem` existir.

## Verificação

Execute:

```bash
./verify.sh
```

O verificador:

* valida `build/manifest.sha256` com `sha256sum --check`;
* confirma que o hash em `build/manifest.json` corresponde a `build/module.wasm`;
* verifica `build/signature.bin` com `capsule/pubkey.pem` quando a assinatura existir.

## Assinatura opcional

A chave privada não deve ser versionada. O arquivo `capsule/private.pem` está ignorado pelo Git.

Para criar uma chave Ed25519 local:

```bash
mkdir -p capsule
openssl genpkey -algorithm ED25519 -out capsule/private.pem
openssl pkey -in capsule/private.pem -pubout -out capsule/pubkey.pem
```

Depois disso, `./build.sh` criará `build/signature.bin` e `./verify.sh` validará a assinatura.

## Determinismo formal

Sem assinatura local, dois usuários com a mesma versão de Go devem obter hashes idênticos para os artefatos determinísticos:

```bash
./build.sh
sha256sum build/module.wasm build/manifest.sha256 build/manifest.json
```

Com uma chave privada local, a assinatura Ed25519 também é determinística para o mesmo manifesto e a mesma chave.

O CI executa dois builds consecutivos, verifica os artefatos e compara os hashes gerados.
