# Loja do CapiMatch! (compras dentro do app)

O jogo vende ajudas pela Google Play e pela App Store (`lib/shop/`). A receita
vem principalmente das ajudas compradas depois de uma derrota; o anúncio é
complemento. Nada é sorteio pago (ECA Digital, art. 20): o jogador sempre vê o
que está comprando e quanto custa.

## Produtos para cadastrar (tarefa do Carlos)

**Os IDs abaixo ainda precisam ser cadastrados e ativados nas lojas pelo
Carlos.** Enquanto não existirem lá, o jogo mostra o preço da tabela e a compra
responde "a loja não está disponível agora".

Na Play Console os IDs são exatamente estes, todos como produtos no app (quem
decide o consumo é o jogo). No App Store Connect o tipo é o da coluna
"App Store" e o ID leva o prefixo `capimatch_` (por exemplo,
`capimatch_jogadas_5`), porque a Apple não aceita o mesmo ID em dois apps da
mesma equipe.

| ID | Nome | Descrição | App Store | Preço (BRL) |
|---|---|---|---|---|
| `remover_anuncios` | Remover anúncios | Sem anúncios entre fases, para sempre. | Não consumível | R$ 9,90 |
| `jogadas_5` | +5 jogadas | Mais 5 jogadas para terminar a fase. | Consumível | R$ 1,90 |
| `martelos_3` | 3 martelos | Cada martelo limpa uma linha inteira. | Consumível | R$ 4,90 |
| `mini_kit` | Mini kit | 1 martelo, 1 pá e 1 redemoinho. | Consumível | R$ 4,90 |
| `kit_ferramentas` | Kit de ferramentas | 3 martelos, 3 pás e 3 redemoinhos. | Consumível | R$ 9,90 |
| `pacote_boas_vindas` | Pacote de boas-vindas | 3 martelos, 3 pás, 3 redemoinhos e 3 usos de +5 jogadas. | Não consumível | R$ 4,90 |

- Preço fixo, sem preço que sobe. No jogo, o valor mostrado vem da loja; o da
  tabela só aparece enquanto ela não responde.
- Remover anúncios e o pacote de boas-vindas são compras únicas e voltam com
  "Restaurar compras". Os outros podem ser comprados de novo.
- O pacote de boas-vindas não tira os anúncios (isso é o outro produto).

### Produtos antigos, fora de venda

`pacote_inicial`, `continuacoes_5`, `estrelas_150`, `estrelas_400`,
`estrelas_1000` e `passe_capi` continuam no código (`aVenda: false`) só para
quem já comprou: "Restaurar compras" e um Pix aprovado depois ainda são
entregues. Na Play Console, desative-os em vez de apagar.

## Onde a venda aparece

As regras ficam em `lib/ofertas/motor_ofertas.dart` (puro e testado em
`test/ofertas_test.dart`):

- **Derrota** (a partir da fase 5): "Quase!" e "Faltaram só X!" só quando
  faltou pouco de verdade (uma meta só, até 3 unidades ou até 20% dela,
  `MotorOfertas.faltouPouco`). Fora disso, "Não foi dessa vez!" e a linha
  "Faltaram 14 casas de lodo". Com vitórias seguidas acesas, o aviso
  verdadeiro "Se desistir, você perde as vitórias seguidas" (a barra só zera
  quando o jogador desiste). O botão de compra é o grande e colorido; a segunda opção é
  "+2 jogadas com vídeo" (o vídeo dá menos que a compra, de propósito);
  "Não, obrigado" fica visível, menor. Uma oferta por
  tentativa. Quem tem usos guardados vê primeiro "Usar +5 jogadas".
- **Antes de fase difícil**: o mapa marca as fases difíceis com o selo
  "Difícil", e a pré-fase oferece 3 martelos (ou 1 martelo com vídeo) no mesmo
  padrão. Não aparece para quem já tem 3 martelos.
- **No meio da fase** (campanha): a ferramenta zerada mostra um "+" e abre
  `CartaoReforco`: 3 martelos (ou o Mini kit, para a pá e o redemoinho), o
  Kit e 1 ferramenta por vídeo. Só abre quando o jogador toca.
- **Loja**: botão no menu e no mapa. Um botão dá 1 ferramenta por vídeo (a que
  o jogador tem menos), dentro do limite do dia.
