# Firebase (estatísticas de uso)

- Projeto: **capimatch-b7dc2**.
- App Android: `com.capimatch.app`.
- O jogo usa só o Analytics (`firebase_core` e `firebase_analytics`), pela
  interface `Analise` em `lib/analise/`.

## O arquivo de configuração

O `google-services.json` **não vai para o git** (está no `.gitignore`). A cópia
oficial fica em:

```
D:\Claude\_chaves\capimatch\google-services.json
```

Para compilar com o Firebase numa máquina nova, copie para `android/app/`:

```powershell
Copy-Item D:\Claude\_chaves\capimatch\google-services.json android\app\google-services.json
```

O plugin `com.google.gms.google-services` só é aplicado quando esse arquivo
existe (`android/app/build.gradle.kts`). Sem ele (CI, outras máquinas), o build
segue normal e o jogo apenas não envia nada: `AnaliseFirebase.tenta` falha em
silêncio e o app usa `SemAnalise`. Na web também não há envio.

## O que é registrado

Eventos (`Eventos` em `lib/analise/analise.dart`): `abertura_app`, `sessao`,
`fase_inicio`, `fase_fim` (resultado, jogadas restantes, quanto faltou,
estrelas), `desistiu`, `tentou_de_novo`, `oferta_exibida`, `oferta_aceita`,
`oferta_recusada` (tipo e fase), `compra` (produto e valor em reais),
`anuncio` (tipo e se foi até o fim), `notificacao_aberta`, `promo_clicada`
(jogo), `quadros_lentos` (porcentagem e modelo do aparelho),
`qualidade_grafica`, `sequencia_dia` (dia fechado e prêmio),
`sequencia_perdida` (tamanho), `colheita_degrau` (degrau e frutas),
`colheita_resgate` (degrau, prêmio e se foi automático na virada) e
`colheita_fim` (frutas no cesto e degraus ao fechar a semana).

- As estatísticas vêm ligadas; o jogador desliga em Ajustes, "Estatísticas de
  uso". Desligado, nada é guardado nem enviado.
- A personalização de anúncios fica desligada: o AdMob pede anúncio não
  personalizado e o Analytics tem
  `google_analytics_default_allow_ad_personalization_signals = false` no
  `AndroidManifest.xml`.
- Nenhum nome, e-mail ou identificador pessoal é enviado pelo jogo.

## iPhone

O app iOS "CapiMatch iOS" (`com.capimatch.app`) foi registrado em 21/12/2026.
O `GoogleService-Info.plist` fica em `D:\Claude\_chaves\capimatch\`, fora do
git. O envio ao TestFlight não usa o plist: passa a chave, o ID do app e o
sender por `--dart-define`, a partir dos secrets `FIREBASE_IOS_API_KEY`,
`FIREBASE_IOS_APP_ID` e `FIREBASE_SENDER_ID`.

O AdMob (apps "CapiMatch!" Android e iOS) está ligado a este projeto desde
21/12/2026.

## Ainda falta

1. Atualizar a política de privacidade (`capimatch.vercel.app/privacidade/`)
   para citar o Firebase Analytics e o lembrete diário.
2. Preencher o formulário de Segurança dos dados da Play Console, antes da
   produção (em 21/12/2026 ainda estava em branco; o teste interno não exige).
   Respostas, seguindo o guia do AdMob e o que o jogo envia ao Firebase:
   - Coleta ou compartilha dados: **sim**. Criptografados em trânsito: sim.
     Pedido de exclusão: o jogador apaga no jogo (Ajustes → Apagar dados) e
     a política explica.
   - **Local aproximado** (AdMob): coletado e compartilhado; publicidade,
     prevenção de fraudes. Obrigatório.
   - **Interações com o app** (Firebase e AdMob): coletado e compartilhado;
     análise, publicidade. Opcional no Firebase (pode desligar).
   - **Histórico de compras** (Firebase): coletado; análise. Opcional.
   - **Registros de falhas e diagnóstico** (AdMob, desempenho gráfico):
     coletado; análise, funcionalidade do app.
   - **IDs do dispositivo ou outros** (ID de publicidade, ID de instalação do
     Firebase): coletado e compartilhado; publicidade, análise, prevenção de
     fraudes.
   - Nenhum dado é processado só de forma efêmera; nada de nome, e-mail,
     contatos, fotos ou localização precisa.
