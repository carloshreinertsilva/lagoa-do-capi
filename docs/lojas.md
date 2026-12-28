# CapiMatch!: envio às lojas

App `com.capimatch.app`. Titular: CHS CONSULTORIA LTDA. Repositório:
`carloshreinertsilva/lagoa-do-capi`.

## Secrets do repositório

| Secret | Para quê | Situação |
|---|---|---|
| `CAPI_KEYSTORE_BASE64`, `CAPI_KEYSTORE_PASSWORD`, `CAPI_KEY_ALIAS`, `CAPI_KEY_PASSWORD` | Assinar o `.aab` | Já criados |
| `PLAY_SERVICE_ACCOUNT_JSON` | Enviar à Google Play | Falta criar |
| `ASC_ISSUER_ID`, `ASC_KEY_ID`, `ASC_KEY_P8` | Assinar e enviar ao TestFlight (chave Admin) | Falta criar |

A chave de envio fica em `%USERPROFILE%\capimatch-chave\capimatch-upload.jks`
(alias `upload`) e a senha em `senha.txt`, na mesma pasta. Guarde uma cópia dos
dois em lugar seguro. Para compilar assinado no computador, crie
`android/key.properties` (fora do Git) com `storeFile`, `storePassword`,
`keyAlias` e `keyPassword`.

## Android

1. Crie o app `com.capimatch.app` na Play Console.
2. **Primeiro envio à mão:** a API só reconhece o pacote depois de um `.aab`
   enviado pelo site. Baixe o artefato `capimatch-aab` do CI e envie-o ao teste
   interno. Um número de build só sobe uma vez.
3. Dê acesso à conta de serviço na Play Console e crie o secret.
4. Enquanto o app for rascunho na Play Console, a API só aceita versões em
   rascunho: crie a variável do repositório `PLAY_SITUACAO_PUSH=draft`. Depois
   da primeira publicação, apague a variável.
5. Suba o número depois do `+` em `pubspec.yaml`, ajuste
   `android/whatsnew/whatsnew-pt-BR` e envie para o teste interno:
   `git push origin HEAD:envio/play`.

Depois que `play_store.yml` estiver na branch padrão, também dá para usar
Actions → "Android: Play Store" → Run workflow. A opção "verificar" só confere
a conta de serviço. Produção só com a confirmação do Carlos, a cada versão.

## iOS

1. Crie o app no App Store Connect, depois de o Bundle ID existir. O
   `tool/asc_assinatura.py` registra o Bundle ID se faltar.
2. Crie os secrets `ASC_*`.
3. Envie: `git push origin HEAD:envio/testflight`.

O número do build é o número da execução do workflow, e a versão vem do
`pubspec.yaml`. A máquina macOS conta 10x os minutos do GitHub Actions.

## Antes da produção

| O que | Onde |
|---|---|
| ID de app do AdMob no Android (real desde 21/12/2026) | `admobAppId` em `android/app/build.gradle.kts` |
| ID de app do AdMob no iOS (real desde 21/12/2026) | `GADApplicationIdentifier` em `ios/Runner/Info.plist` |
| Blocos de vídeo e intersticial (reais) | `lib/ads/ad_config.dart` |
| app-ads.txt e loja no AdMob (Adicionar loja) | Depois de publicar nas lojas |
| Política de privacidade | `https://<domínio>/privacidade` |
| Exclusão de dados | `https://<domínio>/privacidade#excluir-dados` |

Play Console, em Conteúdo do app: "Contém anúncios" e "ID de publicidade: Sim".
O app declara `AD_ID`. Na Segurança dos dados, siga o guia do Google para o
AdMob: https://developers.google.com/admob/android/privacy/play-data-disclosure

## Ícones

Coloque a arte em `art/icone/icone.png` (1024x1024) e rode, na raiz:

    python tool/gerar_icone.py

Precisa do Pillow (`pip install pillow`). O comando gera os ícones de Android,
iOS e web e o de 512 px da ficha da loja.

## Web

Na Vercel, importe o repositório: `vercel.json` já aponta para
`tool/vercel_build.sh`. A política fica em `/privacidade`.

## Site (capimatch.vercel.app)

Publicado à mão em 21/12/2026 (projeto Vercel `capimatch`); em 28/12/2026
saiu de novo, igual (jogo 1.2.0), só com o `app-ads.txt` a mais. O site não sai
sozinho com a `main`. Para publicar de novo:
`flutter build web --release --wasm --no-web-resources-cdn`, copiar
`build/web` para uma pasta fora do repositório, copiar `index.html` para
`duelo.html`, pôr o `vercel.json` sem `buildCommand`/`installCommand`/
`outputDirectory`, e rodar `npx vercel link --project capimatch` e
`npx vercel deploy --prod` de lá.
