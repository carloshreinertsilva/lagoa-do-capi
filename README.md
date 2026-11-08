# Lagoa do Capi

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
| `lib/core/` | Regras puras: lagoa, gerador de 32 bits, 30 fases e robô |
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
dart run tool/simulate.dart 1 30 40
```

Referência atual do robô: fases normais 77%, difíceis 51% e de alívio 92%.

## Refazer as frutas

```sh
node tool/arte/servir.js
```

Abra http://127.0.0.1:18791/, rode `gerar()` no console e depois:

```sh
python tool/arte/montar.py
```

## Ainda não tem

Login, Firebase, ranking, PVP, Termas do Capi, anúncios e loja. O plano está no
esboço: https://claude.ai/artifact/MAXwKMLrFjC9LqhUqkjLkW
