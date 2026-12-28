import 'dart:async';

import 'package:capimatch/services/ajustes.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:capimatch/shop/carteira.dart';
import 'package:capimatch/shop/loja_play.dart';
import 'package:capimatch/shop/loja_service.dart';
import 'package:capimatch/shop/produtos.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';

/// A App Store como o plugin do StoreKit 2 (0.4.17) a mostra ao jogo: comprar
/// lança erro enquanto há compra do mesmo produto sem finalizar, e a resposta
/// chega ao fluxo antes de a chamada voltar.
class _StoreKit extends InAppPurchasePlatform {
  final fluxo = StreamController<List<PurchaseDetails>>.broadcast();

  /// Pagas e ainda não finalizadas: transação → produto na loja.
  final abertas = <String, String>{};
  final pagas = <String>[];
  final passos = <String>[];
  Duration demoraFinalizar = Duration.zero;
  Object? erro;
  bool produtosTravados = false;
  bool semResposta = false;
  var _n = 0;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => fluxo.stream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async {
    if (produtosTravados) await Completer<void>().future;
    return ProductDetailsResponse(
      productDetails: [
        for (final id in ids)
          ProductDetails(
            id: id,
            title: id,
            description: '',
            price: r'$0.99',
            rawPrice: 0.99,
            currencyCode: 'USD',
          ),
      ],
      notFoundIDs: const [],
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    final id = purchaseParam.productDetails.id;
    if (erro case final e?) throw e;
    if (abertas.containsValue(id)) {
      throw PlatformException(code: 'storekit_duplicate_product_object');
    }
    if (semResposta) return true;
    final t = '${++_n}';
    abertas[t] = id;
    pagas.add(id);
    fluxo.add([transacao(id, t)]);
    return true;
  }

  @override
  Future<bool> buyConsumable({
    required PurchaseParam purchaseParam,
    bool autoConsume = true,
  }) => buyNonConsumable(purchaseParam: purchaseParam);

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    await Future<void>.delayed(demoraFinalizar);
    abertas.remove(purchase.purchaseID);
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    passos.add('restaura');
    fluxo.add([
      transacao(
        Produto.removerAnuncios.idNaLoja(appStore: true),
        'antiga',
        status: PurchaseStatus.restored,
      ),
    ]);
  }

  static PurchaseDetails transacao(
    String produto,
    String id, {
    PurchaseStatus status = PurchaseStatus.purchased,
  }) => PurchaseDetails(
    purchaseID: id,
    productID: produto,
    verificationData: PurchaseVerificationData(
      localVerificationData: '',
      serverVerificationData: 'jws-$id',
      source: 'app_store',
    ),
    transactionDate: '0',
    status: status,
  )..pendingCompletePurchase = true;
}

