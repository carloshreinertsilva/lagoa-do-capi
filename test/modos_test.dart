import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/core/missoes.dart' show indiceDia;
import 'package:capimatch/game/ganchos.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/modos/comum.dart';
import 'package:capimatch/modos/desafio.dart';
import 'package:capimatch/modos/duelo.dart';
import 'package:capimatch/modos/imagem_resultado.dart';
import 'package:capimatch/screens/colecao_screen.dart';
import 'package:capimatch/screens/jogo_screen.dart';
import 'package:capimatch/screens/menu_screen.dart';
import 'package:capimatch/screens/rotas.dart';
import 'package:capimatch/services/ajustes.dart';
import 'package:capimatch/services/colecao.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DadosApp _dados({Stream<DueloConvite> Function()? convites}) {
  final p = PreferenciasEmMemoria();
  final progresso = Progresso(p);
  return DadosApp(
    progresso: progresso,
    ajustes: Ajustes(p),
    colecao: Colecao(progresso, p),
    convites: convites,
  );
}

Future<void> _mostra(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: tela));
  await t.pump(const Duration(milliseconds: 50));
}

/// Passa a transição da tela sem esperar o jogo, que nunca assenta.
Future<void> _transicao(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump();
}

JogoScreen _partida(WidgetTester t) =>
    t.widget<JogoScreen>(find.byType(JogoScreen));

