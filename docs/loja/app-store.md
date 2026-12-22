# Ficha da App Store: CapiMatch!

Textos e prints para o App Store Connect (app 6832400325). Idiomas: pt-BR
(padrão), en-US e es-MX. Só descrevem o que o jogo já tem. Os limites são
conferidos por `python tool/loja/conferir.py`.

A Apple compara os apps da mesma conta (regra 4.3; o CapiBlocks foi recusado
por ela em 13/11/2026). Por isso a ficha abre com o que é só deste jogo: as
frutas que boiam, o Capi que reage e o duelo por link. O Carlos liberou em
22/12/2026 o envio antes da aprovação do CapiBlocks. **Enviar para revisão só
com o "sim" dele.**

| Campo | Valor |
|---|---|
| Categoria | Jogos › Casual e Quebra-cabeça |
| URL de suporte | `https://www.chstech.dev.br` |
| URL de marketing | `https://capimatch.vercel.app` |
| Política de privacidade | `https://capimatch.vercel.app/privacidade` |
| Direitos autorais | `2026 CHS CONSULTORIA LTDA` |
| Prints 1320x2868 (6,9") | `docs/loja/app-store/<idioma>/` (6 por idioma, nesta ordem) |

O app é só para iPhone: não pede prints de iPad.

O tamanho obrigatório no App Store Connect é o de 6,3" (1206x2622); o de 6,9" é
opcional e também foi enviado. Para gerar o de 6,3":
`python tool/loja/reduzir_apple.py <saida>`. Os dois vão pelo Gerenciador de
mídia, um idioma por vez.

Para refazer os prints: `ALTURA=846 node tool/loja/capturar.cjs …` e depois
`python tool/loja/montar.py <telas> apple`.

## pt-BR

**Nome**
```text
CapiMatch! Frutas na Lagoa
```
**Subtítulo**
```text
Junte 3 e desafie os amigos
```
**Texto promocional**
```text
O Capi ganhou gestos novos: bate palmas, pula e dança com os seus combos. Venha ver até onde você chega nas 300 fases da lagoa!
```
**Palavras-chave**
```text
capivara,combinar,match 3,puzzle,quebra-cabeça,combo,duelo,caju,acerola,relaxar,fases,offline
```
**Descrição**
```text
Aqui as frutas não caem: elas boiam! No CapiMatch!, as frutas novas chegam por baixo e sobem até a superfície da lagoa. Isso muda cada jogada, porque o combo nasce de baixo para cima.

E você não joga sozinho. O Capi, a capivara mais tranquila da lagoa, fica ao lado do tabuleiro: segue as jogadas com os olhos, bate palmas, pula e dança com os combos e torce por você nas últimas jogadas.

FRUTAS DO BRASIL
Junte acerola, caju, limão, jabuticaba e coco. Combine 4 ou mais para criar peças que varrem uma linha, limpam uma área ou chamam o redemoinho, que leva todas as frutas de um tipo.

300 FASES NA LAGOA
Colete frutas, limpe o lodo, quebre os troncos e segure o aguapé antes que ele se espalhe. Cada fase tem jogadas contadas e até 3 estrelas.

DUELO POR LINK
Foi bem? Mande o link do duelo. Seu amigo joga o mesmo tabuleiro, e vocês descobrem quem fez mais pontos. No duelo ninguém usa ferramentas: só valem as jogadas.

TODO DIA TEM ALGO NOVO
• Desafio do dia, com um tabuleiro novo
• Missões diárias e prêmios de dias seguidos
• Colheita da semana: encha o cesto e ganhe ferramentas

DO SEU JEITO
• As fases funcionam sem internet
• Sem cadastro
• Sem anúncio no meio da partida

O jogo tem anúncios e compras opcionais. O que você compra aparece sempre antes de pagar: nada de caixa surpresa.
```

## en-US

**Nome**
```text
CapiMatch! Floating Fruits
```
**Subtítulo**
```text
Match 3 & duel your friends
```
**Texto promocional**
```text
Capi has new moves: he claps, jumps and dances along with your combos. How far can you get in the lagoon's 300 levels?
```
**Palavras-chave**
```text
capybara,puzzle,combo,lagoon,brazil,tropical,relaxing,offline,levels,casual,swap,tiles,cute,water
```
**Descrição**
```text
Here, fruits don't fall: they float! In CapiMatch!, new fruits arrive from below and rise to the surface of the lagoon. That changes every move, because combos build from the bottom up.

And you don't play alone. Capi, the most laid-back capybara in the lagoon, sits next to the board: he follows your moves with his eyes, claps, jumps and dances with your combos, and cheers for you in the last moves.

FRUITS FROM BRAZIL
Match acerolas, cashew fruits, limes, jabuticabas and coconuts. Match 4 or more to create pieces that sweep a line, clear an area or call the whirlpool, which takes every fruit of one kind.

300 LEVELS IN THE LAGOON
Collect fruits, clean the mud, break logs and hold back the water hyacinth before it spreads. Every level has limited moves and up to 3 stars.

DUEL BY LINK
Had a great game? Send the duel link. Your friend plays the same board, and you find out who scored more. No tools in duels: only your moves count.

SOMETHING NEW EVERY DAY
• Daily challenge with a new board
• Daily missions and streak rewards
• Weekly harvest: fill the basket and earn tools

PLAY YOUR WAY
• Levels work without internet
• No sign-up
• No ads in the middle of a game

The game has ads and optional purchases. You always see what you are buying before you pay: no loot boxes.
```

## es-MX

**Nome**
```text
CapiMatch! Frutas Flotantes
```
**Subtítulo**
```text
Junta 3 y reta a tus amigos
```
**Texto promocional**
```text
Capi tiene gestos nuevos: aplaude, salta y baila con tus combos. ¿Hasta dónde llegarás en los 300 niveles de la laguna?
```
**Palavras-chave**
```text
capibara,carpincho,combinar,match 3,puzzle,rompecabezas,combo,duelo,relajante,niveles,laguna
```
**Descrição**
```text
Aquí las frutas no caen: ¡flotan! En CapiMatch!, las frutas nuevas llegan desde abajo y suben hasta la superficie de la laguna. Eso cambia cada jugada, porque el combo nace de abajo hacia arriba.

Y no juegas solo. Capi, el capibara más tranquilo de la laguna, está junto al tablero: sigue tus jugadas con los ojos, aplaude, salta y baila con los combos y te anima en las últimas jugadas.

FRUTAS DE BRASIL
Junta acerolas, cajús, limas, jabuticabas y cocos. Combina 4 o más para crear piezas que barren una línea, limpian una zona o llaman al remolino, que se lleva todas las frutas de un tipo.

300 NIVELES EN LA LAGUNA
Recoge frutas, limpia el lodo, rompe troncos y frena el jacinto de agua antes de que se extienda. Cada nivel tiene jugadas contadas y hasta 3 estrellas.

DUELO POR ENLACE
¿Te fue bien? Envía el enlace del duelo. Tu amigo juega el mismo tablero y descubren quién hizo más puntos. En el duelo nadie usa herramientas: solo cuentan las jugadas.

CADA DÍA HAY ALGO NUEVO
• Desafío del día, con un tablero nuevo
• Misiones diarias y premios de racha
• Cosecha de la semana: llena la cesta y gana herramientas

A TU MANERA
• Los niveles funcionan sin internet
• Sin registro
• Sin anuncios en medio de la partida

El juego tiene anuncios y compras opcionales. Siempre ves lo que compras antes de pagar: nada de cajas sorpresa.
```

## Notas para a revisão (em inglês)

```text
Hello App Review team,

CapiMatch! is an original match-3 game by CHS TECH. It is not built from a template or purchased source code. No account is needed.

What is specific to this game:
- Fruits float instead of falling. New pieces enter from the bottom of the board and rise to the surface, so cascades build upwards.
- Capi, our own capybara character, stays next to the board and reacts to each move: he follows the swap with his eyes, claps, jumps, dances and cheers.
- Obstacles from a Brazilian lagoon: mud, logs and water hyacinth that spreads after any move that does not hit it.
- Duel by link: two friends play the same board and compare scores, with no server and no account. Tools and ads are disabled in duels.

Relation to our other apps: they share the Capi character, but each one is a different kind of game. CapiBlocks is a block-placing puzzle, CapiWisp! is a river run, CapiFind! is a hidden-object game and CapiHard is an obstacle-dodging game. CapiMatch! is our only match-3 game.

Where to find things:
- Shop and in-app purchases: "Loja" (Shop) button at the top right of the main menu. "Restore purchases" is on the same screen.
- Ads: between levels, plus optional rewarded videos. Ads are not personalized and the app does not track users.
- There are no loot boxes or paid random items.

Contact: contato@chstech.dev.br
```
