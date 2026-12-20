import 'dart:io';

import 'package:capimatch/ads/ad_service.dart';
import 'package:capimatch/core/passe.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/l10n/textos_loja.dart';
import 'package:capimatch/screens/loja_screen.dart';
import 'package:capimatch/screens/passe_screen.dart';
import 'package:capimatch/screens/rotas.dart';
import 'package:capimatch/services/ajustes.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:capimatch/shop/carteira.dart';
import 'package:capimatch/shop/colecao_loja.dart';
import 'package:capimatch/shop/dinheiro.dart';
import 'package:capimatch/shop/loja_service.dart';
import 'package:capimatch/shop/produtos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _agora = DateTime(2026, 11, 8, 12);

DadosApp _dados({int bonus = 0, int abertoHa = 0}) {
  final p = PreferenciasEmMemoria()
    ..setInt(
      'primeira_abertura',
      _agora.subtract(Duration(days: abertoHa)).millisecondsSinceEpoch,
    );
  final progresso = Progresso(p);
  final c = Carteira(progresso, p);
  // A temporada começa a contar antes das estrelas ganhas.
  PasseDoCapi.pontos(c, _agora);
  p.setInt('estrelas_bonus', bonus);
  return DadosApp(
    progresso: progresso,
    ajustes: Ajustes(p),
    colecao: ColecaoLoja(progresso, p, c),
    dinheiro: Dinheiro(
      carteira: c,
      loja: LojaSimulada(c),
      anuncios: Anuncios(SemAnuncios(), c),
    ),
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

  test('todo texto da loja tem inglês e espanhol', () {
    final usados = <String>{};
    final re = RegExp(r"trLoja\(\s*'((?:[^'\\]|\\.)+)'");
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.contains('l10n')) continue;
      usados.addAll(re.allMatches(f.readAsStringSync()).map((m) => m[1]!));
    }
    for (final p in Produto.values) {
      usados.add(p.nomePt);
      if (p.descricaoPt.isNotEmpty) usados.add(p.descricaoPt);
    }
    expect(usados.length, greaterThan(50));
    for (final t in usados) {
      final m = textosLoja[t];
      expect(m, isNotNull, reason: 'sem tradução: $t');
      expect(m!['en'], isNotEmpty, reason: 'sem inglês: $t');
      expect(m['es'], isNotEmpty, reason: 'sem espanhol: $t');
    }
  });

  test('trLoja traduz e preenche valores', () {
    idiomaAtual = 'en';
    expect(trLoja('Gastar {n} estrelas?', {'n': 5}), 'Spend 5 stars?');
    idiomaAtual = 'pt';
    expect(trLoja('Gastar {n} estrelas?', {'n': 5}), 'Gastar 5 estrelas?');
  });

  for (final largura in [320.0, 430.0]) {
    testWidgets('loja cabe em $largura de largura', (t) async {
      _tamanho(t, largura, 800);
      await _mostra(
        t,
        LojaScreen(dados: _dados(abertoHa: 1), relogio: () => _agora),
      );
      expect(t.takeException(), isNull);
      expect(find.text(Produto.pacoteInicial.nome), findsOneWidget);
    });

    testWidgets('passe cabe em $largura de largura', (t) async {
      _tamanho(t, largura, 800);
      await _mostra(
        t,
        PasseScreen(dados: _dados(bonus: 25), relogio: () => _agora),
      );
      expect(t.takeException(), isNull);
      expect(find.textContaining('Nível 2 de 30'), findsOneWidget);
    });
  }

  for (final idioma in ['pt', 'en', 'es']) {
    testWidgets('loja inteira cabe em 320 x 568 ($idioma)', (t) async {
      idiomaAtual = idioma;
      _tamanho(t, 320, 568);
      await _mostra(
        t,
        LojaScreen(dados: _dados(abertoHa: 8), relogio: () => _agora),
      );
      expect(t.takeException(), isNull);
      // Rola até o fim: todos os cartões passam pela tela.
      await t.scrollUntilVisible(
        find.bySemanticsLabel(tr('Restaurar compras')),
        250,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('passe inteiro cabe em 320 x 568 ($idioma)', (t) async {
      idiomaAtual = idioma;
      _tamanho(t, 320, 568);
      await _mostra(
        t,
        PasseScreen(dados: _dados(bonus: 25), relogio: () => _agora),
      );
      expect(t.takeException(), isNull);
      await t.scrollUntilVisible(
        find.bySemanticsLabel(
          RegExp(' ${PasseDoCapi.niveis}, ${RegExp.escape(trLoja('grátis'))}'),
        ),
        250,
      );
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('pacotes de estrelas ficam escondidos na primeira semana', (
    t,
  ) async {
    _tamanho(t, 430, 3000);
    await _mostra(
      t,
      LojaScreen(dados: _dados(abertoHa: 1), relogio: () => _agora),
    );
    expect(find.text(Produto.estrelas150.nome), findsNothing);
    await _mostra(
      t,
      LojaScreen(dados: _dados(abertoHa: 8), relogio: () => _agora),
    );
    expect(find.text(Produto.estrelas150.nome), findsOneWidget);
    expect(find.text(Produto.pacoteInicial.nome), findsNothing);
  });

  testWidgets('comprar na loja entrega e avisa', (t) async {
    _tamanho(t, 430, 3000);
    final d = _dados(abertoHa: 8);
    await _mostra(t, LojaScreen(dados: d, relogio: () => _agora));
    final p = Produto.continuacoes5;
    await t.tap(find.bySemanticsLabel('Comprar ${p.nome} por ${p.precoBase}'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(d.dinheiro!.carteira.continuacoes, 5);
    expect(find.textContaining('é seu'), findsOneWidget);
  });

  testWidgets('gastar estrelas pede confirmação', (t) async {
    _tamanho(t, 430, 3000);
    final d = _dados(abertoHa: 8, bonus: 30);
    await _mostra(t, LojaScreen(dados: d, relogio: () => _agora));
    await t.tap(find.bySemanticsLabel('Comprar Um martelo por 20 estrelas'));
    await t.pumpAndSettle();
    expect(d.dinheiro!.carteira.saldo, 30);
    await t.tap(find.text('Comprar'));
    await t.pumpAndSettle();
    expect(d.dinheiro!.carteira.saldo, 10);
    expect(d.dinheiro!.carteira.ferramenta(FerramentaLoja.martelo), 1);
  });

  testWidgets('todos os prêmios aparecem e o alcançado é pego', (t) async {
    _tamanho(t, 430, 4000);
    final d = _dados(bonus: 12);
    await _mostra(t, PasseScreen(dados: d, relogio: () => _agora));
    expect(
      find.bySemanticsLabel(RegExp(r'^Nível \d+, grátis')),
      findsNWidgets(PasseDoCapi.niveis),
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Nível \d+, premium')),
      findsNWidgets(PasseDoCapi.niveis),
    );
    await t.tap(find.bySemanticsLabel(RegExp(r'^Nível 1, grátis')));
    await t.pump();
    expect(d.dinheiro!.carteira.estrelasExtras, 3);
  });

  testWidgets('a rota da loja abre a tela de verdade', (t) async {
    final d = _dados();
    await t.pumpWidget(
      MaterialApp(
        home: Builder(builder: (c) => Rotas.construtores[Rotas.loja]!(c, d)),
      ),
    );
    expect(find.byType(LojaScreen), findsOneWidget);
  });
}