void main() {
  setUp(() => idiomaAtual = 'pt');

  final hoje = DateTime(2026, 11, 9, 15, 30);

  group('desafio do dia', () {
    test('a semente só depende da data', () {
      expect(
        Desafio.semente(DateTime(2026, 11, 9, 0, 1)),
        Desafio.semente(DateTime(2026, 11, 9, 23, 59)),
      );
      expect(
        Desafio.semente(DateTime(2026, 11, 9)),
        isNot(Desafio.semente(DateTime(2026, 11, 10))),
      );
      // Fixa o valor: mudar a fórmula troca o tabuleiro de todo mundo.
      expect(Desafio.semente(DateTime(2026, 11, 9)), 297635346);
    });

    test('a fase não tem meta e dura todas as jogadas', () {
      final f = Desafio.fase(hoje);
      final l = Lagoa.nova(f.config);
      expect(f.jogadas, jogadasDeModo);
      expect(f.venceu(l), isFalse);
      expect(f.config.filhotes, isEmpty);
      expect(f.config.lodo, isEmpty);
      expect(f.variante(semente: 7).livre, isTrue);
      expect(Fases.numero(1).livre, isFalse);
    });

    testWidgets('uma tentativa por dia e o fim diz para voltar amanhã', (
      t,
    ) async {
      final d = _dados();
      await _mostra(t, DesafioScreen(dados: d, relogio: () => hoje));
      await t.tap(find.text('Começar desafio'));
      await t.pump();
      await _transicao(t);
      final jogo = _partida(t);
      expect(jogo.permiteFerramentas, isFalse);
      expect(identical(jogo.ganchos, const Ganchos()), isTrue);
      expect(find.textContaining('máximo de pontos'), findsOneWidget);

      // A tentativa já foi gasta com a partida aberta.
      expect(d.progresso.pontosDesafio(indiceDia(hoje)), 0);

      jogo.aoPontos!(800);
      jogo.aoTerminar!(false, 1234, 0);
      await _transicao(t);
      expect(find.text('Volte amanhã para um novo desafio!'), findsOneWidget);
      expect(find.text('1.234'), findsOneWidget);
      expect(find.text('Começar desafio'), findsNothing);
      expect(d.progresso.recordeDesafio, 1234);
    });

    testWidgets('no dia seguinte há nova tentativa', (t) async {
      final d = _dados();
      await d.progresso.registraDesafio(indiceDia(hoje), 500);
      final amanha = hoje.add(const Duration(days: 1));
      await _mostra(t, DesafioScreen(dados: d, relogio: () => amanha));
      expect(find.text('Começar desafio'), findsOneWidget);
      expect(find.text('Seu recorde: 500'), findsOneWidget);
    });

    testWidgets('sair no meio pede confirmação e guarda os pontos', (t) async {
      final d = _dados();
      await _mostra(t, DesafioScreen(dados: d, relogio: () => hoje));
      await t.tap(find.text('Começar desafio'));
      await t.pump();
      await _transicao(t);
      _partida(t).aoPontos!(321);
      await t.tap(find.byIcon(Icons.arrow_back_rounded).last);
      await t.pump();
      expect(find.text('Sair do desafio?'), findsOneWidget);
      await t.tap(find.text('Sair'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(find.byType(JogoScreen), findsNothing);
      expect(find.text('321'), findsOneWidget);
    });

    testWidgets('gera a imagem do resultado', (t) async {
      final png = await t.runAsync(
        () => geraImagemDoDesafio(pontos: 4321, data: '09/11/2026'),
      );
      expect(png!.sublist(1, 4), 'PNG'.codeUnits);
    });
  });

  group('duelo', () {
    test('o link leva semente e pontos', () {
      const c = DueloConvite(semente: 123, pontos: 4567);
      expect(
        c.link.toString(),
        'https://capimatch.vercel.app/duelo?s=123&p=4567',
      );
      final lido = DueloConvite.ler(c.link)!;
      expect(lido.semente, 123);
      expect(lido.pontos, 4567);
    });

    test('link quebrado não vira duelo', () {
      for (final u in [
        'https://capimatch.vercel.app/',
        'https://capimatch.vercel.app/duelo',
        'https://capimatch.vercel.app/duelo?s=1',
        'https://capimatch.vercel.app/duelo?s=x&p=10',
        'https://capimatch.vercel.app/duelo?s=-1&p=10',
        'https://capimatch.vercel.app/duelo?s=1&p=-5',
        'https://capimatch.vercel.app/duelo?s=99999999999&p=10',
        'https://capimatch.vercel.app/outra?s=1&p=10',
      ]) {
        expect(DueloConvite.ler(Uri.parse(u)), isNull, reason: u);
      }
      expect(
        DueloConvite.ler(Uri.parse('https://x.dev/duelo/?s=1&p=2')),
        isNotNull,
      );
    });

    test('quem fez mais pontos vence', () {
      expect(placarDoDuelo(10, 5), 1);
      expect(placarDoDuelo(5, 10), -1);
      expect(placarDoDuelo(5, 5), 0);
    });

    testWidgets('quem recebe joga o mesmo tabuleiro e vê quem venceu', (
      t,
    ) async {
      await _mostra(
        t,
        DueloScreen(
          dados: _dados(),
          convite: const DueloConvite(semente: 777, pontos: 1000),
        ),
      );
      expect(find.text('Você foi desafiado!'), findsOneWidget);
      expect(find.textContaining('entre amigos'), findsOneWidget);
      await t.tap(find.text('Aceitar duelo'));
      await _transicao(t);
      final jogo = _partida(t);
      expect(jogo.faseDeModo!.config.seed, 777);
      expect(jogo.permiteFerramentas, isFalse);
      jogo.aoTerminar!(false, 1500, 0);
      await _transicao(t);
      expect(find.text('Você venceu!'), findsOneWidget);
      // Placar lado a lado: os pontos do amigo e os seus.
      expect(find.text('1.000'), findsOneWidget);
      expect(find.text('1.500'), findsOneWidget);
      expect(find.text('Desafiar de volta'), findsOneWidget);
    });

    testWidgets('quem começa pode desafiar depois de jogar', (t) async {
      await _mostra(t, DueloScreen(dados: _dados()));
      expect(find.text('Desafiar amigo'), findsNothing);
      await t.tap(find.text('Novo duelo'));
      await _transicao(t);
      _partida(t).aoTerminar!(false, 900, 0);
      await _transicao(t);
      expect(find.text('900'), findsOneWidget);
      expect(find.text('Desafiar amigo'), findsOneWidget);
    });

    testWidgets('o menu abre o convite que chega por link', (t) async {
      final d = _dados(
        convites: () =>
            Stream.value(const DueloConvite(semente: 5, pontos: 200)),
      );
      await _mostra(t, MenuScreen(dados: d));
      await _transicao(t);
      expect(find.text('Você foi desafiado!'), findsOneWidget);
    });
  });

  group('chapéus exclusivos', () {
    Chapeu chapeu(String id) => Colecao.chapeus.firstWhere((c) => c.id == id);

    test('marcos de jogo não liberam', () async {
      final p = PreferenciasEmMemoria()
        ..setInt('liberada', 101)
        ..setInt('filhotes_total', 900);
      final c = Colecao(Progresso(p), p);
      for (final id in ['pirate', 'wizard', 'vip', 'fundador']) {
        expect(c.liberado(chapeu(id)), isFalse, reason: id);
      }
      expect(c.liberado(chapeu('straw')), isTrue);
    });

    test('mostram de onde vêm', () {
      expect(chapeu('pirate').marco, 'Passe do Capi');
      expect(chapeu('vip').marco, 'Passe do Capi');
      expect(chapeu('fundador').marco, 'Pacote Inicial');
    });

    testWidgets('a coleção mostra a origem no lugar do marco', (t) async {
      t.view.physicalSize = const Size(430, 3000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(home: ColecaoScreen(dados: _dados())));
      await t.pump(const Duration(milliseconds: 50));
      expect(find.text('Passe do Capi'), findsNWidgets(3));
      expect(find.text('Pacote Inicial'), findsOneWidget);
    });
  });
}
