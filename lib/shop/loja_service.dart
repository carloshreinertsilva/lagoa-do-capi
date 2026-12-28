import 'package:flutter/foundation.dart';

import 'carteira.dart';
import 'loja_stub.dart' if (dart.library.io) 'loja_play.dart' as impl;
import 'produtos.dart';

enum ResultadoCompra { ok, cancelada, pendente, erro, indisponivel }

/// Vende [Produto]s e os entrega na [Carteira] por [Entrega]. Google Play no
/// Android, App Store no iPhone, um simulador em depuração e nos testes.
abstract class LojaService extends ChangeNotifier {
  LojaService(this.carteira);

  final Carteira carteira;

  /// Avisado a cada compra nova entregue (não as restauradas), inclusive um
  /// Pix aprovado depois, com o jogo fechado. Serve ao registro.
  void Function(Produto produto)? aoComprar;

  /// Avisado quando uma compra falha, com o código do motivo. Cancelar não
  /// conta. Serve ao registro.
  void Function(Produto produto, String motivo)? aoFalhar;

  bool get disponivel;

  /// Começa a ouvir as compras, inclusive as que terminaram com o jogo
  /// fechado (um Pix aprovado depois).
  Future<void> iniciar();

  /// O preço da loja, na moeda do jogador, quando já se sabe.
  String preco(Produto produto) => produto.precoBase;

  Future<ResultadoCompra> comprar(Produto produto);

  /// Traz de volta as compras únicas (celular novo, jogo reinstalado).
  Future<void> restaurar();

  /// A loja real no Android e no iOS; null na web e nos testes.
  static LojaService? daPlataforma(Carteira carteira) =>
      impl.criaLojaDaPlataforma(carteira);
}

/// Sem loja (a web publicada).
class SemLoja extends LojaService {
  SemLoja(super.carteira);

  @override
  bool get disponivel => false;

  @override
  Future<void> iniciar() async {}

  @override
  Future<ResultadoCompra> comprar(Produto produto) async =>
      ResultadoCompra.indisponivel;

  @override
  Future<void> restaurar() async {}
}

/// Depuração e testes: toda compra passa na hora e "Restaurar compras" reenvia
/// as compras únicas, como a loja de verdade.
class LojaSimulada extends LojaService {
  LojaSimulada(super.carteira);

  var _compras = 0;
  final _unicas = <Produto, String>{};

  @override
  bool get disponivel => true;

  @override
  Future<void> iniciar() async {}

  @override
  Future<ResultadoCompra> comprar(Produto produto) async {
    final id = 'simulada-${_compras++}';
    await Entrega.aplicar(carteira, produto, compraId: id);
    if (!produto.consumivel) _unicas[produto] = id;
    aoComprar?.call(produto);
    notifyListeners();
    return ResultadoCompra.ok;
  }

  @override
  Future<void> restaurar() async {
    for (final e in _unicas.entries) {
      await Entrega.aplicar(carteira, e.key, compraId: e.value);
    }
    notifyListeners();
  }
}
