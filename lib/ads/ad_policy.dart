/// Quando um anúncio pode aparecer. Nunca há banner nem nada durante a
/// partida; só existem dois tipos:
///
/// * Vídeo com recompensa, sempre escolha do jogador.
/// * Intersticial, só na passagem entre fases, com intervalo longo.
///
/// Qualquer anúncio de tela cheia (inclusive o vídeo que o jogador escolheu
/// ver) zera o relógio do intersticial.
class AdPolicy {
  const AdPolicy({
    this.intervaloMinimo = const Duration(minutes: 6),
    this.primeiraFase = 6,
    this.carenciaDaSessao = const Duration(minutes: 5),
  });

  final Duration intervaloMinimo;

  /// Nenhum intersticial antes de vencer esta fase.
  final int primeiraFase;

  /// Nenhum intersticial nos primeiros minutos depois de abrir o jogo.
  final Duration carenciaDaSessao;

  bool podeIntersticial({
    required DateTime agora,
    required int faseConcluida,
    required DateTime inicioDaSessao,
    DateTime? ultimoTelaCheia,
    bool semAnuncios = false,
  }) {
    if (semAnuncios) return false;
    if (faseConcluida < primeiraFase) return false;
    if (agora.difference(inicioDaSessao) < carenciaDaSessao) return false;
    if (ultimoTelaCheia != null &&
        agora.difference(ultimoTelaCheia) < intervaloMinimo) {
      return false;
    }
    return true;
  }
}
