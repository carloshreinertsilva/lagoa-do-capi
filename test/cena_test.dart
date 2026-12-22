import 'dart:async';
import 'dart:math' show min;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/game/lagoa_game.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/ui/kit.dart';

Fase _fase({
  int jogadas = 8,
  int meta = 999999,
  int? coletar,
  List<Pos> filhotes = const [Pos(4, 2), Pos(6, 5)],
}) => Fase(
  numero: 1,
  config: ConfigLagoa(
    seed: 4242,
    filhotes: filhotes,
    lodo: const [Pos(7, 1), Pos(6, 3), Pos(5, 0)],
    presentes: const [
      Presente(Pos(7, 2), Especial.linhaH),
      Presente(Pos(7, 4), Especial.pa),
      Presente(Pos(6, 6), Especial.redemoinho),
      Presente(Pos(5, 1), Especial.linhaV),
    ],
  ),
  jogadas: jogadas,
  dificuldade: Dificuldade.normal,
  metaPontos: meta,
  coletarTipo: coletar,
  coletarQtd: coletar == null ? null : 9999,
);

const _quadro = Duration(milliseconds: 16);

/// Monta a cena num GameWidget e espera ela carregar (imagens são I/O real)
/// e a entrada das frutas terminar (a menos que [entrada] seja falso).
Future<LagoaGame> _monta(
  WidgetTester t,
  Fase f, {
  void Function(bool)? aoFim,
  void Function()? aoMudar,
  bool entrada = true,
}) async {
  t.view.physicalSize = const Size(390, 600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  late final LagoaGame g;
  g = LagoaGame(fase: f, aoMudar: aoMudar ?? () {}, aoFim: aoFim ?? (_) {});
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
  if (!entrada) return g;
  for (var i = 0; i < 5; i++) {
    await t.pump(_quadro);
  }
  await _assenta(t, g);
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
    expect(g.restantesNaTela, 2);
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
    expect(fins, isEmpty, reason: 'a comemoração dura mais de 1 s');
    await _quadros(t, 180);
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

  testWidgets('a entrada das frutas segura os toques e termina rápido', (
    t,
  ) async {
    final g = await _monta(t, _fase(), entrada: false);
    expect(g.ocupado, isTrue, reason: 'as frutas ainda estão subindo');
    final tr = g.lagoa.trocasValidas().first;
    await g.trocaDeTeste(tr.a, tr.b);
    expect(g.usadas, 0, reason: 'toque durante a entrada é ignorado');
    var quadros = 0;
    while (g.ocupado && quadros < 200) {
      await t.pump(_quadro);
      quadros++;
    }
    expect(g.ocupado, isFalse);
    // ≤ 0,9 s (com folga para o primeiro quadro e o carregamento).
    expect(quadros * 16, lessThanOrEqualTo(1000));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('frutas da meta de coleta voam para o placar', (t) async {
    final voos = <Voo>[];
    final g = await _monta(t, _fase(coletar: 1, jogadas: 30));
    g.aoVoo = voos.add;
    for (var i = 0; i < 6; i++) {
      final tr = g.lagoa.trocasValidas().first;
      unawaited(g.trocaDeTeste(tr.a, tr.b));
      await t.pump(_quadro);
      await _assenta(t, g);
    }
    unawaited(g.ferramentaDeTeste(Ferramenta.redemoinho, const Pos(3, 3)));
    await t.pump(_quadro);
    await _assenta(t, g);
    await _quadros(t, 30);
    final frutas = voos.where((v) => v.tipo == TipoVoo.fruta).toList();
    expect(frutas.every((v) => v.fruta == 1), isTrue);
    final total = frutas.fold(0, (n, v) => n + v.valor);
    expect(total, g.lagoa.coletadas[1]);
    expect(total, greaterThan(0));
    expect(voos.where((v) => v.tipo == TipoVoo.pontos), isNotEmpty);
    for (final v in voos) {
      expect(v.local.dx, inInclusiveRange(0, 390));
      expect(v.local.dy, inInclusiveRange(0, 600));
    }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('sem meta de coleta não voa fruta; resgate voa filhote', (
    t,
  ) async {
    final voos = <Voo>[];
    final g = await _monta(t, _fase(filhotes: const [Pos(0, 3)]));
    g.aoVoo = voos.add;
    final tr = g.lagoa.trocasValidas().first;
    unawaited(g.trocaDeTeste(tr.a, tr.b));
    await t.pump(_quadro);
    await _assenta(t, g);
    await _quadros(t, 10);
    expect(g.lagoa.resgatados, greaterThan(0));
    expect(voos.where((v) => v.tipo == TipoVoo.fruta), isEmpty);
    expect(
      voos.where((v) => v.tipo == TipoVoo.filhote).length,
      g.lagoa.resgatados,
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('festa de bônus desce as jogadas sem mexer nos pontos', (
    t,
  ) async {
    final fins = <bool>[];
    final naTela = <int>[];
    late LagoaGame g;
    var pontosNoFim = -1, telaNoFim = -1;
    g = await _monta(
      t,
      _fase(meta: 1, jogadas: 8),
      aoMudar: () => naTela.add(g.restantesNaTela),
      aoFim: (v) {
        fins.add(v);
        pontosNoFim = g.lagoa.pontos;
        telaNoFim = g.restantesNaTela;
      },
    );
    final impactos = <double>[];
    g.aoImpacto = impactos.add;
    final tr = g.lagoa.trocasValidas().first;
    unawaited(g.trocaDeTeste(tr.a, tr.b));
    await t.pump(_quadro);
    await _assenta(t, g);
    final pontos = g.lagoa.pontos;
    expect(g.restantes, 7);
    naTela.clear();
    var quadros = 0;
    while (fins.isEmpty && quadros < 400) {
      await t.pump(_quadro);
      quadros++;
    }
    expect(fins, [true]);
    expect(quadros * 16, lessThanOrEqualTo(2700), reason: 'festa ≤ 2,6 s');
    expect(telaNoFim, 0);
    expect(pontosNoFim, pontos);
    expect(g.lagoa.pontos, pontos);
    expect(g.usadas, 1);
    // Desce de uma em uma até zero.
    expect(naTela.first, 6);
    expect(naTela.last, 0);
    for (var i = 1; i < naTela.length; i++) {
      expect(naTela[i], lessThanOrEqualTo(naTela[i - 1]));
    }
    expect(impactos, isNotEmpty);
    expect(t.takeException(), isNull);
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

  testWidgets('troncos e aguapé: golpes, crescimento e voos para a meta', (
    t,
  ) async {
    final f = Fase(
      numero: 160,
      config: const ConfigLagoa(
        seed: 777,
        troncos: [Tronco(Pos(3, 3), 2), Tronco(Pos(4, 1)), Tronco(Pos(2, 5))],
        aguape: [Pos(7, 0), Pos(7, 6)],
      ),
      jogadas: 30,
      dificuldade: Dificuldade.normal,
      quebrarTroncos: true,
      limparAguape: true,
    );
    final voos = <Voo>[];
    final g = await _monta(t, f);
    g.aoVoo = voos.add;
    // Arrastar um tronco não gasta jogada nem trava a cena.
    await g.trocaDeTeste(const Pos(3, 3), const Pos(3, 4));
    expect(g.usadas, 0);
    expect(g.ocupado, isFalse);
    // Martelo direto no tronco de 2 camadas.
    unawaited(g.ferramentaDeTeste(Ferramenta.martelo, const Pos(3, 3)));
    await t.pump(_quadro);
    await _assenta(t, g);
    expect(g.lagoa.tronco[3][3], lessThan(2));
    for (var i = 0; i < 8 && !f.venceu(g.lagoa); i++) {
      final tr = g.lagoa.trocasValidas().first;
      unawaited(g.trocaDeTeste(tr.a, tr.b));
      await t.pump(_quadro);
      await _assenta(t, g);
      expect(g.ocupado, isFalse);
    }
    await _quadros(t, 30);
    final quebrados = 3 - g.lagoa.troncosRestantes;
    expect(
      voos.where((v) => v.tipo == TipoVoo.tronco).length,
      min(quebrados, 4),
    );
    for (var r = 0; r < Lagoa.h; r++) {
      for (var c = 0; c < Lagoa.w; c++) {
        expect(g.lagoa.cel[r][c] == null, g.lagoa.bloqueada(r, c));
      }
    }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
