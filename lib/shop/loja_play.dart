import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show PlatformException;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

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
  LojaPlay(
    super.carteira, {
    @visibleForTesting bool? android,
    @visibleForTesting Future<void> Function()? sincronizarAppStore,
    @visibleForTesting Future<List<PurchaseDetails>> Function()? comprasAbertas,
  }) : _android = android ?? Platform.isAndroid,
       _sincroniza = sincronizarAppStore,
       _comprasAbertas = comprasAbertas ?? _abertasNaAppStore;

  final bool _android;
  final Future<void> Function()? _sincroniza;
  final Future<List<PurchaseDetails>> Function() _comprasAbertas;

  /// Quanto a resposta da App Store pode demorar depois que a folha de
  /// pagamento fecha, antes de a compra ser dada como falha.
  static const esperaAppStore = Duration(seconds: 20);

  /// Quanto a loja pode demorar para listar os produtos: sem limite, uma loja
  /// muda deixaria o botão girando para sempre.
  static const esperaProdutos = Duration(seconds: 30);

  /// Quanto finalizar uma compra pode segurar o "pronto" no iPhone.
  static const esperaFinalizar = Duration(seconds: 5);

  final _iap = InAppPurchase.instance;
  final _detalhes = <String, ProductDetails>{};
  final _esperando = <String, Completer<ResultadoCompra>>{};
  final _limites = <String, Timer>{};
  StreamSubscription<List<PurchaseDetails>>? _assinatura;
  Future<void> _fila = Future.value();
  Future<void>? _consulta;
  bool _disponivel = false;
  bool _comprasConsultadas = false;

  /// Todos os produtos à venda chegaram. A loja pode responder só com alguns:
  /// os outros são pedidos de novo depois.
  bool get _completa => Produto.values
      .where((p) => p.aVenda)
      .every((p) => _detalhes.containsKey(p.id));

  @override
  bool get disponivel => _disponivel;

  /// A loja pode não responder na abertura (sem internet, por exemplo): ela
  /// é consultada de novo quando a tela da loja abre ou numa compra. Uma
  /// consulta de cada vez.
  @override
  Future<void> iniciar() {
    if (_completa) return Future.value();
    return _consulta ??= _consultar().whenComplete(() {
      _consulta = null;
      notifyListeners();
    });
  }

  Future<void> _consultar() async {
    _assinatura ??= _iap.purchaseStream.listen(
      // Uma lista de cada vez: dois avisos da mesma compra não podem correr
      // juntos e entregar em dobro.
      (compras) => _fila = _fila.then((_) => _recebidas(compras)),
      onError: (Object _) {},
    );
    try {
      if (!await _iap.isAvailable().timeout(esperaProdutos)) return;
      final resposta = await _iap
          .queryProductDetails({
            for (final p in Produto.values) p.idNaLoja(appStore: !_android),
          })
          .timeout(esperaProdutos);
      for (final d in resposta.productDetails) {
        _detalhes[Produto.idDoJogo(d.id)] = d;
      }
      _disponivel = _detalhes.isNotEmpty;
      // No Android, um Pix aprovado com o jogo fechado só aparece consultando
      // as compras. No iPhone o StoreKit já reenvia sozinho, e restaurar
      // pediria login à toa.
      if (_disponivel && _android && !_comprasConsultadas) {
        await _iap.restorePurchases();
        _comprasConsultadas = true;
      }
    } catch (_) {
      _disponivel = _detalhes.isNotEmpty;
    }
  }

  @override
  String preco(Produto produto) =>
      _detalhes[produto.id]?.price ?? produto.precoBase;

  @override
  Future<ResultadoCompra> comprar(Produto produto) async {
    if (!_detalhes.containsKey(produto.id)) await iniciar();
    final detalhes = _detalhes[produto.id];
    if (detalhes == null) {
      return _falhou(produto, 'sem_produto', ResultadoCompra.indisponivel);
    }
    // Uma tentativa anterior ainda esperando (a tela dela fechou) acaba aqui.
    _termina(produto.id, ResultadoCompra.cancelada);
    final resultado = await _paga(produto, detalhes);
    if (resultado != null) return resultado;
    // Este produto já foi pago e a compra não foi finalizada na App Store:
    // ela é entregue agora, sem cobrar de novo. Se já tinha sido entregue,
    // finalizar basta para poder comprar outra.
    if (await _entregaAberta(produto)) return ResultadoCompra.ok;
    return await _paga(produto, detalhes) ??
        _falhou(produto, _compraAberta, ResultadoCompra.erro);
  }

  /// O StoreKit 2 não vende um produto que tem compra sem finalizar.
  static const _compraAberta = 'storekit_duplicate_product_object';

  /// Abre o pagamento da loja; null quando a App Store ainda guarda uma compra
  /// anterior de [produto] ([_compraAberta]).
  Future<ResultadoCompra?> _paga(
    Produto produto,
    ProductDetails detalhes,
  ) async {
    final espera = _esperando[produto.id] = Completer<ResultadoCompra>();
    final param = PurchaseParam(productDetails: detalhes);
    try {
      // No Android a compra é consumida por nós, depois da entrega: o
      // consumo automático se perde se o jogo fechar antes de um Pix cair.
      // O StoreKit exige o automático.
      final iniciou = produto.consumivel
          ? await _iap.buyConsumable(
              purchaseParam: param,
              autoConsume: !_android,
            )
          : await _iap.buyNonConsumable(purchaseParam: param);
      if (!iniciou) {
        _termina(
          produto.id,
          _falhou(produto, 'nao_iniciou', ResultadoCompra.erro),
        );
      } else if (!_android && !espera.isCompleted) {
        // No StoreKit 2 a compra já terminou quando a chamada volta, e a
        // resposta está no fluxo. Se ela não vier, o botão não pode ficar
        // girando; uma resposta atrasada ainda é entregue.
        _limites[produto.id]?.cancel();
        _limites[produto.id] = Timer(esperaAppStore, () {
          if (identical(_esperando[produto.id], espera)) {
            _termina(
              produto.id,
              _falhou(produto, 'sem_resposta', ResultadoCompra.erro),
            );
          }
        });
      }
    } catch (e) {
      final motivo = _motivo(e);
      if (!_android && motivo == _compraAberta) {
        _esperando.remove(produto.id);
        return null;
      }
      // Fechar o login da App Store chega como exceção, mas é escolha do
      // jogador, não falha.
      _termina(
        produto.id,
        motivo == 'userCancelled'
            ? ResultadoCompra.cancelada
            : _falhou(produto, motivo, ResultadoCompra.erro),
      );
    }
    return espera.future;
  }

  /// Entrega e finaliza o que a App Store ainda guarda de [produto]. Diz se
  /// algo foi entregue agora.
  Future<bool> _entregaAberta(Produto produto) async {
    var entregue = false;
    try {
      for (final compra in await _comprasAbertas().timeout(esperaAppStore)) {
        if (Produto.idDoJogo(compra.productID) != produto.id) continue;
        // Na mesma fila do fluxo, que pode estar trazendo a mesma compra.
        await (_fila = _fila.then((_) async {
          final nova = !_jaEntregue(produto, compra);
          await _recebidas([compra]);
          if (nova && _jaEntregue(produto, compra)) entregue = true;
        }));
      }
    } catch (_) {
      // Não achou ou não entregou: quem chamou tenta o pagamento de novo.
    }
    return entregue;
  }

  /// Registra por que a compra falhou (a tela só diz para tentar de novo).
  ResultadoCompra _falhou(
    Produto produto,
    String motivo,
    ResultadoCompra resultado,
  ) {
    aoFalhar?.call(produto, motivo);
    return resultado;
  }

  /// O código do erro, sem o texto que vem depois.
  static String _motivo(Object erro) {
    final texto = erro is PlatformException
        ? erro.code
        : erro.runtimeType.toString();
    final codigo =
        RegExp(r'^.*?Code=-?\d+').stringMatch(texto) ??
        texto.split('(').first.trim();
    return codigo.length > 100 ? codigo.substring(0, 100) : codigo;
  }

  /// No iPhone a App Store é consultada antes (AppStore.sync): ela pode pedir
  /// o login e traz as compras da conta, não só as que o aparelho lembra. É o
  /// que a revisão da Apple espera de "Restaurar compras" (regra 3.1.1).
  @override
  Future<void> restaurar() async {
    // As compras voltam pelo fluxo, que precisa estar sendo ouvido.
    if (_assinatura == null) await iniciar();
    if (!_android) {
      await (_sincroniza ??
          () => _iap
              .getPlatformAddition<InAppPurchaseStoreKitPlatformAddition>()
              .sync())();
    }
    await _iap.restorePurchases();
    // Espera a entrega do que chegou, para o "pronto" ser verdade.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    Future<void> fila;
    do {
      fila = _fila;
      await fila;
    } while (!identical(fila, _fila));
  }

  Future<void> _recebidas(List<PurchaseDetails> compras) async {
    for (final compra in compras) {
      try {
        await _processa(compra);
      } catch (_) {
        // A compra sem confirmação volta na próxima consulta.
        _termina(Produto.idDoJogo(compra.productID), ResultadoCompra.erro);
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
    if (compra.productID.isEmpty) {
      // Quando a resposta do Google Play não traz compra (cancelada, item já
      // comprado...), o plugin avisa sem produto. A loja vende uma coisa por
      // vez, então é sobre o que estiver esperando.
      for (final id in _esperando.keys.toList()) {
        _termina(
          id,
          compra.status == PurchaseStatus.canceled
              ? ResultadoCompra.cancelada
              : ResultadoCompra.erro,
        );
      }
      return;
    }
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
              !_jaEntregue(produto, compra);
          if (nova) aoComprar?.call(produto);
          await Entrega.aplicar(
            carteira,
            produto,
            compraId: _idDaCompra(compra),
          );
        }
        if (!_android) {
          // Finaliza antes do "pronto": até lá o StoreKit não vende o mesmo
          // produto de novo. Já foi entregue, então demora ou falha aqui não
          // é erro (a App Store manda a compra outra vez).
          try {
            await _confirma(compra, produto).timeout(esperaFinalizar);
          } catch (_) {}
          _termina(id, ResultadoCompra.ok);
          return;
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

  bool _jaEntregue(Produto produto, PurchaseDetails compra) =>
      produto.consumivel
      ? carteira.compraEntregue(_idDaCompra(compra))
      : carteira.possui(produto.id);

  /// No Android o token vale quando o número do pedido ainda não existe; no
  /// iPhone o "token" é o recibo do app, igual para várias compras.
  static String _idDaCompra(PurchaseDetails compra) {
    final id = compra.purchaseID;
    if (id != null && id.isNotEmpty) return id;
    return compra.verificationData.serverVerificationData;
  }

  /// Avisa a loja da entrega; sem isso o Google estorna em 3 dias.
  Future<void> _confirma(PurchaseDetails compra, Produto? produto) async {
    if (_android && (produto?.consumivel ?? false)) {
      // Consumir também confirma e libera comprar de novo.
      await _iap
          .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
          .consumePurchase(compra);
      return;
    }
    await _encerra(compra);
  }

  /// As compras que a App Store ainda guarda sem finalizar.
  static Future<List<PurchaseDetails>> _abertasNaAppStore() async => [
    for (final t in await SK2Transaction.unfinishedTransactions())
      SK2PurchaseDetails(
        productID: t.productId,
        purchaseID: t.id,
        verificationData: PurchaseVerificationData(
          localVerificationData: t.jsonRepresentation ?? '',
          serverVerificationData: t.receiptData ?? '',
          source: 'app_store',
        ),
        transactionDate: t.purchaseDate,
        status: PurchaseStatus.purchased,
      ),
  ];

  Future<void> _encerra(PurchaseDetails compra) async {
    if (compra.pendingCompletePurchase) await _iap.completePurchase(compra);
  }

  void _termina(String id, ResultadoCompra resultado) {
    _limites.remove(id)?.cancel();
    final espera = _esperando.remove(id);
    if (espera != null && !espera.isCompleted) espera.complete(resultado);
  }

  @override
  void dispose() {
    _assinatura?.cancel();
    for (final t in _limites.values) {
      t.cancel();
    }
    super.dispose();
  }
}
