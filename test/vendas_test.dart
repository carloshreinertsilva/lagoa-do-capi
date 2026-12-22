import 'package:capimatch/ads/ad_service.dart';
import 'package:capimatch/analise/analise.dart';
import 'package:capimatch/game/ganchos.dart';
import 'package:capimatch/ofertas/motor_ofertas.dart';
import 'package:capimatch/services/ajustes.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:capimatch/services/vendas.dart';
import 'package:capimatch/shop/carteira.dart';
import 'package:capimatch/shop/dinheiro.dart';
import 'package:capimatch/shop/loja_service.dart';
import 'package:capimatch/game/lagoa_game.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/screens/jogo_screen.dart';
import 'package:flame/game.dart';
import 'package:capimatch/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

({Vendas v, AnaliseMemoria a, Carteira c, PreferenciasEmMemoria p}) _monta() {
  final p = PreferenciasEmMemoria();
  final c = Carteira(Progresso(p), p);
  final a = AnaliseMemoria();
  final v = Vendas.carrega(
    p,
    analise: a,
    dinheiro: Dinheiro(
      carteira: c,
      loja: LojaSimulada(c),
      anuncios: Anuncios(SemAnuncios(), c),
    ),
  );
  return (v: v, a: a, c: c, p: p);
}

void main() {
  setUp(() => idiomaAtual = 'pt');

  testWidgets('na partida: derrota com oferta, recusa e volta ao normal', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final m = _monta();
    await t.pumpWidget(
      MaterialApp(
        home: JogoScreen(
          numero: 12,
          progresso: Progresso(m.p),
          ganchos: Ganchos(vendas: m.v),
          fimDeDemonstracao: false,
        ),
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
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(BotaoCompra), findsOneWidget);
    expect(find.text('Não, obrigado'), findsOneWidget);
    expect(find.text('Tentar de novo'), findsNothing);
    expect(m.a.conta(Eventos.ofertaExibida), 1);
    expect(m.a.de(Eventos.faseFim).single['resultado'], 'derrota');
    await t.tap(find.text('Não, obrigado'));
    await t.pump();
    expect(find.byType(BotaoCompra), findsNothing);
    expect(find.text('Tentar de novo'), findsOneWidget);
    expect(m.a.conta(Eventos.ofertaRecusada), 1);
    await t.pumpWidget(const SizedBox());
    await t.pump();
  });

  test('derrota: oferece, compra +5 jogadas e registra tudo', () async {
    final m = _monta();
    m.v.iniciaFase(12);
    m.v.terminaFase(
      12,
      venceu: false,
      restantes: 0,
      faltou: 3,
      estrelas: 0,
      continuou: false,
    );
    final o = m.v.ofertaDerrota(12, jaOfereceu: false)!;
    expect(o.principal, Opcao.comprarJogadas);
    expect(m.v.preco(Opcao.comprarJogadas), r'R$ 1,90');
    m.v.exibiu(o, 12);
    expect(await m.v.executa(o.principal, 12), Pagamento.ok);
    // A compra entra guardada e é usada na hora.
    expect(m.c.continuacoes, 0);
    expect(m.v.perfil.compras, 1);
    expect(m.v.perfil.centavosGastos, 190);
    expect(m.a.de(Eventos.compra).single['produto'], 'jogadas_5');
    expect(m.a.conta(Eventos.ofertaExibida), 1);
    expect(m.a.conta(Eventos.ofertaAceita), 1);
    expect(m.a.de(Eventos.faseFim).single['faltou'], 3);
  });

  test('recusar fica no perfil, e o perfil sobrevive ao reabrir', () {
    final m = _monta();
    m.v.iniciaFase(8);
    m.v.terminaFase(
      8,
      venceu: false,
      restantes: 0,
      faltou: 1,
      estrelas: 0,
      continuou: false,
    );
    final o = m.v.ofertaDerrota(8, jaOfereceu: false)!;
    m.v
      ..exibiu(o, 8)
      ..recusou(o, 8);
    // Sem partida no meio, nada de outra oferta.
    expect(m.v.ofertaDerrota(8, jaOfereceu: false), isNull);
    final outra = Vendas.carrega(
      m.p,
      analise: AnaliseMemoria(),
      dinheiro: m.v.dinheiro,
    );
    expect(outra.perfil.ofertasRecusadas, 1);
    expect(outra.perfil.derrotas, 1);
  });
}
