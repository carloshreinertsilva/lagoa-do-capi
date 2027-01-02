/// Quando um anúncio pode aparecer. Nunca há banner nem nada durante a
/// partida; só existem dois tipos:
///
/// * Vídeo com recompensa, sempre escolha do jogador.
/// * Intersticial, só na passagem entre fases ou no "Tentar de novo",
///   com intervalo mínimo.
///
/// Qualquer anúncio de tela cheia (inclusive o vídeo que o jogador escolheu
/// ver) zera o relógio do intersticial.
class AdPolicy {
  const AdPolicy({
    this.intervaloMinimo = const Duration(minutes: 2),
    this.intervaloTentarDeNovo = const Duration(minutes: 1),
    this.primeiraFase = 6,
    this.carenciaDaSessao = const Duration(minutes: 2),
  });

  /// Entre um anúncio de tela cheia e o intersticial da troca de fase.
  final Duration intervaloMinimo;

  /// O mesmo, para o intersticial do "Tentar de novo".
  final Duration intervaloTentarDeNovo;

  /// Nenhum intersticial antes desta fase.
  final int primeiraFase;

  /// Nenhum intersticial nos primeiros minutos depois de abrir o jogo.
  final Duration carenciaDaSessao;

  bool podeIntersticial({
    required DateTime agora,
    required int faseConcluida,
    required DateTime inicioDaSessao,
    DateTime? ultimoTelaCheia,
    bool semAnuncios = false,
    bool tentarDeNovo = false,
  }) {
    if (semAnuncios) return false;
    if (faseConcluida < primeiraFase) return false;
    if (agora.difference(inicioDaSessao) < carenciaDaSessao) return false;
    if (ultimoTelaCheia != null &&
        agora.difference(ultimoTelaCheia) <
            (tentarDeNovo ? intervaloTentarDeNovo : intervaloMinimo)) {
      return false;
    }
    return true;
  }
}
