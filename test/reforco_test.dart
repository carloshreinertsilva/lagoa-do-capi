import 'package:capimatch/ads/ad_service.dart';
import 'package:capimatch/ads/ganchos_do_app.dart';
import 'package:capimatch/analise/analise.dart';
import 'package:capimatch/game/ganchos.dart';
import 'package:capimatch/game/lagoa_game.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/ofertas/motor_ofertas.dart';
import 'package:capimatch/recursos.dart';
import 'package:capimatch/screens/jogo/hud_jogo.dart';
import 'package:capimatch/screens/jogo_screen.dart';
import 'package:capimatch/screens/ofertas_telas.dart';
import 'package:capimatch/services/ajustes.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:capimatch/services/vendas.dart';
import 'package:capimatch/shop/carteira.dart';
import 'package:capimatch/shop/dinheiro.dart';
import 'package:capimatch/shop/loja_service.dart';
import 'package:capimatch/shop/produtos.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Vídeo que termina na hora.
class _Video extends SemAnuncios {
  @override
  bool get temVideo => true;
  @override
  Future<bool> mostraVideo(BuildContext context) async => true;
}

class _Intersticial extends SemAnuncios {
  var vistos = 0;
  @override
  Future<bool> mostraIntersticial(BuildContext context) async {
    vistos++;
    return true;
  }
}

({Vendas v, AnaliseMemoria a, Carteira c, Progresso p}) _monta({
  AdService? anuncios,
  bool video = true,
  bool loja = true,
}) {
  final prefs = PreferenciasEmMemoria();
  final p = Progresso(prefs);
  final c = Carteira(p, prefs);
  final a = AnaliseMemoria();
  final v = Vendas.carrega(
    prefs,
    analise: a,
    dinheiro: Dinheiro(
      carteira: c,
      loja: loja ? LojaSimulada(c) : SemLoja(c),
      anuncios: Anuncios(
        anuncios ?? (video ? _Video() : SemAnuncios()),
        c,
        inicioDaSessao: DateTime.now().subtract(const Duration(hours: 1)),
      ),
    ),
  );
  return (v: v, a: a, c: c, p: p);
}

