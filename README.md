# CapiMatch!

Jogo de juntar frutas do universo do Capi (Flutter + Flame). As frutas boiam e
sobem, e os filhotes presos nas bolhas precisam chegar à superfície.

## Como rodar

```sh
flutter pub get
flutter run -d chrome
flutter test
```

## Como está organizado

| Pasta | O que tem |
|---|---|
| `lib/core/` | Regras puras: lagoa, gerador de 32 bits, 300 fases e robô |
| `lib/game/` | Cena Flame: desenho, animação e toque |
| `lib/screens/` | Mapa de fases e tela de jogo |
| `lib/services/` | Progresso no aparelho e sons |
| `lib/l10n/` | Textos em português, inglês e espanhol |
| `tool/simulate.dart` | Robô que confere a curva de dificuldade |
| `tool/arte/` | Modelos 3D das frutas e geração dos sprites |

## Regras do motor

Mesma semente + mesmas jogadas = mesmo resultado. O teste
`test/motor_test.dart` compara o motor com o protótipo em JavaScript
(`test/golden_motor.json`), jogada por jogada. Mudar `Rng32` ou a ordem das
regras quebra as partidas gravadas.

Mudou as fases? Confira a curva:

```sh
dart run tool/simulate.dart 1 100 40
dart run tool/simulate.dart 101 300 40
dart run tool/gente.dart 1 300 60
```

O robô prevê as cascatas e as frutas que ainda vão entrar, e gente não. Por
isso as metas de pontos e de coleta saem de `tool/gente.dart`, que joga vendo só
o tabuleiro. Depois de `calibra`, rode sempre `dart run tool/gente.dart ajusta`
(cerca de 3 minutos) e, por último, `dart run tool/gente.dart aperta 11 300`:
ele aperta as fases que um jogador atento vence fácil demais contando os bônus da
barra de vitórias (teto de 62% caindo para 52% nas normais, 42% para 36% nas
difíceis, 85% para 80% nas de alívio). Alvo do jogador "metade atento": 90% nas fases 1 a 6, 80%
na 7 e na 8, 60% na 9 e na 10; depois, 45% nas normais, 30% nas difíceis e 70%
nas de alívio. As metas de filhotes, lodo e bloqueios continuam medidas pelo robô.

Referência atual do robô (40 partidas por fase):

| Medida | Fases 1 a 100 | Fases 101 a 300 |
|---|---|---|
| Fases normais | 79% (de 43% a 100%) | 73% (de 35% a 100%) |
| Fases difíceis | 53% (de 33% a 98%) | 57% (de 38% a 100%) |
| Fases de alívio | 90% (de 73% a 100%) | 92% (de 73% a 100%) |
| Banco de sementes, ajuda 1 (1 derrota) | 81% | 82% |
| Banco de sementes, ajuda 2 (2 derrotas seguidas) | 85% | 86% |

Estrelas nas vitórias: 12% com 1, 21% com 2 e 65% com 3 (1 a 100); 14% com 1, 21% com 2 e 63% com 3 (101 a 300). Jogadas e sementes ficam em
`lib/core/fases_calibradas.dart`, gerado por
`dart run tool/simulate.dart calibra 120`. Para refazer só um trecho sem mexer
no resto da tabela: `dart run tool/simulate.dart calibra 120 101 300`. O teste
`test/bloqueios_test.dart` confere que as fases 1 a 100 continuam iguais à foto
em `test/fases_1a100.json` (gerada por `dart run tool/fases_foto.dart`).

### Bloqueios (fase 101 em diante)

- **Tronco** (101+; com 2 camadas a partir da 130): ocupa a casa, não troca,
  não combina e não se move. Perde uma camada quando há combinação numa casa
  vizinha (cima, baixo, lados) ou quando um especial ou ferramenta o atinge;
  no máximo uma camada por limpeza. Martelo e Pá podem ser usados direto nele.
- **Aguapé** (151+): ocupa a casa como o tronco, com 1 camada. Ao fim de uma
  troca em que nenhum aguapé foi destruído, um aguapé cobre uma fruta comum
  vizinha (nunca filhote nem especial), escolhida por um sorteio próprio da
  partida; para de crescer com 12 casas.
- **Gravidade:** as frutas continuam subindo pela coluna e passam por trás do
  bloqueio. O filhote é salvo na primeira casa livre do alto da coluna.
- Metas novas: "quebrar todos os troncos" (sozinha ou com filhotes) e "limpar
  todo o aguapé" (sozinha ou com troncos). Nas outras metas, metade das fases
  ganha de 2 a 4 troncos de enfeite.

## Refazer a arte

As frutas são pintadas no Gemini, em vinil 3D, com fundo liso verde `#00FF00`
(magenta `#FF00FF` no limão). Os originais ficam em `art/frutas/fontes/`. Para
recortar uma fruta nova, gere o PNG em `art/frutas/` a partir do recorte:

```sh
python tool/arte/recortar_fundo.py art/frutas/fontes/caju.jpg art/frutas/fontes/caju.webp
python -c "from PIL import Image; Image.open('art/frutas/fontes/caju.webp').save('art/frutas/caju.png')"
python tool/arte/montar.py
```

A bolha e as medalhas dos especiais são renderizadas em 3D: rode
`node tool/arte/servir.js`, abra http://127.0.0.1:18791/, execute
`gerar(['bolha', 'esp_linhah', 'esp_linhav', 'esp_pa', 'esp_redemoinho'])` no
console e depois `montar.py`.

## Missões e sequência de dias

A partir da fase 4, o jogador recebe 3 missões por dia, iguais para todos com o
mesmo progresso (`lib/core/missoes.dart`). Concluir as 3 soma um dia à sequência
e dá 2 estrelas, com prêmios fixos aos 3, 7, 14 e a cada 30 dias. Um dia perdido
é perdoado uma vez, e o perdão volta a cada 7 dias seguidos. A recompensa vem
das missões, nunca do tempo no app, e o dia termina quando as 3 ficam prontas.

## Ainda não tem

Login, Firebase, ranking, PVP, Termas do Capi, anúncios e loja. O plano está no
esboço: https://claude.ai/artifact/MAXwKMLrFjC9LqhUqkjLkW
