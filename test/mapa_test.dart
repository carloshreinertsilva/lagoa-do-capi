import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/screens/jogo_screen.dart';
import 'package:capimatch/screens/mapa_screen.dart';
import 'package:capimatch/screens/menu_screen.dart';
import 'package:capimatch/screens/rotas.dart';
import 'package:capimatch/services/ajustes.dart';
import 'package:capimatch/services/colecao.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:capimatch/ui/kit.dart';
import 'package:capimatch/ui/logo_capimatch.dart';
import 'package:capimatch/ui/pilha_capi.dart';
import 'package:capimatch/ui/trilha_mapa.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DadosApp _dados({int liberada = 5, Map<int, int> estrelas = const {}}) =>
    _dadosDe(liberada: liberada, estrelas: estrelas);

DadosApp _dadosDe({required int liberada, required Map<int, int> estrelas}) {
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

/// O nó da fase [n] (o finder por rótulo devolve o item inteiro da lista,
/// cujo centro nem sempre cai no nó).
Finder _no(int n) =>
    find.byWidgetPredicate((w) => w is NoFase && w.numero == n);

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

    testWidgets('desafio do dia vira ícone no mapa a partir da fase 10', (
      t,
    ) async {
      _tamanho(t, 375, 760);
      final sem = t.ensureSemantics();
      await t.pumpWidget(MaterialApp(home: MapaScreen(dados: _dados())));
      await t.pump();
      expect(find.bySemanticsLabel('Desafio do dia'), findsNothing);
      await t.pumpWidget(
        MaterialApp(
          home: MapaScreen(key: UniqueKey(), dados: _dados(liberada: 10)),
        ),
      );
      await t.pump();
      expect(find.bySemanticsLabel('Desafio do dia'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^\d+ estrelas$')), findsNothing);
      sem.dispose();
    });

    testWidgets('fase difícil ainda não vencida ganha o selo', (t) async {
      _tamanho(t, 375, 760);
      final sem = t.ensureSemantics();
      await t.pumpWidget(
        MaterialApp(
          home: MapaScreen(
            dados: _dados(
              liberada: 17,
              estrelas: {for (var i = 1; i < 17; i++) i: 2},
            ),
          ),
        ),
      );
      await t.pump();
      expect(t.takeException(), isNull);
      // A 17 é difícil e ainda não foi vencida.
      expect(find.byType(SeloDificil), findsWidgets);
      sem.dispose();
    });

    testWidgets('fase bloqueada não abre nada', (t) async {
      _tamanho(t, 375, 760);
      await t.pumpWidget(MaterialApp(home: MapaScreen(dados: _dados())));
      await t.pump();
      await t.tap(_no(6));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(JogoScreen), findsNothing);
      expect(find.text('Seu melhor'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('o balão "Jogar" não tapa o Capi nem as fases vizinhas', (
      t,
    ) async {
      final capi = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == assetCapiFeliz,
      );
      final erros = <String>[];
      for (final largura in [320.0, 375.0, 430.0]) {
        _tamanho(t, largura, 800);
        // O desenho do caminho se repete a cada 7 fases, com um leve desvio;
        // 70 fases passam por todas as posições e plaquinhas.
        for (var n = 1; n <= 70; n++) {
          await t.pumpWidget(
            MaterialApp(
              home: MapaScreen(
                key: UniqueKey(),
                dados: _dados(liberada: n),
              ),
            ),
          );
          await t.pump();
          await t.pump(const Duration(seconds: 2));
          final balao = t.getRect(find.byKey(const ValueKey('balao-jogar')));
          void confere(String nome, Finder f, double tolera) {
            for (final e in f.evaluate()) {
              final r = t.getRect(find.byWidget(e.widget)).deflate(tolera);
              if (r.overlaps(balao)) erros.add('$largura fase $n: $nome');
            }
          }

          confere('Capi', capi, 3);
          confere('fase seguinte', _no(n + 1), 0);
          confere('fase anterior', _no(n - 1), 0);
          confere('plaquinha', find.byType(PlacaTrecho), 0);
          if (balao.left < 0 || balao.right > largura) {
            erros.add('$largura fase $n: fora da tela');
          }
        }
      }
      expect(erros, isEmpty);
    });

    testWidgets('mostra a plaquinha do trecho', (t) async {
      _tamanho(t, 375, 760);
      await t.pumpWidget(
        MaterialApp(home: MapaScreen(dados: _dados(liberada: 1))),
      );
      await t.pump();
      expect(find.text('Fases 1–10'), findsOneWidget);
    });

    testWidgets('nó bloqueado mostra o número e o cadeadinho', (t) async {
      _tamanho(t, 375, 760);
      await t.pumpWidget(MaterialApp(home: MapaScreen(dados: _dados())));
      await t.pump();
      final no6 = _no(6);
      expect(no6, findsOneWidget);
      expect(find.descendant(of: no6, matching: find.text('6')), findsWidgets);
      expect(
        find.descendant(of: no6, matching: find.byType(SeloCadeado)),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.lock_rounded), findsWidgets);
    });

    testWidgets('cartão de pré-fase abre e "Jogar" inicia a partida', (
      t,
    ) async {
      _tamanho(t, 375, 760);
      final sem = t.ensureSemantics();
      await t.pumpWidget(
        MaterialApp(
          home: MapaScreen(dados: _dados(estrelas: {4: 2})),
        ),
      );
      await t.pump();
      // Nó vencido: cartão com o melhor resultado; Fechar volta ao mapa.
      expect(find.bySemanticsLabel('Fase 4, 2 de 3 estrelas'), findsOneWidget);
      await t.tap(_no(4));
      await t.pump();
      expect(find.text('Seu melhor'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Seu melhor: 2 de 3 estrelas'),
        findsOneWidget,
      );
      expect(find.byType(JogoScreen), findsNothing);
      await t.tap(find.bySemanticsLabel('Fechar'));
      await t.pump();
      expect(find.text('Seu melhor'), findsNothing);
      // O botão do rodapé abre o mesmo cartão, da fase atual.
      await t.tap(find.bySemanticsLabel('Jogar Fase 5'));
      await t.pump();
      expect(find.text('Seu melhor'), findsOneWidget);
      expect(find.byType(JogoScreen), findsNothing);
      await t.tap(find.bySemanticsLabel('Jogar'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(JogoScreen), findsOneWidget);
      expect(t.takeException(), isNull);
      sem.dispose();
    });

    testWidgets('balão "Jogar" sobre o Capi abre o cartão', (t) async {
      _tamanho(t, 375, 760);
      final sem = t.ensureSemantics();
      await t.pumpWidget(MaterialApp(home: MapaScreen(dados: _dados())));
      await t.pump();
      await t.tap(find.bySemanticsLabel('Jogar a fase 5'));
      await t.pump();
      expect(find.text('Seu melhor'), findsOneWidget);
      sem.dispose();
    });

    Future<Progresso> abreEVence(WidgetTester t, {int estrelas = 3}) async {
      final d = _dados(
        liberada: 15,
        estrelas: {for (var i = 1; i < 15; i++) i: 2},
      );
      await t.pumpWidget(MaterialApp(home: MapaScreen(dados: d)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 800));
      // Simula a partida: cobre o mapa, vence a fase 15 (que dá medalha de
      // prêmio) e volta.
      final nav = t.state<NavigatorState>(find.byType(Navigator));
      nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await d.progresso.venceu(15, estrelas);
      nav.pop();
      await t.pump();
      // A festa espera a rota de cima terminar de sair.
      await t.pump(const Duration(milliseconds: 500));
      return d.progresso;
    }

    testWidgets('comemoração de avanço termina sem timers pendentes', (
      t,
    ) async {
      Kit.animacoesLigadas = true;
      addTearDown(() => Kit.animacoesLigadas = false);
      _tamanho(t, 375, 760);
      final sem = t.ensureSemantics();
      await abreEVence(t);
      expect(find.bySemanticsLabel('Pular comemoração'), findsOneWidget);
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(t.takeException(), isNull);
      expect(find.bySemanticsLabel('Pular comemoração'), findsNothing);
      expect(
        t.getSemantics(find.bySemanticsLabel('Fase 16, 0 de 3 estrelas')),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: true),
      );
      expect(find.bySemanticsLabel('Fase 15, 3 de 3 estrelas'), findsOneWidget);
      sem.dispose();
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
      expect(t.takeException(), isNull);
    });

    testWidgets('toque pula a comemoração', (t) async {
      Kit.animacoesLigadas = true;
      addTearDown(() => Kit.animacoesLigadas = false);
      _tamanho(t, 375, 760);
      final sem = t.ensureSemantics();
      await abreEVence(t, estrelas: 1);
      await t.tap(find.bySemanticsLabel('Pular comemoração'));
      await t.pump();
      expect(find.bySemanticsLabel('Pular comemoração'), findsNothing);
      expect(t.takeException(), isNull);
      sem.dispose();
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('sem animações o avanço vai direto ao estado final', (t) async {
      _tamanho(t, 375, 760);
      final sem = t.ensureSemantics();
      await abreEVence(t);
      expect(find.bySemanticsLabel('Pular comemoração'), findsNothing);
      expect(
        t.getSemantics(find.bySemanticsLabel('Fase 16, 0 de 3 estrelas')),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: true),
      );
      sem.dispose();
    });

    for (final tela in ['mapa', 'menu']) {
      testWidgets('$tela cabe em 320 x 568 com o ambiente ativo', (t) async {
        Kit.animacoesLigadas = true;
        addTearDown(() => Kit.animacoesLigadas = false);
        _tamanho(t, 320, 568);
        final d = _dados(liberada: 12);
        await t.pumpWidget(
          MaterialApp(
            home: tela == 'mapa' ? MapaScreen(dados: d) : MenuScreen(dados: d),
          ),
        );
        // Passa por nuvens, libélulas, ondas e o pulo do peixe.
        for (var i = 0; i < 30; i++) {
          await t.pump(const Duration(milliseconds: 500));
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }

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
    testWidgets('320 x 568 sem estouro e sem os atalhos escondidos', (t) async {
      _tamanho(t, 320, 568);
      final sem = t.ensureSemantics();
      await t.pumpWidget(
        MaterialApp(home: MenuScreen(dados: _dados(liberada: 12))),
      );
      await t.pump();
      expect(t.takeException(), isNull);
      expect(find.bySemanticsLabel('Desafio do dia'), findsNothing);
      expect(find.bySemanticsLabel(RegExp(r'^Missões de hoje')), findsNothing);
      expect(find.bySemanticsLabel('Loja'), findsOneWidget);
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

    for (final (w, h) in [(320.0, 568.0), (390.0, 844.0)]) {
      testWidgets('Capi na boia cabe em ${w.toInt()}x${h.toInt()}', (t) async {
        _tamanho(t, w, h);
        final p = PreferenciasEmMemoria()
          ..setInt('liberada', 40)
          ..setInt('filhotes_total', 30);
        final progresso = Progresso(p);
        final colecao = Colecao(progresso, p);
        for (final chapeu in [
          null,
          ...Colecao.chapeus.where(colecao.liberado),
        ]) {
          await colecao.usa(chapeu);
          await t.pumpWidget(
            MaterialApp(
              home: MenuScreen(
                key: UniqueKey(),
                dados: DadosApp(
                  progresso: progresso,
                  ajustes: Ajustes(p),
                  colecao: colecao,
                ),
              ),
            ),
          );
          await t.pump();
          expect(t.takeException(), isNull);
          expect(find.byType(ImagemBicho), findsNWidgets(8));
          final boia = t.getRect(
            find.image(const AssetImage('assets/capi/boia.webp')),
          );
          // O respiro do Flutuar em repouso estica 2% na vertical.
          expect(boia.width / boia.height, closeTo(903 / 820, 0.03));
          expect(boia.left, greaterThanOrEqualTo(0));
          expect(boia.right, lessThanOrEqualTo(w));
          expect(
            boia.top,
            greaterThan(t.getRect(find.byType(LogoCapiMatch)).bottom),
          );
          expect(
            boia.bottom,
            lessThan(t.getRect(find.byType(BotaoCapi).first).top),
          );
        }
      });
    }

    testWidgets('com animações, o toque dá um quique e a boia fica', (t) async {
      Kit.animacoesLigadas = true;
      addTearDown(() => Kit.animacoesLigadas = false);
      _tamanho(t, 390, 844);
      await t.pumpWidget(MaterialApp(home: MenuScreen(dados: _dados())));
      await t.pump(const Duration(seconds: 1));
      final boia = find.image(const AssetImage('assets/capi/boia.webp'));
      final antes = t.getCenter(boia).dy;
      await t.tap(find.bySemanticsLabel(RegExp('^Capi com')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 275));
      expect(t.getCenter(boia).dy, lessThan(antes - 15));
      await t.pump(const Duration(seconds: 1));
      expect(boia, findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  });
}
