import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/screens/jogo_screen.dart';
import 'package:capimatch/screens/mapa_screen.dart';
import 'package:capimatch/screens/menu_screen.dart';
import 'package:capimatch/screens/rotas.dart';
import 'package:capimatch/services/ajustes.dart';
import 'package:capimatch/services/colecao.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DadosApp _dados({int liberada = 5, Map<int, int> estrelas = const {}}) {
  final p = PreferenciasEmMemoria()..setInt('liberada', liberada);
  for (final e in estrelas.entries) {
    p.setInt('estrelas_${e.key}', e.value);
  }
  final progresso = Progresso(p);
  return DadosApp(
    progresso: progresso,
    ajustes: Ajustes(p),
    colecao: Colecao(progresso, p),
  );
}

void _tamanho(WidgetTester t, double w, double h) {
  t.view.physicalSize = Size(w, h);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

void main() {
  setUp(() => idiomaAtual = 'pt');
  tearDown(() => idiomaAtual = 'pt');

  group('mapa', () {
    testWidgets('nó vencido, atual e bloqueado com os rótulos certos', (
      t,
    ) async {
      _tamanho(t, 375, 760);
      final sem = t.ensureSemantics();
      await t.pumpWidget(
        MaterialApp(
          home: MapaScreen(dados: _dados(estrelas: {3: 2, 4: 3})),
        ),
      );
      await t.pump();
      expect(t.takeException(), isNull);
      expect(
        t.getSemantics(find.bySemanticsLabel('Fase 4, 3 de 3 estrelas')),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: true),
      );
      expect(
        t.getSemantics(find.bySemanticsLabel('Fase 5, 0 de 3 estrelas')),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: true),
      );
      expect(
        t.getSemantics(find.bySemanticsLabel('Fase 6, bloqueada')),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      expect(find.bySemanticsLabel('Jogar Fase 5'), findsOneWidget);
      sem.dispose();
    });

    testWidgets('fase bloqueada não abre nada', (t) async {
      _tamanho(t, 375, 760);
      await t.pumpWidget(MaterialApp(home: MapaScreen(dados: _dados())));
      await t.pump();
      await t.tap(find.bySemanticsLabel('Fase 6, bloqueada'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(JogoScreen), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('mostra a plaquinha do trecho', (t) async {
      _tamanho(t, 375, 760);
      await t.pumpWidget(
        MaterialApp(home: MapaScreen(dados: _dados(liberada: 1))),
      );
      await t.pump();
      expect(find.text('Fases 1–10'), findsOneWidget);
    });

    for (final largura in [320.0, 430.0]) {
      for (final idioma in ['pt', 'en', 'es']) {
        testWidgets('cabe em $largura x 568 ($idioma)', (t) async {
          idiomaAtual = idioma;
          _tamanho(t, largura, 568);
          await t.pumpWidget(
            MaterialApp(home: MapaScreen(dados: _dados(liberada: 40))),
          );
          await t.pump();
          expect(t.takeException(), isNull);
        });
      }
    }
  });

  group('menu', () {
    testWidgets('320 x 568 sem estouro, com selos e ficha de missões', (
      t,
    ) async {
      _tamanho(t, 320, 568);
      final sem = t.ensureSemantics();
      await t.pumpWidget(
        MaterialApp(home: MenuScreen(dados: _dados(liberada: 12))),
      );
      await t.pump();
      expect(t.takeException(), isNull);
      // Desafio ainda não jogado hoje: ladrilho com selo de novidade.
      expect(
        t.getSemantics(find.bySemanticsLabel('Desafio do dia')),
        isSemantics(isButton: true, hint: 'Tem novidade'),
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Missões de hoje: 0 de 3')),
        findsOneWidget,
      );
      sem.dispose();
    });

    testWidgets('tocar no Capi não quebra nada', (t) async {
      _tamanho(t, 375, 700);
      await t.pumpWidget(MaterialApp(home: MenuScreen(dados: _dados())));
      await t.pump();
      await t.tap(find.bySemanticsLabel(RegExp('^Capi com')));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 600));
      expect(t.takeException(), isNull);
    });
  });
}
