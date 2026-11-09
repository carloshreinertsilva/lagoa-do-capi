import '../services/colecao.dart';
import 'carteira.dart';

/// A [Colecao] que também conhece os chapéus comprados com estrelas, do
/// pacote e do passe.
class ColecaoLoja extends Colecao {
  ColecaoLoja(super.progresso, super.p, this.carteira) {
    carteira.addListener(notifyListeners);
  }

  final Carteira carteira;

  @override
  bool liberado(Chapeu c) => carteira.temChapeu(c.id) || super.liberado(c);

  @override
  void dispose() {
    carteira.removeListener(notifyListeners);
    super.dispose();
  }
}
