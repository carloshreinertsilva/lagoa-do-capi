# Passe do Capi

Temporadas de 30 dias a partir de 01/11/2026 (`lib/core/passe.dart`). Tela:
`lib/screens/passe_screen.dart`, aberta pela Loja.

- **Pontos:** cada estrela ganha jogando (fases e missões) vale 1 ponto.
  Estrelas compradas ou ganhas no próprio passe não contam.
- **Níveis:** 30, um a cada 10 pontos (300 pontos para completar). Um jogador
  ativo, com cerca de 15 estrelas por dia, completa em umas 3 semanas. Quem já
  venceu as 100 fases só ganha pontos pelas missões.
- **Trilha grátis:** 81 estrelas e 14 ferramentas, para todos.
- **Trilha premium** (produto `passe_capi`, R$ 9,90, compra única por
  temporada, sem assinatura): 141 estrelas, ferramentas e 3 chapéus do catálogo:

  | Nível | Chapéu |
  |---|---|
  | 10 | Tricórnio Pirata |
  | 20 | Chapéu de Mago |
  | 30 | Cartola |

- **Comprar no meio da temporada** libera também os prêmios dos níveis já
  alcançados.
- **Chapéu repetido:** quem já tem o chapéu recebe 30 estrelas no lugar. A tela
  mostra isso antes de o jogador pegar.
- **Nada é sorteado:** todas as recompensas aparecem desde o início (ECA
  Digital, art. 20).

As temporadas repetem a mesma trilha. Para uma temporada com itens novos, troque
`chapeusDoPasse`, escolhendo pelo número da temporada se quiser manter as
anteriores.
