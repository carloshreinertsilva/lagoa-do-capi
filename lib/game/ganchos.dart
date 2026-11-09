/// Pontos de ligação do jogo com anúncios e loja. Com todos nulos, o jogo
/// funciona e o cartão de derrota só oferece "Tentar de novo".
///
/// Em modo (desafio, duelo) nenhum destes é chamado.
class Ganchos {
  const Ganchos({
    this.videoContinuar,
    this.comprarContinuar,
    this.aoSairDaFase,
  });

  static const jogadasPorVideo = 3, jogadasPorPacote = 5;

  /// Mostra o vídeo; true se foi assistido até o fim. Dá [jogadasPorVideo]
  /// jogadas, uma vez por tentativa.
  final Future<bool> Function()? videoContinuar;

  /// Gasta um item de pacote (ou compra); true se deu certo. Dá
  /// [jogadasPorPacote] jogadas a cada item.
  final Future<bool> Function()? comprarContinuar;

  /// Chamado quando o jogador sai de uma fase terminada, antes de ir para a
  /// próxima ou para o mapa: é a vez do intersticial.
  final Future<void> Function(int fase)? aoSairDaFase;
}
