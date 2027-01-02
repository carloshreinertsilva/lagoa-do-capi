import 'package:capimatch/ads/ad_config.dart';
import 'package:capimatch/ads/ad_policy.dart';
import 'package:capimatch/ads/ad_service.dart';
import 'package:capimatch/ads/admob.dart';
import 'package:capimatch/ads/ganchos_do_app.dart';
import 'package:capimatch/game/ganchos.dart';
import 'package:capimatch/services/ajustes.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:capimatch/shop/carteira.dart';
import 'package:capimatch/shop/produtos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Falso implements AdService {
  _Falso({this.temVideo = true});

  @override
  final bool temVideo;

  var intersticiais = 0;
  var videos = 0;

  @override
  bool get pedeOpcoesDePrivacidade => false;
  @override
  Future<void> inicia() async {}
  @override
  Future<void> mostraOpcoesDePrivacidade() async {}
  @override
  Future<bool> mostraVideo(BuildContext context) async {
    videos++;
    return true;
  }

  @override
  Future<bool> mostraIntersticial(BuildContext context) async {
    intersticiais++;
    return true;
  }
}

Carteira _carteira() {
  final p = PreferenciasEmMemoria();
  return Carteira(Progresso(p), p);
}

Future<BuildContext> _contexto(WidgetTester t) async {
  await t.pumpWidget(const MaterialApp(home: SizedBox()));
  return t.element(find.byType(SizedBox));
}

void main() {
  final inicio = DateTime(2026, 11, 8, 10);
  final depois = inicio.add(const Duration(minutes: 30));
  const politica = AdPolicy();

  bool pode({
    int fase = 7,
    DateTime? agora,
    DateTime? ultimo,
    bool sem = false,
    bool deNovo = false,
  }) => politica.podeIntersticial(
    agora: agora ?? depois,
    faseConcluida: fase,
    inicioDaSessao: inicio,
    ultimoTelaCheia: ultimo,
    semAnuncios: sem,
    tentarDeNovo: deNovo,
  );

  group('política', () {
    test('nenhum antes da fase 6', () {
      expect(pode(fase: 5), isFalse);
      expect(pode(fase: 6), isTrue);
    });

    test('nenhum nos 2 primeiros minutos da sessão', () {
      expect(
        pode(agora: inicio.add(const Duration(minutes: 1, seconds: 59))),
        isFalse,
      );
      expect(pode(agora: inicio.add(const Duration(minutes: 2))), isTrue);
    });

    test('intervalo mínimo de 2 minutos', () {
      expect(
        pode(ultimo: depois.subtract(const Duration(seconds: 119))),
        isFalse,
      );
      expect(pode(ultimo: depois.subtract(const Duration(minutes: 2))), isTrue);
    });

    test('no "Tentar de novo" basta 1 minuto', () {
      DateTime ha(int s) => depois.subtract(Duration(seconds: s));
      expect(pode(ultimo: ha(59), deNovo: true), isFalse);
      expect(pode(ultimo: ha(60), deNovo: true), isTrue);
      expect(pode(ultimo: ha(60)), isFalse);
      expect(pode(fase: 5, deNovo: true), isFalse);
      expect(pode(sem: true, deNovo: true), isFalse);
    });

    test('nada para quem removeu anúncios', () {
      expect(pode(sem: true), isFalse);
    });
  });

  test('IDs de teste do Google por padrão', () {
    expect(AdConfig.usaTeste, isTrue);
    expect(AdConfig.video, contains('3940256099942544'));
    expect(AdConfig.intersticial, contains('3940256099942544'));
  });

  test('o SDK nunca é criado nos testes', () {
    expect(criaAdMob(), isNull);
  });

  group('coordenador', () {
    testWidgets('o vídeo zera o relógio do intersticial', (t) async {
      final c = _carteira();
      final falso = _Falso();
      final a = Anuncios(falso, c, inicioDaSessao: inicio);
      final ctx = await _contexto(t);
      await a.video(ctx);
      await a.entreFases(ctx, 10, agora: DateTime.now());
      expect(falso.videos, 1);
      expect(falso.intersticiais, 0);
    });

    testWidgets('o relógio sobrevive a reiniciar o jogo', (t) async {
      final c = _carteira();
      final falso = _Falso();
      final ctx = await _contexto(t);
      await Anuncios(
        falso,
        c,
        inicioDaSessao: inicio,
      ).entreFases(ctx, 10, agora: depois);
      expect(falso.intersticiais, 1);
      await Anuncios(
        falso,
        c,
        inicioDaSessao: inicio,
      ).entreFases(ctx, 11, agora: depois.add(const Duration(minutes: 1)));
      expect(falso.intersticiais, 1);
    });
  });

  group('ganchos', () {
    testWidgets('vídeo mostra o anúncio e devolve o resultado', (t) async {
      final c = _carteira();
      final falso = _Falso();
      final g = montaGanchos(
        await _contexto(t),
        anuncios: Anuncios(falso, c),
        carteira: c,
      );
      expect(await g.videoContinuar!(), isTrue);
      expect(falso.videos, 1);
      expect(Ganchos.jogadasPorVideo, 2);
      expect(Ganchos.jogadasPorVideo, lessThan(Ganchos.jogadasPorPacote));
    });

    testWidgets('sem vídeo disponível, não há oferta', (t) async {
      final c = _carteira();
      final g = montaGanchos(
        await _contexto(t),
        anuncios: Anuncios(_Falso(temVideo: false), c),
        carteira: c,
      );
      expect(g.videoContinuar, isNull);
    });

    testWidgets('pacote consome um uso de continuacoes_5', (t) async {
      final c = _carteira();
      final ctx = await _contexto(t);
      final a = Anuncios(_Falso(), c);
      expect(
        montaGanchos(ctx, anuncios: a, carteira: c).comprarContinuar,
        isNull,
      );
      await Entrega.aplicar(c, Produto.continuacoes5, compraId: 'x');
      expect(c.continuacoes, 5);
      final g = montaGanchos(ctx, anuncios: a, carteira: c);
      expect(await g.comprarContinuar!(), isTrue);
      expect(c.continuacoes, 4);
      expect(Ganchos.jogadasPorPacote, 5);
    });

    testWidgets('intersticial só entre fases e nunca sem anúncios', (t) async {
      final uma = DateTime.now().subtract(const Duration(hours: 1));
      final c = _carteira();
      final falso = _Falso();
      final ctx = await _contexto(t);
      final g = montaGanchos(
        ctx,
        anuncios: Anuncios(falso, c, inicioDaSessao: uma),
        carteira: c,
      );
      await g.aoSairDaFase!(3);
      expect(falso.intersticiais, 0);
      await g.aoSairDaFase!(6);
      expect(falso.intersticiais, 1);
      // Logo depois não repete; passado 1 minuto, só o "Tentar de novo".
      await g.aoTentarDeNovo!(6);
      expect(falso.intersticiais, 1);
      await c.marcaTelaCheia(
        DateTime.now().subtract(const Duration(seconds: 70)),
      );
      await g.aoSairDaFase!(6);
      expect(falso.intersticiais, 1);
      await g.aoTentarDeNovo!(6);
      expect(falso.intersticiais, 2);

      final c2 = _carteira();
      await Entrega.aplicar(c2, Produto.removerAnuncios, compraId: 'r');
      final falso2 = _Falso();
      final g2 = montaGanchos(
        ctx,
        anuncios: Anuncios(falso2, c2, inicioDaSessao: uma),
        carteira: c2,
      );
      await g2.aoSairDaFase!(20);
      expect(falso2.intersticiais, 0);
    });
  });
}
