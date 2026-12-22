import 'dart:async';
import 'dart:io';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'carteira.dart';
import 'loja_service.dart';
import 'produtos.dart';

LojaService? criaLojaDaPlataforma(Carteira carteira) =>
    Platform.isAndroid || Platform.isIOS ? LojaPlay(carteira) : null;

/// Google Play no Android e StoreKit no iPhone, onde os IDs levam o prefixo
/// da App Store (veja [Produto.idNaLoja]). A entrega
/// sai sempre do fluxo de compras, que também traz as concluídas com o jogo
/// fechado e as que "Restaurar compras" devolve. Não há servidor nosso: quem
/// valida é a loja, no aparelho.
class LojaPlay extends LojaService {
  LojaPlay(super.carteira);

  final _iap = InAppPurchase.instance;
  final _detalhes = <String, ProductDetails>{};
  final _esperando = <String, Completer<ResultadoCompra>>{};
  StreamSubscription<List<PurchaseDetails>>? _assinatura;
  Future<void> _fila = Future.value();
  bool _disponivel = false;

  @override
  bool get disponivel => _disponivel;

  @override
  Future<void> iniciar() async {
    _assinatura ??= _iap.purchaseStream.listen(
      // Uma lista de cada vez: dois avisos da mesma compra não podem correr
      // juntos e entregar em dobro.
      (compras) => _fila = _fila.then((_) => _recebidas(compras)),
      onError: (Object _) {},
    );
    try {
      if (!await _iap.isAvailable()) return;
      final resposta = await _iap.queryProductDetails({
        for (final p in Produto.values) p.idNaLoja(appStore: Platform.isIOS),
      });
      for (final d in resposta.productDetails) {
        _detalhes[Produto.idDoJogo(d.id)] = d;
      }
      _disponivel = _detalhes.isNotEmpty;
      // No Android, um Pix aprovado com o jogo fechado só aparece consultando
      // as compras. No iPhone o StoreKit já reenvia sozinho, e restaurar
      // pediria login à toa.
      if (_disponivel && Platform.isAndroid) await _iap.restorePurchases();
    } catch (_) {
      _disponivel = _detalhes.isNotEmpty;
    }
    notifyListeners();
  }

  @override
  String preco(Produto produto) =>
      _detalhes[produto.id]?.price ?? produto.precoBase;

  @override
  Future<ResultadoCompra> comprar(Produto produto) async {
    final detalhes = _detalhes[produto.id];
    if (detalhes == null) return ResultadoCompra.indisponivel;
    final espera = _esperando[produto.id] = Completer<ResultadoCompra>();
    final param = PurchaseParam(productDetails: detalhes);
    try {
      // No Android a compra é consumida por nós, depois da entrega: o
      // consumo automático se perde se o jogo fechar antes de um Pix cair.
      // O StoreKit exige o automático.
      final iniciou = produto.consumivel
          ? await _iap.buyConsumable(
              purchaseParam: param,
              autoConsume: Platform.isIOS,
            )
          : await _iap.buyNonConsumable(purchaseParam: param);
      if (!iniciou) _termina(produto.id, ResultadoCompra.erro);
    } catch (_) {
      _termina(produto.id, ResultadoCompra.erro);
    }
    return espera.future;
  }

  @override
  Future<void> restaurar() => _iap.restorePurchases();

  Future<void> _recebidas(List<PurchaseDetails> compras) async {
    for (final compra in compras) {
      try {
        await _processa(compra);
      } catch (_) {
        // A compra sem confirmação volta na próxima consulta.
      }
    }
    notifyListeners();
  }

  /// Restaurar compras marca tudo como "restaurada", até um Pix ainda não
  /// pago: no Android, quem diz a verdade é o estado da compra.
  static bool _aindaPendente(PurchaseDetails compra) =>
      compra.status == PurchaseStatus.pending ||
      (compra is GooglePlayPurchaseDetails &&
          compra.billingClientPurchase.purchaseState ==
              PurchaseStateWrapper.pending);

  Future<void> _processa(PurchaseDetails compra) async {
    final id = Produto.idDoJogo(compra.productID);
    if (_aindaPendente(compra)) {
      _termina(id, ResultadoCompra.pendente);
      return;
    }
    switch (compra.status) {
      case PurchaseStatus.purchased || PurchaseStatus.restored:
        final produto = Produto.porId(id);
        if (produto != null) {
          final nova =
              compra.status == PurchaseStatus.purchased &&
              (produto.consumivel
                  ? !carteira.compraEntregue(_idDaCompra(compra))
                  : !carteira.possui(produto.id));
          if (nova) aoComprar?.call(produto);
          await Entrega.aplicar(
            carteira,
            produto,
            compraId: _idDaCompra(compra),
          );
        }
        _termina(id, ResultadoCompra.ok);
        await _confirma(compra, produto);
      case PurchaseStatus.canceled:
        _termina(id, ResultadoCompra.cancelada);
        await _encerra(compra);
      case PurchaseStatus.error:
        _termina(id, ResultadoCompra.erro);
        await _encerra(compra);
      case PurchaseStatus.pending:
        break;
    }
  }

  /// No Android o token vale quando o número do pedido ainda não existe; no
  /// iPhone o "token" é o recibo do app, igual para várias compras.
  static String _idDaCompra(PurchaseDetails compra) {
    final id = compra.purchaseID;
    if (id != null && id.isNotEmpty) return id;
    return compra.verificationData.serverVerificationData;
  }

  /// Avisa a loja da entrega; sem isso o Google estorna em 3 dias.
  Future<void> _confirma(PurchaseDetails compra, Produto? produto) async {
    if (Platform.isAndroid && (produto?.consumivel ?? false)) {
      // Consumir também confirma e libera comprar de novo.
      await _iap
          .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
          .consumePurchase(compra);
      return;
    }
    await _encerra(compra);
  }

  Future<void> _encerra(PurchaseDetails compra) async {
    if (compra.pendingCompletePurchase) await _iap.completePurchase(compra);
  }

  void _termina(String id, ResultadoCompra resultado) {
    final espera = _esperando.remove(id);
    if (espera != null && !espera.isCompleted) espera.complete(resultado);
  }

  @override
  void dispose() {
    _assinatura?.cancel();
    super.dispose();
  }
}
