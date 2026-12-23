import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/lagoa.dart' hide Entrada;
import 'package:capimatch/modos/desafio.dart';
import 'package:capimatch/ui/kit.dart';
import 'package:capimatch/game/cartao_fim.dart';
import 'package:capimatch/game/ganchos.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/screens/jogo/hud_jogo.dart';
import 'package:capimatch/screens/jogo_screen.dart';
import 'package:capimatch/ofertas/motor_ofertas.dart';
import 'package:capimatch/ui/painel_oferta.dart';
import 'package:capimatch/ui/palette.dart';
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

Finder _estrelas({required bool acesa}) =>
    find.byWidgetPredicate((w) => w is EstrelaCapi && w.acesa == acesa);

Widget _cartao({
  bool venceu = false,
  VoidCallback? video,
  VoidCallback? pacote,
  VoidCallback? proxima,
  int? pontos,
  List<Falta> faltas = const [],
  int? barra,
  bool quase = false,
  String? chamada,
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
          pontos: pontos,
          faltas: faltas,
          barra: barra,
          quase: quase,
          chamada: chamada,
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
      expect(find.text('Jogadas restantes: 4'), findsOneWidget);
      // Duas estrelas acesas e uma apagada, já no estado final.
      expect(_estrelas(acesa: true), findsNWidgets(2));
      expect(_estrelas(acesa: false), findsOneWidget);
      expect(_rotulo('2 de 3 estrelas'), findsOneWidget);
      expect(find.text('Fase vencida!'), findsOneWidget);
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
      expect(_rotulo('Assistir vídeo: +2 jogadas'), findsOneWidget);
      expect(_rotulo('Usar pacote: +5 jogadas'), findsOneWidget);
    });

    testWidgets(
      'com oferta, a compra é grande e "Não, obrigado" fica à vista',
      (t) async {
        var recusou = false;
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  CartaoFim(
                    venceu: false,
                    estrelas: 0,
                    filhotes: 0,
                    restantes: 0,
                    rotuloSair: 'Mapa',
                    aoSair: () {},
                    aoTentar: () {},
                    chamada: 'Faltou só 1 filhote!',
                    oferta: PainelOferta(
                      oferta: const Oferta(
                        'derrota',
                        Opcao.comprarJogadas,
                        Opcao.videoJogadas,
                      ),
                      preco: (o) =>
                          o == Opcao.comprarJogadas ? r'R$ 1,90' : null,
                      aoEscolher: (_) {},
                      aoRecusar: () => recusou = true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Faltou só 1 filhote!'), findsOneWidget);
        expect(find.byType(BotaoCompra), findsOneWidget);
        expect(find.text(r'R$ 1,90'), findsOneWidget);
        expect(find.text('+2 jogadas com vídeo'), findsOneWidget);
        // Enquanto a oferta está na tela, tentar de novo e sair esperam.
        expect(_rotulo('Tentar de novo'), findsNothing);
        final compra = t.getSize(find.byType(BotaoCompra));
        final nao = t.getSize(find.byType(BotaoNaoObrigado));
        expect(compra.height, greaterThan(nao.height));
        await t.tap(find.text('Não, obrigado'));
        expect(recusou, isTrue);
      },
    );

    testWidgets('vitória com duelo mostra "Desafiar um amigo"', (t) async {
      var desafiou = false;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                CartaoFim(
                  venceu: true,
                  estrelas: 3,
                  filhotes: 0,
                  restantes: 2,
                  rotuloSair: 'Mapa',
                  aoSair: () {},
                  aoDesafiar: () => desafiou = true,
                ),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Desafiar um amigo'));
      expect(desafiou, isTrue);
    });

    testWidgets('perto da meta: Quase! e a frase grande, sem repetir a linha', (
      t,
    ) async {
      await t.pumpWidget(
        _cartao(
          quase: true,
          chamada: 'Faltou só 1 filhote!',
          faltas: const [Falta('Faltou 1 filhote')],
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Quase!'), findsOneWidget);
      expect(find.text('Faltou só 1 filhote!'), findsOneWidget);
      expect(find.text('Faltou 1 filhote'), findsNothing);
    });

    testWidgets('com vitórias seguidas e como continuar, avisa a perda', (
      t,
    ) async {
      await t.pumpWidget(_cartao(barra: 2, video: () {}));
      await t.pumpAndSettle();
      expect(
        find.text('Se desistir, você perde as vitórias seguidas'),
        findsOneWidget,
      );
      expect(find.text('Vitórias seguidas'), findsNothing);
      // Sem como continuar, não há o que perder ao desistir: sem aviso.
      await t.pumpWidget(_cartao(barra: 2));
      await t.pumpAndSettle();
      expect(
        find.text('Se desistir, você perde as vitórias seguidas'),
        findsNothing,
      );
    });

    testWidgets('a pontuação aparece no total e a derrota diz o que faltou', (
      t,
    ) async {
      await t.pumpWidget(
        _cartao(pontos: 1250, faltas: const [Falta('Faltaram 2 filhotes')]),
      );
      await t.pumpAndSettle();
      expect(find.text('1.250'), findsOneWidget);
      expect(find.text('Faltaram 2 filhotes'), findsOneWidget);
      expect(find.text('Não foi dessa vez!'), findsOneWidget);
      expect(_estrelas(acesa: true), findsNothing);
    });

    testWidgets('com animações as estrelas entram uma a uma', (t) async {
      Kit.animacoesLigadas = true;
      addTearDown(() => Kit.animacoesLigadas = false);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                CartaoFim(
                  venceu: true,
                  estrelas: 3,
                  filhotes: 0,
                  restantes: 2,
                  pontos: 900,
                  premio: Ferramenta.pa,
                  rotuloSair: 'Mapa',
                  aoSair: () {},
                  aoProxima: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 100));
      expect(_estrelas(acesa: true), findsNothing);
      await t.pump(const Duration(milliseconds: 700));
      expect(_estrelas(acesa: true), findsWidgets);
      await t.pump(const Duration(seconds: 4));
      expect(_estrelas(acesa: true), findsNWidgets(3));
      expect(find.text('900'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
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

  group('o que faltou', () {
    test('cada tipo de meta diz quanto faltou', () {
      String falta(int n) {
        final f = Fases.numero(n);
        return faltasDaFase(f, Lagoa.nova(f.config)).map((x) => x.texto).join();
      }

      expect(falta(1), matches(RegExp(r'^Faltaram [\d.]+ pontos$')));
      expect(falta(3), contains('filhote'));
      expect(falta(5), startsWith('Falta'));
      expect(falta(8), contains('de lodo'));
    });

    test('meta cumprida não aparece', () {
      final f = Fases.numero(1);
      final l = Lagoa.nova(f.config)..pontos = f.metaPontos!;
      expect(faltasDaFase(f, l), isEmpty);
    });
  });

  group('placar', () {
    testWidgets('fase de pontos tem a barra com a meta', (t) async {
      final p = await _progresso({
        'viu_tutorial_1': true,
        'viu_tutorial_2': true,
      });
      await _abre(t, JogoScreen(numero: 1, progresso: p));
      final meta = milhar(Fases.numero(1).metaPontos!);
      expect(_rotulo('Pontos: 0 de $meta'), findsOneWidget);
      expect(find.text('0 / $meta'), findsOneWidget);
      expect(_rotulo(RegExp('^Filhotes: ')), findsNothing);
      expect(
        _rotulo('Jogadas restantes: ${Fases.numero(1).jogadas}'),
        findsOneWidget,
      );
      await _fecha(t);
    });

    testWidgets('fase de filhotes mostra a ficha dos filhotes', (t) async {
      final p = await _progresso({'viu_tutorial_3': true});
      await _abre(t, JogoScreen(numero: 3, progresso: p));
      final m = Fases.numero(3).metaFilhotes!;
      expect(_rotulo('Filhotes: 0 de $m'), findsOneWidget);
      expect(find.text('0 / $m'), findsOneWidget);
      expect(_rotulo(RegExp(r'^Pontos: \d+$')), findsOneWidget);
      await _fecha(t);
    });

    testWidgets('fase de coleta mostra quantas frutas faltam', (t) async {
      final p = await _progresso({'viu_coleta': true});
      await _abre(t, JogoScreen(numero: 5, progresso: p));
      final f = Fases.numero(5);
      expect(
        _rotulo(RegExp('^Coletar .*: faltam ${f.coletarQtd}\$')),
        findsOneWidget,
      );
      await _fecha(t);
    });

    testWidgets('fase de lodo mostra as casas restantes', (t) async {
      final p = await _progresso({'viu_lodo': true});
      await _abre(t, JogoScreen(numero: 8, progresso: p));
      final n = Fases.numero(8).config.lodo.length;
      expect(_rotulo('Lodo restante: $n'), findsOneWidget);
      await _fecha(t);
    });

    testWidgets('fase livre mostra só os pontos e o objetivo no balão', (
      t,
    ) async {
      final p = await _progresso();
      await _abre(
        t,
        JogoScreen(
          numero: 1,
          progresso: p,
          faseDeModo: Desafio.fase(DateTime(2026, 11, 9)),
          permiteFerramentas: false,
        ),
      );
      expect(_rotulo('Pontos: 0'), findsOneWidget);
      expect(_rotulo(RegExp('^Pontos: .* de ')), findsNothing);
      expect(find.text('Faça o máximo de pontos'), findsOneWidget);
      expect(find.byType(BalaoFala), findsOneWidget);
      await _fecha(t);
    });

    testWidgets('com animações desligadas não há cartão de abertura', (
      t,
    ) async {
      final p = await _progresso({'viu_tutorial_3': true});
      await _abre(t, JogoScreen(numero: 3, progresso: p));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(CartaoAbertura), findsNothing);
      expect(Kit.animacoesLigadas, isFalse);
      await _fecha(t);
    });
  });

  testWidgets('com animações o cartão de abertura entra e sai sozinho', (
    t,
  ) async {
    Kit.animacoesLigadas = true;
    addTearDown(() => Kit.animacoesLigadas = false);
    final p = await _progresso({'viu_tutorial_3': true});
    await _abre(t, JogoScreen(numero: 3, progresso: p));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(CartaoAbertura), findsOneWidget);
    await t.pump(const Duration(milliseconds: 2200));
    await t.pump();
    expect(find.byType(CartaoAbertura), findsNothing);
    expect(t.takeException(), isNull);
    await _fecha(t);
  });

  group('telas pequenas', () {
    for (final (n, extra) in [
      (1, <String, Object>{}),
      (12, <String, Object>{'viu_ferramentas': true, 'viu_barra': true}),
      (13, <String, Object>{'viu_lodo2': true}),
    ]) {
      testWidgets('fase $n cabe em 320x568', (t) async {
        final p = await _progresso(extra);
        t.view.physicalSize = const Size(320, 568);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            home: JogoScreen(numero: n, progresso: p),
          ),
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 50));
        expect(t.takeException(), isNull);
        await _fecha(t);
      });
    }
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
