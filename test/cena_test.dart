import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/game/lagoa_game.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/ui/kit.dart';

Fase _fase({int jogadas = 8, int meta = 999999}) => Fase(
  numero: 1,
  config: const ConfigLagoa(
    seed: 4242,
    filhotes: [Pos(4, 2), Pos(6, 5)],
    lodo: [Pos(7, 1), Pos(6, 3), Pos(5, 0)],
    presentes: [
      Presente(Pos(7, 2), Especial.linhaH),
      Presente(Pos(7, 4), Especial.pa),
      Presente(Pos(6, 6), Especial.redemoinho),
      Presente(Pos(5, 1), Especial.linhaV),
    ],
  ),
  jogadas: jogadas,
  dificuldade: Dificuldade.normal,
  metaPontos: meta,
);

const _quadro = Duration(milliseconds: 16);

/// Monta a cena num GameWidget e espera ela carregar (imagens são I/O real).
Future<LagoaGame> _monta(
  WidgetTester t,
  Fase f, {
  void Function(bool)? aoFim,
}) async {
  t.view.physicalSize = const Size(390, 600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final g = LagoaGame(fase: f, aoMudar: () {}, aoFim: aoFim ?? (_) {});
  await t.pumpWidget(
    MaterialApp(
      home: Scaffold(body: GameWidget(game: g)),
    ),
  );
  for (var i = 0; i < 200 && !g.isLoaded; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await t.pump(_quadro);
  }
  expect(g.isLoaded, isTrue, reason: 'a cena não carregou');
  for (var i = 0; i < 5; i++) {
    await t.pump(_quadro);
  }
  return g;
}

/// Avança quadros de 16 ms até a cena liberar (ou estourar o limite).
Future<void> _assenta(WidgetTester t, LagoaGame g, {int max = 600}) async {
  for (var i = 0; i < max && g.ocupado; i++) {
    await t.pump(_quadro);
  }
}

Future<void> _quadros(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await t.pump(_quadro);
  }
}

/// Uma troca vizinha que não forma nada.
Troca? _invalida(Lagoa l) {
  for (var r = 0; r < Lagoa.h; r++) {
    for (var c = 0; c + 1 < Lagoa.w; c++) {
      final a = Pos(r, c), b = Pos(r, c + 1);
      final pa = l.cel[r][c], pb = l.cel[r][c + 1];
      if (pa == null || pb == null || pa.eFilhote || pb.eFilhote) continue;
      if (pa.especial != null || pb.especial != null) continue;
      if (!l.podeTrocar(a, b)) return Troca(a, b);
    }
  }
  return null;
}

void main() {
  setUp(() {
    idiomaAtual = 'pt';
    Kit.animacoesLigadas = true;
  });
  tearDown(() => Kit.animacoesLigadas = false);

  testWidgets('trocas com animações ligadas terminam e liberam a cena', (
    t,
  ) async {
    final g = await _monta(t, _fase());
    final inv = _invalida(g.lagoa);
    expect(inv, isNotNull);
    unawaited(g.trocaDeTeste(inv!.a, inv.b));
    await t.pump(_quadro);
    expect(g.ocupado, isTrue);
    await _assenta(t, g);
    expect(g.ocupado, isFalse);
    expect(g.usadas, 0);

    // Primeiro dispara os especiais (presentes), depois trocas comuns.
    for (var i = 0; i < 5; i++) {
      final l = g.lagoa;
      final todas = l.trocasValidas();
      final especial = todas.where(
        (x) =>
            l.cel[x.a.r][x.a.c]!.especial != null ||
            l.cel[x.b.r][x.b.c]!.especial != null,
      );
      final tr = especial.isNotEmpty ? especial.first : todas.first;
      unawaited(g.trocaDeTeste(tr.a, tr.b));
      await t.pump(_quadro);
      expect(g.ocupado, isTrue);
      await _assenta(t, g);
      expect(g.ocupado, isFalse, reason: 'a jogada $i não terminou');
      expect(t.takeException(), isNull);
    }
    expect(g.usadas, 5);
    // Deixa os efeitos (partículas, faixas, textos) terminarem.
    await _quadros(t, 150);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('derrota espera a cena e continuar devolve o jogo', (t) async {
    final fins = <bool>[];
    final g = await _monta(t, _fase(jogadas: 1), aoFim: fins.add);
    final tr = g.lagoa.trocasValidas().first;
    unawaited(g.trocaDeTeste(tr.a, tr.b));
    await _assenta(t, g);
    expect(fins, isEmpty, reason: 'o fim espera a cena de derrota');
    await _quadros(t, 90);
    expect(fins, [false]);
    expect(g.restantes, 0);

    g.continuar(2);
    expect(g.restantes, 2);
    final outra = g.lagoa.trocasValidas().first;
    unawaited(g.trocaDeTeste(outra.a, outra.b));
    await t.pump(_quadro);
    expect(g.ocupado, isTrue);
    await _assenta(t, g);
    expect(g.ocupado, isFalse);
    expect(g.usadas, 0);
    await _quadros(t, 60);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('vitória comemora antes de avisar a tela', (t) async {
    final fins = <bool>[];
    final g = await _monta(t, _fase(meta: 1), aoFim: fins.add);
    final tr = g.lagoa.trocasValidas().first;
    unawaited(g.trocaDeTeste(tr.a, tr.b));
    await _assenta(t, g);
    await _quadros(t, 20);
    expect(fins, isEmpty, reason: 'a comemoração dura ~1 s');
    await _quadros(t, 100);
    expect(fins, [true]);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('sem animações o fim chega logo', (t) async {
    Kit.animacoesLigadas = false;
    final fins = <bool>[];
    final g = await _monta(t, _fase(meta: 1), aoFim: fins.add);
    final tr = g.lagoa.trocasValidas().first;
    unawaited(g.trocaDeTeste(tr.a, tr.b));
    await _assenta(t, g);
    await _quadros(t, 20);
    expect(fins, [true]);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('as três ferramentas animam e liberam a cena', (t) async {
    final g = await _monta(t, _fase());
    final usadas = <Ferramenta>[];
    g.aoUsarFerramenta = usadas.add;
    for (final f in Ferramenta.values) {
      unawaited(g.ferramentaDeTeste(f, const Pos(3, 3)));
      await t.pump(_quadro);
      await _assenta(t, g);
      expect(g.ocupado, isFalse);
      await _quadros(t, 30);
      expect(t.takeException(), isNull);
    }
    expect(usadas, Ferramenta.values);
    expect(g.usadas, 0);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('ferramenta armada e dica imediata desenham sem erro', (t) async {
    final g = await _monta(t, _fase());
    g
      ..dicaImediata = true
      ..armada = Ferramenta.martelo;
    await _quadros(t, 60);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
