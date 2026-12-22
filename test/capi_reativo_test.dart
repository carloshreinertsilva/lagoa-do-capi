import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/core/rng.dart';
import 'package:capimatch/core/robo.dart';
import 'package:capimatch/game/capi_reacoes.dart';
import 'package:capimatch/game/lagoa_game.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/modos/desafio.dart';
import 'package:capimatch/screens/jogo/capi_reativo.dart';
import 'package:capimatch/screens/jogo_screen.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:capimatch/ui/kit.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<LagoaGame> _abre(
  WidgetTester t, {
  bool anima = true,
  int numero = 12,
  Fase? modo,
}) async {
  Kit.animacoesLigadas = anima;
  addTearDown(() => Kit.animacoesLigadas = false);
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({
    'viu_ferramentas': true,
    'viu_barra': true,
    'viu_lodo': true,
  });
  final p = await Progresso.carrega();
  await t.pumpWidget(
    MaterialApp(
      home: JogoScreen(
        numero: numero,
        progresso: p,
        faseDeModo: modo,
        permiteFerramentas: modo == null,
      ),
    ),
  );
  final jogo = t
      .widget<GameWidget<LagoaGame>>(find.byType(GameWidget<LagoaGame>))
      .game!;
  for (var i = 0; i < 80 && !jogo.isLoaded; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await t.pump(const Duration(milliseconds: 16));
  }
  expect(jogo.isLoaded, isTrue);
  await _espera(t, 2200);
  for (var i = 0; i < 100 && jogo.ocupado; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
  return jogo;
}

Future<void> _espera(WidgetTester t, int ms) async {
  for (var i = 0; i < ms; i += 16) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

/// Tira a tela da árvore; um Timer ou tique esquecido reprova o teste.
Future<void> _fecha(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump();
  expect(t.takeException(), isNull);
  expect(t.binding.transientCallbackCount, 0);
}

CapiReacoes _capi(WidgetTester t) =>
    t.widget<CapiReativo>(find.byType(CapiReativo)).reacoes;

Troca _invalida(Lagoa l) {
  for (var r = 0; r < Lagoa.h; r++) {
    for (var c = 0; c + 1 < Lagoa.w; c++) {
      final a = Pos(r, c), b = Pos(r, c + 1);
      if (l.cel[r][c] != null &&
          l.cel[r][c + 1] != null &&
          !l.podeTrocar(a, b)) {
        return Troca(a, b);
      }
    }
  }
  throw StateError('toda troca junta');
}

void main() {
  setUp(() => idiomaAtual = 'pt');

  testWidgets('os olhos seguem o dedo no tabuleiro sem refazer a tela', (
    t,
  ) async {
    await _abre(t);
    final capi = _capi(t);
    final area = t.getRect(find.byType(GameWidget<LagoaGame>));
    final widgetAntes = t.widget(find.byType(CapiReativo));
    // Na moldura do tabuleiro, para não trocar nenhuma fruta.
    final g = await t.startGesture(area.topRight + const Offset(-3, 3));
    await _espera(t, 400);
    expect(capi.pose.olharX, greaterThan(0.9));
    expect(capi.pose.olharY, lessThan(-0.9));
    await g.moveTo(area.topLeft + const Offset(3, 3));
    await _espera(t, 400);
    expect(capi.pose.olharX, lessThan(0));
    expect(
      identical(widgetAntes, t.widget(find.byType(CapiReativo))),
      isTrue,
      reason: 'mexer o dedo não pode reconstruir a tela',
    );
    await g.up();
    await _espera(t, 1800);
    expect(capi.pose.olharX, 0);
    await _fecha(t);
  });

  testWidgets('troca que não junta deixa confuso, nunca triste', (t) async {
    final jogo = await _abre(t);
    final x = _invalida(jogo.lagoa);
    final f = jogo.trocaDeTeste(x.a, x.b);
    await _espera(t, 200);
    expect(_capi(t).atual, ReacaoCapi.confuso);
    expect(_capi(t).pose.imagem, ImagemCapi.feliz);
    await _espera(t, 600);
    await f;
    expect(jogo.ocupado, isFalse, reason: 'a reação não segura a jogada');
    await _fecha(t);
  });

  testWidgets('jogada de verdade gera a reação do que aconteceu', (t) async {
    final jogo = await _abre(t);
    final vistas = <ReacaoCapi>{};
    final combos = <int>[];
    var surpresas = 0;
    final combo = jogo.aoCombo!, surpresa = jogo.aoSurpreender!;
    jogo.aoCombo = (n, elogio) {
      combos.add(n);
      combo(n, elogio);
    };
    jogo.aoSurpreender = () {
      surpresas++;
      surpresa();
    };
    final s = SorteioSeed(3);
    for (var k = 0; k < 4 && jogo.restantes > 0; k++) {
      final d = melhorJogada(jogo.lagoa, s, 3, fase: jogo.fase)!;
      jogo.trocaDeTeste(d.a, d.b);
      for (var i = 0; i < 700; i++) {
        await t.pump(const Duration(milliseconds: 16));
        if (_capi(t).atual case final a?) vistas.add(a);
        if (!jogo.ocupado) break;
      }
    }
    if (combos.contains(2) && surpresas == 0) {
      expect(vistas, contains(ReacaoCapi.balanco));
    }
    if (combos.contains(3)) expect(vistas, contains(ReacaoCapi.pulo));
    if (combos.any((n) => n > 3)) expect(vistas, contains(ReacaoCapi.festa));
    if (surpresas > 0) expect(vistas, contains(ReacaoCapi.espanto));
    expect(combos.isNotEmpty || surpresas > 0, isTrue);
    expect(vistas, isNot(contains(ReacaoCapi.derrota)));
    await _espera(t, 3000);
    await _fecha(t);
  });

  testWidgets('parado, olha para a jogada quando a dica aparece', (t) async {
    final jogo = await _abre(t);
    jogo.dicaParado = true;
    final capi = _capi(t);
    final mostra = jogo.aoDica!;
    Offset? onde;
    jogo.aoDica = (p) {
      onde = p;
      mostra(p);
    };
    for (var i = 0; i < 700 && onde == null; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(onde, isNotNull);
    await _espera(t, 2000);
    expect(capi.pose.olharY, lessThan(-0.2), reason: 'a lagoa fica no alto');
    await _fecha(t);
  });

  testWidgets('sai no meio da festa sem deixar nada pendente', (t) async {
    await _abre(t);
    _capi(t).combo(4);
    await _espera(t, 200);
    await _fecha(t);
  });

  testWidgets('o app fora de cena para o Capi', (t) async {
    await _abre(t);
    final capi = _capi(t)..combo(4);
    await _espera(t, 100);
    for (final e in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      t.binding.handleAppLifecycleStateChanged(e);
    }
    final antes = capi.pose.dy;
    await t.pump(const Duration(seconds: 3));
    expect(capi.atual, ReacaoCapi.festa);
    expect(capi.pose.dy, antes);
    for (final e in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(e);
    }
    await _espera(t, 1600);
    expect(capi.atual, isNot(ReacaoCapi.festa));
    await _fecha(t);
  });

  testWidgets('sem animação: a imagem troca e volta, sem tique', (t) async {
    await _abre(t, anima: false);
    final capi = _capi(t)..combo(4);
    expect(capi.pose.imagem, ImagemCapi.comemora);
    expect(capi.pose.dy, 0);
    await t.pump(const Duration(milliseconds: 1000));
    expect(capi.pose.imagem, ImagemCapi.comemora);
    await t.pump(const Duration(milliseconds: 400));
    expect(capi.pose.imagem, ImagemCapi.feliz);
    // E pode sair com a volta ainda marcada.
    capi.combo(4);
    await _fecha(t);
  });

  testWidgets('sozinho e sem animação não pede quadro nenhum', (t) async {
    Kit.animacoesLigadas = false;
    final c = CapiReacoes();
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CapiReativo(reacoes: c),
      ),
    );
    await t.pump();
    expect(t.binding.hasScheduledFrame, isFalse);
    expect(t.binding.transientCallbackCount, 0);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('no desafio reage, e sem meta nunca fica nervoso', (t) async {
    final jogo = await _abre(t, modo: Desafio.fase(DateTime(2026, 11, 9)));
    final capi = _capi(t);
    jogo.usadas = jogo.fase.jogadas - 3;
    final d = melhorJogada(jogo.lagoa, SorteioSeed(1), 1)!;
    jogo.trocaDeTeste(d.a, d.b);
    await _espera(t, 6000);
    expect(jogo.ocupado, isFalse);
    expect(capi.humor, HumorCapi.calmo);
    await _fecha(t);
  });

  testWidgets('últimas jogadas da fase: nervoso; acabou: triste', (t) async {
    final jogo = await _abre(t);
    final capi = _capi(t);
    jogo.usadas = jogo.fase.jogadas - 2;
    final s = SorteioSeed(1);
    Future<void> joga() async {
      final d = melhorJogada(jogo.lagoa, s, 1)!;
      jogo.trocaDeTeste(d.a, d.b);
      await _espera(t, 100);
      for (var i = 0; i < 700 && jogo.ocupado; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
    }

    await joga();
    expect(jogo.restantes, 1);
    expect(capi.humor, HumorCapi.nervoso);
    await joga();
    expect(capi.atual, ReacaoCapi.derrota);
    await _espera(t, 3000);
    await _fecha(t);
  });
}
