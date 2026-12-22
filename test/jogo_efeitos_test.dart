import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:capimatch/game/elogios.dart';
import 'package:capimatch/l10n/textos.dart';
import 'package:capimatch/core/fases.dart';
import 'package:capimatch/game/lagoa_game.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/screens/jogo/efeitos_tela.dart';
import 'package:capimatch/screens/jogo_screen.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:capimatch/ui/kit.dart';

Future<Progresso> _progresso([Map<String, Object> v = const {}]) async {
  SharedPreferences.setMockInitialValues(v);
  return Progresso.carrega();
}

Finder _rotulo(Pattern rotulo) => find.byWidgetPredicate(
  (w) =>
      w is Semantics &&
      w.properties.label != null &&
      rotulo.allMatches(w.properties.label!).isNotEmpty,
);

/// O rótulo de acessibilidade que casa com [re] (o primeiro).
String _texto(RegExp re) {
  final w =
      find
              .byWidgetPredicate(
                (w) =>
                    w is Semantics &&
                    w.properties.label != null &&
                    re.hasMatch(w.properties.label!),
              )
              .evaluate()
              .first
              .widget
          as Semantics;
  return w.properties.label!;
}

/// Abre a fase com as animações ligadas e espera a cena carregar.
Future<LagoaGame> _abre(
  WidgetTester t,
  int numero, {
  Map<String, Object> extra = const {},
  Size tela = const Size(390, 844),
}) async {
  Kit.animacoesLigadas = true;
  addTearDown(() => Kit.animacoesLigadas = false);
  PlacarVivo.esquece();
  t.view.physicalSize = tela;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final p = await _progresso(extra);
  await t.pumpWidget(
    MaterialApp(
      home: JogoScreen(numero: numero, progresso: p),
    ),
  );
  final jogo = t
      .widget<GameWidget<LagoaGame>>(find.byType(GameWidget<LagoaGame>))
      .game!;
  for (var i = 0; i < 50 && !jogo.isLoaded; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await t.pump(const Duration(milliseconds: 16));
  }
  expect(jogo.isLoaded, isTrue);
  // Deixa o cartão de abertura e a entrada das frutas irem embora.
  await t.pump(const Duration(milliseconds: 2000));
  for (var i = 0; i < 100 && jogo.ocupado; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
  expect(jogo.ocupado, isFalse);
  await t.pump();
  return jogo;
}

Future<void> _fecha(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump();
}

final _coleta = RegExp(r'^Coletar .*: faltam (\d+)$');

int _faltam() => int.parse(_coleta.firstMatch(_texto(_coleta))![1]!);

void main() {
  setUp(() => idiomaAtual = 'pt');

  testWidgets('o número da ficha só avança quando a fruta chega', (t) async {
    final jogo = await _abre(t, 5, extra: {'viu_coleta': true});
    final tipo = jogo.fase.coletarTipo!;
    final antes = _faltam();
    jogo.aoVoo!(Voo(TipoVoo.fruta, const Offset(120, 200), fruta: tipo));
    jogo.lagoa.coletadas[tipo] += 1;
    jogo.aoMudar();
    await t.pump();
    expect(_faltam(), antes, reason: 'a fruta ainda está voando');
    await t.pump(const Duration(milliseconds: 250));
    expect(_faltam(), antes);
    await t.pump(CamadaVooState.duracao);
    await t.pump();
    expect(_faltam(), antes - 1);
    expect(t.takeException(), isNull);
    await _fecha(t);
  });

  testWidgets('sem voo o número acompanha o valor real na hora', (t) async {
    final jogo = await _abre(t, 5, extra: {'viu_coleta': true});
    final tipo = jogo.fase.coletarTipo!;
    final antes = _faltam();
    jogo.lagoa.coletadas[tipo] += 2;
    jogo.aoMudar();
    await t.pump();
    expect(_faltam(), antes - 2);
    await _fecha(t);
  });

  testWidgets('voo perdido não trava o placar no fim da partida', (t) async {
    final jogo = await _abre(t, 5, extra: {'viu_coleta': true});
    final tipo = jogo.fase.coletarTipo!;
    final antes = _faltam();
    jogo.aoVoo!(Voo(TipoVoo.fruta, const Offset(120, 200), fruta: tipo));
    jogo.lagoa.coletadas[tipo] += 3;
    jogo.aoMudar();
    await t.pump();
    expect(_faltam(), antes);
    // Só um voo chegou para três frutas: o resto alcança o real.
    await t.pump(CamadaVooState.duracao);
    await t.pump();
    expect(_faltam(), antes - 3);
    await _fecha(t);
  });

  testWidgets('golpes fortes não lançam nem deixam nada pendente', (t) async {
    final jogo = await _abre(
      t,
      1,
      extra: {'viu_tutorial_1': true, 'viu_tutorial_2': true},
    );
    for (final f in [0.2, 0.5, 0.95, 3.0]) {
      jogo.aoImpacto!(f);
      await t.pump(const Duration(milliseconds: 60));
    }
    await t.pump(const Duration(milliseconds: 400));
    expect(t.takeException(), isNull);
    await _fecha(t);
  });

  testWidgets('combo grande faz o Capi elogiar', (t) async {
    final jogo = await _abre(
      t,
      1,
      extra: {'viu_tutorial_1': true, 'viu_tutorial_2': true},
    );
    jogo.aoCombo!(4, 'Incrível!');
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Incrível!'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1600));
    expect(find.text('Incrível!'), findsNothing);
    await _fecha(t);
  });

  testWidgets('todo elogio cabe no balão numa tela estreita', (t) async {
    final jogo = await _abre(
      t,
      1,
      extra: {'viu_tutorial_1': true, 'viu_tutorial_2': true},
    );
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pump();
    for (final p in Elogios.palavras.values.expand((l) => l)) {
      for (final s in [p, Textos.mapa[p]!['en']!, Textos.mapa[p]!['es']!]) {
        jogo.aoCombo!(4, s);
        await t.pump(const Duration(milliseconds: 100));
        expect(find.text(s), findsOneWidget);
        final r = t.getRect(find.text(s));
        expect(r.left >= 0 && r.right <= 320, isTrue, reason: '$s: $r');
        expect(t.takeException(), isNull, reason: s);
      }
    }
    await t.pump(const Duration(milliseconds: 1600));
    await _fecha(t);
  });

  testWidgets('o medalhão mostra as jogadas da tela', (t) async {
    final jogo = await _abre(
      t,
      1,
      extra: {'viu_tutorial_1': true, 'viu_tutorial_2': true},
    );
    jogo.usadas = 3;
    jogo.aoMudar();
    await t.pump();
    expect(
      _rotulo('Jogadas restantes: ${jogo.restantesNaTela}'),
      findsOneWidget,
    );
    expect(jogo.restantesNaTela, Fases.numero(1).jogadas - 3);
    await _fecha(t);
  });

  testWidgets('na derrota as metas tremem antes do cartão', (t) async {
    final jogo = await _abre(t, 5, extra: {'viu_coleta': true});
    jogo.aoFim(false);
    await t.pump();
    expect(find.text('Não foi dessa vez!'), findsNothing);
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Não foi dessa vez!'), findsOneWidget);
    await _fecha(t);
  });

  testWidgets('na vitória os selos estalam e o cartão sobe logo', (t) async {
    final jogo = await _abre(t, 5, extra: {'viu_coleta': true});
    jogo.lagoa.coletadas[jogo.fase.coletarTipo!] += 99;
    jogo.aoMudar();
    jogo.aoFim(true);
    await t.pump();
    expect(find.text('Fase vencida!'), findsNothing);
    await t.pump(const Duration(milliseconds: 410));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Fase vencida!'), findsOneWidget);
    await _fecha(t);
  });

  testWidgets('cabe em 320x568 com voos no ar', (t) async {
    final jogo = await _abre(
      t,
      13,
      extra: {'viu_lodo2': true},
      tela: const Size(320, 568),
    );
    for (var i = 0; i < 30; i++) {
      jogo.aoVoo!(
        Voo(
          i.isEven ? TipoVoo.lodo : TipoVoo.pontos,
          Offset(20.0 + i * 8, 150),
          valor: 10,
        ),
      );
    }
    jogo.aoVoo!(const Voo(TipoVoo.filhote, Offset(100, 100)));
    jogo.aoImpacto!(1);
    jogo.aoCombo!(6, 'Que cascata!');
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 80));
    }
    expect(t.takeException(), isNull);
    await _fecha(t);
  });
}
