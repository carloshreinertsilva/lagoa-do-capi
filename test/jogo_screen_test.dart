import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/game/cartao_fim.dart';
import 'package:capimatch/game/ganchos.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/screens/jogo_screen.dart';
import 'package:capimatch/services/progresso.dart';

Future<Progresso> _progresso([Map<String, Object> v = const {}]) async {
  SharedPreferences.setMockInitialValues(v);
  return Progresso.carrega();
}

/// O botão ou texto com este rótulo de acessibilidade.
Finder _rotulo(Pattern rotulo) => find.byWidgetPredicate(
  (w) =>
      w is Semantics &&
      w.properties.label != null &&
      rotulo.allMatches(w.properties.label!).isNotEmpty,
);

Future<void> _abre(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: tela));
  await t.pump();
}

/// Tira a tela da árvore para o jogo parar antes do fim do teste.
Future<void> _fecha(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump();
}

Widget _cartao({
  bool venceu = false,
  VoidCallback? video,
  VoidCallback? pacote,
  VoidCallback? proxima,
}) => MaterialApp(
  home: Scaffold(
    body: Stack(
      children: [
        CartaoFim(
          venceu: venceu,
          estrelas: 2,
          filhotes: 3,
          restantes: 4,
          rotuloSair: 'Mapa',
          aoSair: () {},
          aoTentar: () {},
          aoProxima: proxima,
          aoVideo: video,
          aoPacote: pacote,
        ),
      ],
    ),
  ),
);

void main() {
  setUp(() => idiomaAtual = 'pt');

  group('cartão de fim', () {
    testWidgets('vitória mostra estrelas, filhotes e Próxima', (t) async {
      await t.pumpWidget(_cartao(venceu: true, proxima: () {}));
      await t.pumpAndSettle();
      expect(find.text('Filhotes resgatados: 3'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(3));
      expect(_rotulo('Próxima fase'), findsOneWidget);
    });

    testWidgets('derrota sem ganchos só oferece tentar de novo', (t) async {
      await t.pumpWidget(_cartao());
      await t.pumpAndSettle();
      expect(_rotulo('Tentar de novo'), findsOneWidget);
      expect(find.textContaining('jogadas'), findsOneWidget);
      expect(find.textContaining('vídeo'), findsNothing);
      expect(find.textContaining('pacote'), findsNothing);
    });

    testWidgets('derrota com ganchos oferece vídeo e pacote', (t) async {
      await t.pumpWidget(_cartao(video: () {}, pacote: () {}));
      await t.pumpAndSettle();
      expect(_rotulo('Assistir vídeo: +3 jogadas'), findsOneWidget);
      expect(_rotulo('Usar pacote: +5 jogadas'), findsOneWidget);
    });

    for (final largura in [320.0, 375.0]) {
      testWidgets('cabe em $largura px com tudo ligado', (t) async {
        t.view.physicalSize = Size(largura, 568);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(_cartao(video: () {}, pacote: () {}));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  });

  group('tutorial', () {
    testWidgets('da primeira vez não dá para pular', (t) async {
      final p = await _progresso();
      await _abre(t, JogoScreen(numero: 1, progresso: p));
      expect(find.text('Passo 1 de 3'), findsOneWidget);
      expect(_rotulo('Pular tutorial'), findsNothing);
      await _fecha(t);
    });

    testWidgets('quando reaparece já pode ser pulado', (t) async {
      final p = await _progresso({'viu_tutorial_aberto_1': true});
      await _abre(t, JogoScreen(numero: 1, progresso: p));
      final pular = _rotulo('Pular tutorial');
      expect(pular, findsOneWidget);
      await t.tap(pular);
      await t.pump();
      expect(find.text('Passo 1 de 3'), findsNothing);
      expect(p.jaViu('tutorial_3'), isTrue);
      await _fecha(t);
    });

    testWidgets('o passo 3 fica na fase do primeiro filhote', (t) async {
      final p = await _progresso();
      await _abre(t, JogoScreen(numero: 3, progresso: p));
      expect(find.text('Passo 3 de 3'), findsOneWidget);
      await t.tap(_rotulo('Entendi'));
      await t.pump();
      expect(find.text('Passo 3 de 3'), findsNothing);
      expect(p.jaViu('tutorial_3'), isTrue);
      await _fecha(t);
    });
  });

  group('modos e ferramentas', () {
    testWidgets('a campanha mostra ferramentas e a barra', (t) async {
      final p = await _progresso({'viu_ferramentas': true, 'viu_barra': true});
      await _abre(t, JogoScreen(numero: 12, progresso: p));
      expect(_rotulo(RegExp('^Usar Martelo')), findsOneWidget);
      expect(_rotulo('Vitórias seguidas: 0 de 3'), findsOneWidget);
      await _fecha(t);
    });

    testWidgets('fase nova ganha uma ferramenta de cada, uma só vez', (
      t,
    ) async {
      final p = await _progresso();
      await _abre(t, JogoScreen(numero: 6, progresso: p));
      await _fecha(t);
      await _abre(t, JogoScreen(numero: 7, progresso: p));
      await _fecha(t);
      expect(p.jaViu('ferramentas_iniciais'), isTrue);
      expect(Ferramenta.values.map(p.ferramenta), [1, 1, 1]);
    });

    testWidgets('modo competitivo não tem ferramentas nem novidades', (
      t,
    ) async {
      final p = await _progresso();
      await _abre(
        t,
        JogoScreen(
          numero: 6,
          progresso: p,
          semente: 42,
          movimentos: 11,
          permiteFerramentas: false,
        ),
      );
      expect(_rotulo(RegExp('^Usar ')), findsNothing);
      expect(find.text('Novidade!'), findsNothing);
      expect(find.text('Vitórias seguidas'), findsNothing);
      expect(p.jaViu('ferramentas'), isFalse);
      expect(find.text('11'), findsOneWidget);
      await _fecha(t);
    });

    testWidgets('ganchos nulos são o padrão', (t) async {
      const g = Ganchos();
      expect(g.videoContinuar, isNull);
      expect(g.comprarContinuar, isNull);
      expect(g.aoSairDaFase, isNull);
    });
  });
}
