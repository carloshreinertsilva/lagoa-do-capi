# Duelo por link

Duelo entre amigos, sem ranking e sem servidor: os pontos viajam no próprio
link, então qualquer um pode editar o número. O texto do jogo diz isso.

Em **Duelo**, "Novo duelo" abre um tabuleiro novo. Terminada a partida,
"Desafiar amigo" compartilha o link (no celular pela janela do sistema, na web
copiando a mensagem):

    https://capimatch.vercel.app/duelo?s=<semente>&p=<pontos>

Código: `lib/modos/duelo.dart`. Quem abre o link joga o mesmo tabuleiro, com
`jogadasDeModo` jogadas (`lib/modos/comum.dart`), sem ferramentas e sem
anúncio, e vê quem venceu. Mudar `jogadasDeModo` muda o valor dos links antigos.

| Situação | O que acontece |
|---|---|
| Navegador, ou celular sem o app | `/duelo` cai no `index.html` (`vercel.json`) e o jogo abre no convite. |
| Android com o app e o domínio verificado | O link abre direto no app. |
| iPhone com o app e o domínio verificado | O link abre direto no app. |

O app recebe o link pelo pacote `app_links`. O deep linking próprio do Flutter
fica desligado (`flutter_deeplinking_enabled` no Android,
`FlutterDeepLinkingEnabled` no iOS) para não tentar abrir uma rota `/duelo`.

## Pendente: verificar o domínio

Enquanto isto não for feito, o link abre o jogo no navegador, o que funciona.

**Android.** `AndroidManifest.xml` já tem o `intent-filter` com
`autoVerify`. Falta publicar `web/.well-known/assetlinks.json` com as
impressões SHA-256 das chaves, tiradas da Play Console (**Configuração →
Integridade do app**): a de assinatura do app e a de upload.

```json
[
  {
    "relation": ["delegate_permission/common.handle_all_urls"],
    "target": {
      "namespace": "android_app",
      "package_name": "com.capimatch.app",
      "sha256_cert_fingerprints": ["<assinatura do app>", "<upload>"]
    }
  }
]
```

**iOS.** `ios/Runner/Runner.entitlements` pede `applinks:capimatch.vercel.app`
e `web/.well-known/apple-app-site-association` já está publicado com o time
`AJJKP7NQYU`. `tool/asc_assinatura.py` liga Associated Domains no Bundle ID
antes de criar o perfil. Só dá para conferir de verdade num TestFlight: abrir o
link pelo app Notas e ver se o jogo abre.