Future<LagoaGame> _abre(
  WidgetTester t,
  ({Vendas v, AnaliseMemoria a, Carteira c, Progresso p}) m,
  int fase,
) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  // Sem as ferramentas de boas-vindas da fase 6.
  m.p.marcaVisto('ferramentas_iniciais');
  await t.pumpWidget(
    MaterialApp(
      builder: (c, filho) => MediaQuery(
        data: MediaQuery.of(c).copyWith(disableAnimations: true),
        child: filho!,
      ),
      home: Builder(
        builder: (c) => JogoScreen(
          numero: fase,
          progresso: m.p,
          ganchos: montaGanchos(
            c,
            anuncios: m.v.dinheiro.anuncios,
            carteira: m.c,
            vendas: m.v,
          ),
        ),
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
  await _anda(t);
  return jogo;
}

Future<void> _anda(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => idiomaAtual = 'pt');

  testWidgets('ferramenta zerada vira compra, e o pacote já fica armado', (
    t,
  ) async {
    final m = _monta();
    final jogo = await _abre(t, m, 12);
    expect(find.text('+'), findsNWidgets(3));
    await t.tap(find.byType(BotaoFerramenta).first);
    await _anda(t);
    expect(find.byType(CartaoReforco), findsOneWidget);
    expect(find.text('3 martelos'), findsOneWidget);
    expect(find.text('Kit de ferramentas'), findsOneWidget);
    await t.tap(find.text('3 martelos'));
    await _anda(t);
    expect(find.byType(CartaoReforco), findsNothing);
    expect(m.c.ferramenta(FerramentaLoja.martelo), 3);
    expect(jogo.armada?.name, 'martelo');
    expect(m.a.de(Eventos.compra).single['produto'], 'martelos_3');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a pá oferece o Mini kit; o vídeo dá uma e tem limite', (
    t,
  ) async {
    final m = _monta();
    await _abre(t, m, 12);
    final pa = find.byType(BotaoFerramenta).at(1);
    for (var i = 1; i <= MotorOfertas.videosFerramentaPorDia; i++) {
      await t.tap(pa);
      await _anda(t);
      expect(find.text('Mini kit'), findsOneWidget);
      await t.tap(find.text('1 pá com vídeo'));
      await _anda(t);
      expect(m.c.ferramenta(FerramentaLoja.pa), 1);
      await m.c.somaFerramenta(FerramentaLoja.pa, -1);
      // Desarma para tocar de novo.
      await t.tap(pa);
      await _anda(t);
    }
    await t.tap(pa);
    await _anda(t);
    expect(find.byType(CartaoReforco), findsOneWidget);
    expect(find.textContaining('com vídeo'), findsNothing);
    await t.tap(find.text('Não, obrigado'));
    await _anda(t);
    expect(find.byType(CartaoReforco), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('sem loja e sem vídeo, só o aviso de sempre', (t) async {
    final m = _monta(video: false, loja: false);
    await _abre(t, m, 12);
    expect(find.text('+'), findsNothing);
    await t.tap(find.byType(BotaoFerramenta).first);
    await _anda(t);
    expect(find.byType(CartaoReforco), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a dica de quem está parado acaba na fase 10', (t) async {
    final m = _monta();
    final ate = await _abre(t, m, Recursos.faseDica);
    expect(ate.dicaParado, isTrue);
    await t.pumpWidget(const SizedBox());
    final depois = await _abre(t, m, Recursos.faseDica + 1);
    expect(depois.dicaParado, isFalse);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('derrota: o vídeo soma no limite do dia e depois some', (
    t,
  ) async {
    final m = _monta();
    await t.pumpWidget(const MaterialApp(home: SizedBox()));
    m.v.contexto = () => t.element(find.byType(SizedBox).first);
    Oferta oferta() {
      m.v.iniciaFase(12);
      m.v.terminaFase(
        12,
        venceu: false,
        restantes: 0,
        faltou: 1,
        estrelas: 0,
        continuou: false,
      );
      return m.v.ofertaDerrota(12, jaOfereceu: false)!;
    }

    for (var i = 0; i < MotorOfertas.videosJogadasPorDia; i++) {
      final o = oferta();
      expect(o.principal, Opcao.comprarJogadas);
      expect(o.secundaria, Opcao.videoJogadas);
      expect(await m.v.executa(Opcao.videoJogadas, 12), Pagamento.ok);
    }
    expect(oferta().secundaria, isNull);
    // O limite das ferramentas é outro.
    expect(m.v.temVideoFerramenta, isTrue);
  });

  test('o Mini kit entrega uma de cada, uma vez por compra', () async {
    final m = _monta();
    await m.v.dinheiro.loja.comprar(Produto.miniKit);
    for (final f in FerramentaLoja.values) {
      expect(m.c.ferramenta(f), 1);
    }
  });

  testWidgets('"Tentar de novo" passa pelo anúncio e recomeça a fase', (
    t,
  ) async {
    final inter = _Intersticial();
    final m = _monta(anuncios: inter);
    final jogo = await _abre(t, m, 12);
    await m.c.marcaTelaCheia(
      DateTime.now().subtract(const Duration(seconds: 70)),
    );
    jogo.aoFim(false);
    await _anda(t);
    // A oferta vem primeiro; recusada, aparece o cartão da derrota.
    final nao = find.text('Não, obrigado');
    if (nao.evaluate().isNotEmpty) {
      await t.tap(nao.first);
      await _anda(t);
    }
    await t.tap(find.bySemanticsLabel('Tentar de novo').first);
    await _anda(t);
    expect(inter.vistos, 1);
    expect(m.p.derrotasSeguidas(12), 1);
    expect(find.bySemanticsLabel('Tentar de novo'), findsNothing);
    expect(m.a.de(Eventos.anuncio).single['tipo'], 'intersticial');
    await t.pumpWidget(const SizedBox());
  });
}
