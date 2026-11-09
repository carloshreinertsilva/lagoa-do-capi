# CapiMatch!: plano até o teste nas lojas

Objetivo: **CapiMatch!** (`com.capimatch.app`) no teste interno da Google Play e
no TestFlight, para Android e iOS. Base: o relatório de mercado
(https://claude.ai/artifact/JaD5QMz55xpR7NMy9ovKZM) e a autorização do Carlos em
09/11/2026 para usar anúncio, pacotes e passe como os líderes do gênero.

## O que entra nesta versão

| Área | Conteúdo |
|---|---|
| Abertura | Tela nativa com a cor do jogo, depois logo "CapiMatch!" animado com o Capi e carregamento |
| Menu principal | Jogar (fase atual), Desafio do dia, Duelo, Missões, Loja, Guarda-roupa e pilha, Ajustes |
| Jogo | 100 fases calibradas pelo robô, tutorial de 3 passos, barra de vitórias seguidas, ferramentas, tela de fim |
| Meta | Pilha de bichos, chapéus por marcos e imagem para compartilhar |
| Modos | Desafio do dia (semente da data) e duelo por link, ambos sem servidor |
| Dinheiro | Vídeo com recompensa, intersticial do `AdPolicy`, loja, pacotes e Passe do Capi |
| Ajustes | Som, música, idioma, restaurar compras, privacidade, apagar dados |

## O que fica de fora agora

Firebase, login, ranking global, liga semanal, Corrida, Racha, Termas, times,
notificações, loja na web.

## Regras que não mudam

- Sem caixa surpresa paga, sem sorteio liberado por dinheiro, estrelas ou vídeo
  (ECA Digital, art. 20). Todo prêmio aparece antes.
- Sem banner e sem anúncio durante a partida.
- Sem chat. Anúncio não personalizado por padrão.
- Nunca dizer que o jogo foi o primeiro com peças que sobem. Nada de nomes
  Candy, Saga, Rescue ou Bubble Bear.

## Tarefas

| Frente | Quem | Arquivos | Depende de |
|---|---|---|---|
| Base: nome, identificadores, plano | principal | raiz, `android/`, `ios/` | PR #2 |
| Lojas e nativo: workflows, assinatura, ícones, privacidade | agente Lojas | `.github/`, `tool/`, `android/`, `ios/`, `web/` | Base |
| Jogo: 100 fases, tutorial, vitórias seguidas, ferramentas, fim | agente Jogo | `lib/core/`, `lib/game/`, `lib/screens/jogo_screen.dart` | Base |
| Telas: abertura, menu, ajustes, pilha, chapéus | agente Telas | `lib/screens/`, `lib/main.dart`, `lib/services/colecao.dart` | Base |
| Dinheiro: anúncios, loja, pacotes, passe | agente Dinheiro | `lib/ads/`, `lib/shop/`, `lib/core/passe.dart` | Jogo e Telas |
| Modos: Desafio do dia, duelo por link | agente Modos | `lib/modos/` | Jogo e Telas |
| Arte: logo, ícone, bichos, loja (Gemini com a conta do Carlos) | principal | `art/`, `assets/` | Base |
| Consoles: criar apps, produtos, AdMob, envios | principal | Chrome | Tudo |

## Pronto significa

`dart format`, `flutter analyze` e `flutter test` passando; CI verde na branch;
o `.aab` no teste interno da Play Console; o build no TestFlight.
