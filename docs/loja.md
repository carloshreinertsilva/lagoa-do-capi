# Loja do CapiMatch! (compras dentro do app)

O jogo vende pela Google Play e pela App Store (`lib/shop/`). Nada é sorteio
pago (ECA Digital, art. 20): o jogador sempre vê o que está comprando.

## Produtos para cadastrar

Cada produto precisa ser ativado. Na Play Console os IDs são exatamente estes,
e todos são produtos no app (quem decide o consumo é o jogo). No App Store
Connect o tipo é o da coluna "App Store" e o ID leva o prefixo `capimatch_`
(por exemplo, `capimatch_remover_anuncios`), porque a Apple não aceita o mesmo
ID em dois apps da mesma equipe e o CapiBlocks já usa os nomes simples.

| ID | Nome | Descrição | App Store | Preço (BRL) |
|---|---|---|---|---|
| `remover_anuncios` | Remover anúncios | Sem anúncios entre fases, para sempre. | Não consumível | R$ 19,90 |
| `pacote_inicial` | Pacote Inicial | Sem anúncios entre fases + 300 estrelas + o Capacete Dourado. | Não consumível | R$ 24,90 |
| `continuacoes_5` | 5 continuações | 5 usos de +5 jogadas, para quando as jogadas acabarem. | Consumível | R$ 4,90 |
| `kit_ferramentas` | Kit de ferramentas | 3 martelos, 3 pás e 3 redemoinhos. | Consumível | R$ 4,90 |
| `estrelas_150` | 150 estrelas | 150 estrelas para ferramentas e chapéus. | Consumível | R$ 4,90 |
| `estrelas_400` | 400 estrelas | 400 estrelas para ferramentas e chapéus. | Consumível | R$ 9,90 |
| `estrelas_1000` | 1.000 estrelas | 1.000 estrelas para ferramentas e chapéus. | Consumível | R$ 19,90 |
| `passe_capi` | Passe do Capi premium | Trilha premium da temporada: 3 chapéus, 141 estrelas e ferramentas. | Consumível | R$ 9,90 |

- Os preços são fixos, sem preço crescente. No jogo, o valor mostrado vem da
  loja; os da tabela só aparecem enquanto ela não responde.
- Remover anúncios e o Pacote Inicial são compras únicas e voltam com
  "Restaurar compras". Os outros podem ser comprados de novo.
- O Passe é um produto único por temporada, sem assinatura (Pix não paga
  assinatura). O app consome a compra, e o jogador pode comprar de novo na
  temporada seguinte.
- As continuações existem para serem compradas antes da partida, porque um Pix
  pode demorar. Durante a partida o botão só gasta o que já está guardado.

## Economia

Quanto o jogador ganha (`lib/core/`):

- Cada fase dá até 3 estrelas; são 100 fases, no máximo 300 estrelas.
- Missões do dia: 2 estrelas por dia, mais os marcos da sequência (5 no dia 3,
  10 no dia 7, 20 no dia 14 e 40 a cada 30 dias).
- Estimativa: um jogador ativo faz umas 5 fases novas por dia, cerca de 15
  estrelas por dia e 100 na primeira semana.

Quanto as estrelas compram, com preço fixo (`Economia` em
`lib/shop/produtos.dart`):

| Item | Preço |
|---|---|
| Martelo, Pá | 20 estrelas |
| Redemoinho | 30 estrelas |
| Touca de Inverno | 60 estrelas |
| Chapéu de Festa | 80 estrelas |
| Chapéu Caipira | 120 estrelas |
| Chapéu de Chef | 150 estrelas |

Uma ferramenta custa pouco mais de um dia de jogo ativo; um chapéu de 150,
cerca de dez dias. O Kit vale 210 estrelas em ferramentas, 40% a mais que o
pacote de 150 estrelas pelo mesmo preço.

As estrelas ganhas jogando não diminuem quando o jogador gasta: os marcos dos
chapéus seguem contando o total ganho. Estrelas compradas não contam para
marcos nem para o passe.

### Decisão: pacotes de estrelas só depois da primeira semana

Os pacotes `estrelas_*` só aparecem 7 dias depois da primeira abertura. Na
primeira semana o jogador ganha cerca de 100 estrelas, e ferramentas de graça
a cada fase nova, então vender moeda ali só empurraria uma criança a gastar
antes de precisar. Os produtos que não são moeda (remover anúncios,
continuações, kit e passe) e o Pacote Inicial, com oferta de 3 dias, ficam
disponíveis desde o início.

## Como funciona no código

- `lib/shop/produtos.dart`: catálogo, `Entrega.aplicar` e `Economia`. Uma
  compra única entrega o conteúdo uma vez; um consumível, uma vez por ID de
  compra, mesmo que a loja o reenvie.
- `lib/shop/carteira.dart`: saldo, compras entregues, continuações e passe,
  salvos no aparelho.
- `lib/shop/loja_play.dart`: `in_app_purchase` no Android e no iOS. Ao abrir,
  no Android, consulta as compras para entregar o Pix aprovado com o jogo
  fechado. Um Pix ainda não pago nunca é entregue, mesmo vindo de "Restaurar
  compras". A compra só é consumida depois da entrega.
- `LojaSimulada`: em depuração e nos testes, a compra passa na hora. A web
  publicada não tem loja.
- Não há servidor para validar compras; quem valida é a loja, no aparelho.

## Anúncios

- `lib/ads/ad_config.dart`: os IDs dos blocos. Preencha os quatro `real*` para
  sair dos IDs de teste do Google. Os IDs de app ficam em `admobAppId`
  (`android/app/build.gradle.kts`) e em `GADApplicationIdentifier`
  (`ios/Runner/Info.plist`).
- `lib/ads/ad_policy.dart`: nenhum intersticial antes de vencer a fase 6, nos
  5 primeiros minutos da sessão ou a menos de 6 minutos do anúncio anterior.
  Quem comprou Remover anúncios ou o Pacote Inicial não vê nenhum.
- Vídeo sempre opcional: +3 jogadas, uma vez por tentativa.
- Todo pedido sai como não personalizado (`nonPersonalizedAds: true`), com a
  mensagem de consentimento do UMP onde a lei exige. A opção de rever o
  consentimento fica no fim da Loja.
- Sem banner e nada durante a partida.