void main() {
  late Carteira carteira;
  late _StoreKit apple;
  late List<String> falhas;
  late List<Produto> vendidos;

  setUpAll(() {
    // Evita que o primeiro acesso registre o plugin de verdade.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    InAppPurchase.instance;
    debugDefaultTargetPlatformOverride = null;
  });

  setUp(() {
    final p = PreferenciasEmMemoria();
    carteira = Carteira(Progresso(p), p);
    apple = _StoreKit();
    InAppPurchasePlatform.instance = apple;
    falhas = [];
    vendidos = [];
  });

  LojaPlay cria() =>
      LojaPlay(
          carteira,
          android: false,
          sincronizarAppStore: () async => apple.passos.add('sincroniza'),
          comprasAbertas: () async => [
            for (final MapEntry(key: t, value: id) in apple.abertas.entries)
              _StoreKit.transacao(id, t),
          ],
        )
        ..aoFalhar = ((p, motivo) => falhas.add('${p.id}: $motivo'))
        ..aoComprar = vendidos.add;

  Future<LojaPlay> abre() async {
    final loja = cria();
    addTearDown(loja.dispose);
    await loja.iniciar();
    return loja;
  }

  const jogadas = Produto.jogadas5;
  final naLoja = jogadas.idNaLoja(appStore: true);

  for (final p in Produto.vitrine) {
    test('${p.id}: paga, entregue e finalizada', () async {
      final loja = await abre();
      expect(await loja.comprar(p), ResultadoCompra.ok);
      expect(apple.pagas, [p.idNaLoja(appStore: true)]);
      expect(apple.abertas, isEmpty);
      expect(vendidos, [p]);
      expect(falhas, isEmpty);
    });
  }

  test('compra de novo logo em seguida, com a App Store lenta', () async {
    apple.demoraFinalizar = const Duration(milliseconds: 50);
    final loja = await abre();
    expect(await loja.comprar(jogadas), ResultadoCompra.ok);
    expect(await loja.comprar(jogadas), ResultadoCompra.ok);
    expect(carteira.continuacoes, 2);
    expect(apple.abertas, isEmpty);
  });

  test('paga antes e nunca entregue: entrega sem cobrar de novo', () async {
    final loja = await abre();
    apple.abertas['velha'] = naLoja;
    expect(await loja.comprar(jogadas), ResultadoCompra.ok);
    expect(carteira.continuacoes, 1);
    expect(apple.pagas, isEmpty);
    expect(apple.abertas, isEmpty);
  });

  test('entregue antes e só não finalizada: dá para comprar outra', () async {
    await Entrega.aplicar(carteira, jogadas, compraId: 'velha');
    final loja = await abre();
    apple.abertas['velha'] = naLoja;
    expect(await loja.comprar(jogadas), ResultadoCompra.ok);
    expect(carteira.continuacoes, 2);
    expect(apple.pagas, [naLoja]);
    expect(apple.abertas, isEmpty);
  });

  test('cancelar, mesmo como exceção, não é falha', () async {
    final loja = await abre();
    apple.erro = PlatformException(code: 'userCancelled');
    expect(await loja.comprar(jogadas), ResultadoCompra.cancelada);
    expect(falhas, isEmpty);
  });

  test('a falha diz o motivo, e a próxima tentativa funciona', () async {
    final loja = await abre();
    apple.erro = PlatformException(code: 'storekit2_failed_to_fetch_product');
    expect(await loja.comprar(jogadas), ResultadoCompra.erro);
    expect(falhas, ['jogadas_5: storekit2_failed_to_fetch_product']);
    apple.erro = null;
    expect(await loja.comprar(jogadas), ResultadoCompra.ok);
  });

  test('restaurar sincroniza com a Apple e espera a entrega', () async {
    final loja = await abre();
    await loja.restaurar();
    expect(apple.passos, ['sincroniza', 'restaura']);
    expect(carteira.semAnuncios, isTrue);
    expect(vendidos, isEmpty, reason: 'restaurar não é venda');
  });

  testWidgets('loja que não lista os produtos não prende o botão', (t) async {
    apple.produtosTravados = true;
    final loja = cria();
    ResultadoCompra? r;
    unawaited(loja.comprar(jogadas).then((v) => r = v));
    await t.pump(LojaPlay.esperaProdutos + const Duration(seconds: 1));
    await t.pump();
    expect(r, ResultadoCompra.indisponivel);
  });

  testWidgets('sem resposta o botão solta; a resposta atrasada ainda entrega', (
    t,
  ) async {
    final loja = cria();
    await loja.iniciar();
    apple.semResposta = true;
    ResultadoCompra? r;
    unawaited(loja.comprar(jogadas).then((v) => r = v));
    await t.pump(LojaPlay.esperaAppStore - const Duration(seconds: 1));
    expect(r, isNull);
    await t.pump(const Duration(seconds: 2));
    expect(r, ResultadoCompra.erro);
    expect(falhas, ['jogadas_5: sem_resposta']);

    apple.fluxo.add([_StoreKit.transacao(naLoja, 'tarde')]);
    await t.pump(const Duration(seconds: 1));
    expect(carteira.continuacoes, 1);
  });
}