- **Limite de vídeos por dia**: 5 de jogadas e 3 de ferramenta
  (`MotorOfertas.videosJogadasPorDia` e `videosFerramentaPorDia`).
- **Pacote de boas-vindas**: oferecido uma vez, ao sair da 8ª vitória. Depois
  fica na loja, sem prazo, até ser comprado. A âncora riscada é calculada do
  catálogo (`AncoraBoasVindas`: Kit + 3 × +5 jogadas = R$ 15,60, -69%) e só
  aparece se a loja cobra os preços da tabela.
- **Depois de uma vitória, no máximo um aviso**, nesta ordem
  (`MotorOfertas.aposVitoria`): pacote de boas-vindas, pedido do lembrete,
  outros jogos do Capi e, por último, o intersticial (se a `AdPolicy`
  deixar).
- Nunca duas ofertas seguidas sem uma partida entre elas.
- A compra (ou o uso já guardado) é sempre o botão principal; o vídeo vem
  embaixo.
- A dica de quem fica parado só existe até a fase 10 (`Recursos.faseDica`).
- Fora de questão: contagem regressiva, "últimas unidades", preço que sobe,
  recusa escondida e qualquer informação falsa.
- **A dificuldade nunca depende de compra ou anúncio.** O único ajuste é o
  banco de sementes por derrotas seguidas (`lib/core/fases.dart`), igual para
  todos.
- Desafio do dia e duelo não têm ferramentas, continuar, ofertas nem anúncio.

As ferramentas seguem como prêmio fixo a cada 5 fases (`Fases.premio`).

## Como funciona no código

- `lib/shop/produtos.dart`: catálogo e `Entrega.aplicar`. Uma compra única
  entrega o conteúdo uma vez; um consumível, uma vez por ID de compra, mesmo
  que a loja o reenvie. `+5 jogadas` entra como um uso guardado; na derrota, o
  jogo usa na hora.
- `lib/shop/carteira.dart`: compras entregues, usos guardados e ferramentas,
  salvos no aparelho.
- `lib/shop/loja_play.dart`: `in_app_purchase` no Android e no iOS. Ao abrir,
  no Android, consulta as compras para entregar o Pix aprovado com o jogo
  fechado. Um Pix ainda não pago nunca é entregue. A compra só é consumida
  depois da entrega. Um Pix pendente na derrota avisa o jogador; quando for
  aprovado, as jogadas ficam guardadas para a próxima vez.
- `lib/services/vendas.dart`: liga o motor de ofertas à loja, ao vídeo e ao
  registro (`lib/analise/`).
- `LojaSimulada`: em depuração, nos testes e no build de demonstração
  (`--dart-define=CAPI_DEMO=true`), a compra passa na hora. A web publicada não
  tem loja.
- Partes desligadas (missões, guarda-roupa, passe, compra com estrelas) ficam
  no código, presas a constantes em `lib/recursos.dart`. As estrelas agora são
  só a nota de cada fase (1 a 3).
- Não há servidor para validar compras; quem valida é a loja, no aparelho.

## Anúncios

- `lib/ads/ad_config.dart`: os IDs dos blocos. Preencha os quatro `real*` para
  sair dos IDs de teste do Google. Os IDs de app ficam em `admobAppId`
  (`android/app/build.gradle.kts`) e em `GADApplicationIdentifier`
  (`ios/Runner/Info.plist`).
- `lib/ads/ad_policy.dart`: nenhum intersticial antes de vencer a fase 6, nos
  2 primeiros minutos da sessão ou a menos de 2 minutos do anúncio anterior. No
  "Tentar de novo" o intervalo é de 1 minuto. Se um anúncio não carrega, o jogo
  tenta de novo sozinho (15 s, 30 s, 1, 2 e 4 minutos).
  Quem comprou Remover anúncios não vê nenhum. Depois de uma vitória com o
  pacote de boas-vindas, o pedido do lembrete ou os outros jogos do Capi, não
  há intersticial.
- Vídeo sempre opcional: +2 jogadas na derrota, 1 martelo na pré-fase ou 1
  ferramenta no meio da fase e na loja.
- Todo pedido sai como não personalizado (`nonPersonalizedAds: true`), com a
  mensagem de consentimento do UMP onde a lei exige. A opção de rever o
  consentimento fica no fim da Loja.
- Sem banner e nada durante a partida.
