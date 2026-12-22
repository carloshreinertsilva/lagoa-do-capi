import 'dart:io';

import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/l10n/textos_telas.dart';
import 'package:capimatch/screens/abertura_screen.dart';
import 'package:capimatch/screens/ajustes_screen.dart';
import 'package:capimatch/screens/colecao_screen.dart';
import 'package:capimatch/screens/menu_screen.dart';
import 'package:capimatch/screens/rotas.dart';
import 'package:capimatch/services/ajustes.dart';
import 'package:capimatch/services/colecao.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:capimatch/ui/imagem_pilha.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

DadosApp _dados({int filhotes = 0, int liberada = 1, String? chapeu}) {
  final p = PreferenciasEmMemoria()
    ..setInt('filhotes_total', filhotes)
    ..setInt('liberada', liberada);
  if (chapeu != null) p.setString('chapeu_usado', chapeu);
  return _dadosDe(p);
}

DadosApp _dadosDe(SharedPreferences p) {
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

Future<void> _mostra(WidgetTester t, Widget tela) async {
  await t.pumpWidget(MaterialApp(home: tela));
  await t.pump(const Duration(milliseconds: 50));
}

void main() {
  tearDown(() => idiomaAtual = 'pt');

  group('menu', () {
    for (final largura in [320.0, 430.0]) {
      for (final altura in [480.0, 568.0, 932.0]) {
        for (final idioma in ['pt', 'en', 'es']) {
          testWidgets('cabe em $largura x $altura ($idioma)', (t) async {
            idiomaAtual = idioma;
            _tamanho(t, largura, altura);
            final d = _dados(filhotes: 24, liberada: 100, chapeu: 'straw');
            final sem = t.ensureSemantics();
            await _mostra(t, MenuScreen(dados: d));
            expect(t.takeException(), isNull);
            // Menu simples: Jogar, Ajustes e a lojinha no canto.
            for (final r in ['Loja', 'Ajustes']) {
              expect(find.bySemanticsLabel(tr(r)), findsOneWidget);
            }
            // O desafio vai para o mapa, o duelo para a vitória; missões e
            // guarda-roupa ficam desligados (lib/recursos.dart).
            for (final r in ['Desafio do dia', 'Duelo', 'Guarda-roupa']) {
              expect(find.bySemanticsLabel(tr(r)), findsNothing);
            }
            expect(find.bySemanticsLabel(RegExp(tr('Missões'))), findsNothing);
            expect(
              find.bySemanticsLabel(RegExp('^${tr('Jogar')} ')),
              findsOneWidget,
            );
            sem.dispose();
          });
        }
      }
    }

    testWidgets('Ajustes abre a tela de ajustes', (t) async {
      _tamanho(t, 375, 700);
      await _mostra(t, MenuScreen(dados: _dados()));
      await t.tap(find.text('Ajustes'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Idioma'), findsOneWidget);
    });

    testWidgets('mostra os outros jogos do Capi', (t) async {
      _tamanho(t, 390, 844);
      await _mostra(t, MenuScreen(dados: _dados()));
      expect(find.text('Mais jogos do Capi'), findsOneWidget);
      expect(find.text('CapiBlocks'), findsOneWidget);
    });
  });

  group('coleção', () {
    test('um bicho a cada 3 filhotes, até 8', () {
      expect(_dados(filhotes: 2).colecao.bichosGanhos, 0);
      expect(_dados(filhotes: 3).colecao.bichosGanhos, 1);
      expect(_dados(filhotes: 23).colecao.bichosGanhos, 7);
      expect(_dados(filhotes: 500).colecao.bichosGanhos, 8);
      expect(_dados(filhotes: 500).colecao.proximoBicho, isNull);
      expect(_dados(filhotes: 4).colecao.filhotesParaProximo, 2);
    });

    test('chapéu preso não pode ser usado e o salvo é validado', () async {
      final c = _dados().colecao;
      final palha = Colecao.chapeus.first;
      await c.usa(palha);
      expect(c.chapeuUsado, isNull);
      final d = _dados(liberada: 6, chapeu: 'straw');
      expect(d.colecao.chapeuUsado?.id, 'straw');
      await d.colecao.usa(null);
      expect(d.colecao.chapeuUsado, isNull);
    });

    testWidgets('gera PNG mesmo sem a arte dos bichos', (t) async {
      final png = await t.runAsync(
        () => geraImagemDaPilha(
          _dados(filhotes: 24, liberada: 6, chapeu: 'straw').colecao,
        ),
      );
      expect(png!.sublist(1, 4), 'PNG'.codeUnits);
      const saida = String.fromEnvironment('SAIDA_PNG');
      if (saida.isNotEmpty) File(saida).writeAsBytesSync(png);
    });

    test('todo nome de bicho e chapéu tem tradução', () {
      for (final c in Colecao.chapeus) {
        expect(textosTelas[c.nomePt]?['en'], isNotEmpty, reason: c.nomePt);
        expect(textosTelas[c.nomePt]?['es'], isNotEmpty, reason: c.nomePt);
      }
      expect(Colecao.bichos.length, 8);
      expect(Colecao.chapeus.length, lessThanOrEqualTo(10));
    });

    for (final largura in [320.0, 430.0]) {
      testWidgets('tela cabe em $largura', (t) async {
        _tamanho(t, largura, 640);
        await _mostra(t, ColecaoScreen(dados: _dados(filhotes: 12)));
        expect(t.takeException(), isNull);
      });
    }

    for (final idioma in ['pt', 'en', 'es']) {
      testWidgets('tela inteira cabe em 320 x 568 ($idioma)', (t) async {
        idiomaAtual = idioma;
        _tamanho(t, 320, 568);
        await _mostra(
          t,
          ColecaoScreen(dados: _dados(filhotes: 12, liberada: 7)),
        );
        expect(t.takeException(), isNull);
        // Rola até o fim do guarda-roupa: nenhum ladrilho estoura.
        await t.scrollUntilVisible(find.text(tr('Capacete Dourado')), 200);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('chapéu liberado é vestido ao tocar', (t) async {
      _tamanho(t, 430, 3000);
      final d = _dados(liberada: 7);
      await _mostra(t, ColecaoScreen(dados: d));
      await t.tap(find.text('Chapéu de Palha'));
      await t.pump();
      expect(d.colecao.chapeuUsado?.id, 'straw');
    });
  });

  group('ajustes', () {
    testWidgets('troca idioma e redesenha', (t) async {
      _tamanho(t, 320, 640);
      await _mostra(t, AjustesScreen(dados: _dados()));
      expect(find.text('Idioma'), findsOneWidget);
      await t.tap(find.text('English'));
      await t.pump();
      expect(idiomaAtual, 'en');
      expect(find.text('Language'), findsOneWidget);
    });

    testWidgets('apagar pede confirmação na própria tela', (t) async {
      _tamanho(t, 320, 1100);
      final p = PreferenciasEmMemoria()..setInt('liberada', 9);
      final d = _dadosDe(p);
      await _mostra(t, AjustesScreen(dados: d));
      await t.scrollUntilVisible(find.text('Apagar meus dados'), 100);
      await t.tap(find.text('Apagar meus dados'));
      await t.pump();
      expect(find.text('Apagar tudo'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      await t.tap(find.text('Cancelar'));
      await t.pump();
      expect(find.text('Apagar tudo'), findsNothing);
      expect(p.getInt('liberada'), 9);
    });

    testWidgets('interruptor de música liga e desliga e salva', (t) async {
      _tamanho(t, 320, 640);
      final p = PreferenciasEmMemoria();
      final d = _dadosDe(p);
      await _mostra(t, AjustesScreen(dados: d));
      expect(d.ajustes.musica, isTrue);
      await t.tap(find.text('Música'));
      await t.pump();
      expect(d.ajustes.musica, isFalse);
      expect(Ajustes.musicaAtiva, isFalse);
      expect(p.getBool('musica'), isFalse);
      await t.tap(find.text('Música'));
      await t.pump();
      expect(d.ajustes.musica, isTrue);
      expect(Ajustes.musicaAtiva, isTrue);
    });

    for (final idioma in ['pt', 'en', 'es']) {
      testWidgets('cabe em 320 x 568 ($idioma)', (t) async {
        idiomaAtual = idioma;
        _tamanho(t, 320, 568);
        await _mostra(t, AjustesScreen(dados: _dados()));
        expect(t.takeException(), isNull);
        await t.scrollUntilVisible(find.text(tr('Apagar meus dados')), 100);
        await t.tap(find.text(tr('Apagar meus dados')));
        await t.pump();
        await t.scrollUntilVisible(find.text(tr('Apagar tudo')), 100);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('lembrete e estatísticas vêm ligados e desligam', (t) async {
      _tamanho(t, 320, 900);
      final p = PreferenciasEmMemoria();
      final d = _dadosDe(p);
      await _mostra(t, AjustesScreen(dados: d));
      expect(d.ajustes.lembrete, isTrue);
      expect(d.ajustes.estatisticas, isTrue);
      await t.tap(find.text('Estatísticas de uso'));
      await t.pump();
      expect(p.getBool('estatisticas'), isFalse);
      await t.tap(find.text('Lembrete diário'));
      await t.pump();
      expect(p.getBool('lembrete'), isFalse);
    });

    testWidgets('restaurar compras fica inativo sem callback', (t) async {
      _tamanho(t, 320, 800);
      await _mostra(t, AjustesScreen(dados: _dados()));
      final sem = t.ensureSemantics();
      await t.pump();
      expect(
        t.getSemantics(find.bySemanticsLabel('Restaurar compras')),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      sem.dispose();
    });
  });

  group('abertura', () {
    testWidgets('segue para o menu em até 2,5 s', (t) async {
      _tamanho(t, 375, 700);
      final d = _dados();
      await t.pumpWidget(
        MaterialApp(home: AberturaScreen(carregar: () async => d)),
      );
      await t.pump(AberturaScreen.duracao);
      await t.pump();
      await t.pump(const Duration(milliseconds: 240));
      expect(find.byType(MenuScreen), findsOneWidget);
      expect(find.byType(AberturaScreen), findsNothing);
    });

    testWidgets('toque pula', (t) async {
      _tamanho(t, 375, 700);
      final d = _dados();
      await t.pumpWidget(
        MaterialApp(home: AberturaScreen(carregar: () async => d)),
      );
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.byType(AberturaScreen));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(MenuScreen), findsOneWidget);
    });

    testWidgets('respeita animações reduzidas', (t) async {
      _tamanho(t, 375, 700);
      final d = _dados();
      await t.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            disableAnimations: true,
            size: Size(375, 700),
          ),
          child: MaterialApp(home: AberturaScreen(carregar: () async => d)),
        ),
      );
      await t.pump(AberturaScreen.duracaoReduzida);
      await t.pump();
      await t.pump();
      expect(find.byType(MenuScreen), findsOneWidget);
    });
  });
}
