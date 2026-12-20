/// Qualidade gráfica em três níveis. Começa na alta e desce sozinha quando o
/// aparelho engasga; sobe de novo devagar se ele se recuperar.
enum Qualidade {
  alta(particulas: 1, brilhos: 1, sombras: true, animacoes: true),
  media(particulas: 0.6, brilhos: 0.55, sombras: false, animacoes: true),
  baixa(particulas: 0.3, brilhos: 0, sombras: false, animacoes: false);

  const Qualidade({
    required this.particulas,
    required this.brilhos,
    required this.sombras,
    required this.animacoes,
  });

  /// Fração do pool de partículas em uso.
  final double particulas;

  /// Intensidade dos brilhos aditivos.
  final double brilhos;

  /// Sombras desfocadas de painéis e botões.
  final bool sombras;

  /// Animações contínuas do kit (respiro, flutuar, cenário).
  final bool animacoes;

  static Qualidade porNome(String? nome) =>
      values.firstWhere((q) => q.name == nome, orElse: () => alta);
}

/// Decide o nível a partir de janelas de quadros medidos. Puro, para testar
/// sem Flutter: quem mede é o `MonitorQuadros`.
///
/// * Uma janela é "ruim" com mais de [limiteRuim] de quadros lentos e "boa"
///   com menos de [limiteBom].
/// * [janelasParaDescer] janelas ruins seguidas descem um nível.
/// * [janelasParaSubir] janelas boas seguidas sobem um nível (bem mais
///   devagar, para não ficar indo e voltando).
class ControladorQualidade {
  ControladorQualidade({
    this.nivel = Qualidade.alta,
    this.limiteRuim = 0.12,
    this.limiteBom = 0.02,
    this.janelasParaDescer = 2,
    this.janelasParaSubir = 12,
    this.minimoDeQuadros = 60,
  });

  Qualidade nivel;
  final double limiteRuim, limiteBom;
  final int janelasParaDescer, janelasParaSubir;

  /// Janelas com menos quadros que isto (tela parada) não contam.
  final int minimoDeQuadros;

  int _ruins = 0, _boas = 0;

  /// Registra uma janela; devolve o nível novo quando ele muda.
  Qualidade? registra({required int quadros, required int lentos}) {
    if (quadros < minimoDeQuadros) return null;
    final fracao = lentos / quadros;
    if (fracao > limiteRuim) {
      _ruins++;
      _boas = 0;
      if (_ruins >= janelasParaDescer && nivel != Qualidade.baixa) {
        _ruins = 0;
        return nivel = Qualidade.values[nivel.index + 1];
      }
    } else if (fracao < limiteBom) {
      _boas++;
      _ruins = 0;
      if (_boas >= janelasParaSubir && nivel != Qualidade.alta) {
        _boas = 0;
        return nivel = Qualidade.values[nivel.index - 1];
      }
    } else {
      _ruins = 0;
      _boas = 0;
    }
    return null;
  }
}
