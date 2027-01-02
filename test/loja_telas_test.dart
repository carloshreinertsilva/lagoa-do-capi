import 'dart:io';

import 'package:capimatch/ads/ad_service.dart';
import 'package:capimatch/core/passe.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/l10n/textos.dart';
import 'package:capimatch/l10n/textos_loja.dart';
import 'package:capimatch/screens/loja_screen.dart';
import 'package:capimatch/services/vendas.dart';
import 'package:capimatch/analise/analise.dart';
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
      // trLoja cai no tr comum quando o texto não está na tabela da loja.
      final m = textosLoja[t] ?? Textos.mapa[t];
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
      expect(find.text(Produto.jogadas5.nome), findsOneWidget);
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

  testWidgets('só o catálogo novo; boas-vindas só depois de oferecido', (
    t,
  ) async {
    _tamanho(t, 430, 3000);
    final d = _dados(abertoHa: 8, bonus: 500);
    await _mostra(t, LojaScreen(dados: d, relogio: () => _agora));
    for (final p in Produto.vitrine) {
      if (p == Produto.pacoteBoasVindas) continue;
      expect(find.text(p.nome), findsOneWidget, reason: p.id);
    }
    for (final p in [
      Produto.estrelas150,
      Produto.pacoteInicial,
      Produto.continuacoes5,
      Produto.pacoteBoasVindas,
    ]) {
      expect(find.text(p.nome), findsNothing, reason: p.id);
    }
    // Estrelas são só a nota das fases: nada se compra com elas.
    expect(find.textContaining('estrelas'), findsNothing);
    expect(find.text(trLoja('Passe do Capi')), findsNothing);
  });
  testWidgets('comprar na loja entrega e avisa', (t) async {
    _tamanho(t, 430, 3000);
    final d = _dados(abertoHa: 8);
    await _mostra(t, LojaScreen(dados: d, relogio: () => _agora));
    final p = Produto.jogadas5;
    await t.tap(find.bySemanticsLabel('Comprar ${p.nome} por ${p.precoBase}'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(d.dinheiro!.carteira.continuacoes, 1);
    expect(find.textContaining('é seu'), findsOneWidget);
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

  testWidgets('a loja dá uma ferramenta por vídeo, com limite por dia', (
    t,
  ) async {
    _tamanho(t, 430, 3000);
    final p = PreferenciasEmMemoria();
    final c = Carteira(Progresso(p), p);
    final dinheiro = Dinheiro(
      carteira: c,
      loja: LojaSimulada(c),
      anuncios: Anuncios(AnunciosDeTeste(), c),
    );
    final d = DadosApp(
      progresso: c.progresso,
      ajustes: Ajustes(p),
      colecao: ColecaoLoja(c.progresso, p, c),
      dinheiro: dinheiro,
      vendas: Vendas.carrega(
        p,
        analise: const SemAnalise(),
        dinheiro: dinheiro,
      ),
    );
    await _mostra(t, LojaScreen(dados: d));
    await t.pump(const Duration(seconds: 2));
    // A ferramenta que falta muda a cada vídeo: martelo, pá e redemoinho.
    for (final nome in ['martelo', 'pá', 'redemoinho']) {
      await t.tap(find.text('1 $nome com vídeo'));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 400));
      }
    }
    for (final f in FerramentaLoja.values) {
      expect(c.ferramenta(f), 1, reason: f.name);
    }
    expect(find.textContaining('com vídeo'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
