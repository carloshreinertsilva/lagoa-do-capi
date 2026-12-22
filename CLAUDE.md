# CapiMatch! — instruções para o Claude Code

Jogo de juntar frutas em Flutter + Flame. Visão geral: `README.md`.

## Fluxo de trabalho

- **Nada vai direto para `main`.** Toda mudança vai numa branch
  (`claude/<assunto>`) e entra por pull request.
- Antes de abrir o PR: `dart format lib test tool`, `flutter analyze` e
  `flutter test`.
- O PR só é mesclado com o **CI verde**.
- O GitHub não protege a `main` em repositório privado no plano grátis. A
  trava é o hook `.githooks/pre-push`, ativado em cada clone com
  `git config core.hooksPath .githooks`. Ela não vale para outras máquinas.
- Textos para o jogador e mensagens de commit/PR em português.

## Pontos de atenção

- O motor em `lib/core/` é determinístico. Mudar `Rng32` ou a ordem das regras
  quebra as partidas gravadas, e `test/motor_test.dart` acusa.
- Mudou `lib/core/fases.dart`? Rode `dart run tool/simulate.dart 1 100 40` (e
  `101 300 40`) e
  compare com os números do README.
- Todo texto que o jogador vê passa por `tr('texto em português')`, com a
  tradução em `lib/l10n/textos.dart`. O teste `test/traducoes_test.dart` falha
  se faltar inglês ou espanhol.
- Ao criar um botão novo, dê um rótulo de acessibilidade (`Semantics`).
- Desafio do dia e duelo (`lib/modos/`) não têm ferramentas, continuar nem
  anúncio. O duelo é entre amigos e o link de duelo está em `docs/duelo.md`.
- Nada de caixa surpresa paga (art. 20 do ECA Digital) e nada de vantagem paga
  no PVP.
