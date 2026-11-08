/// Gerador de números de 32 bits, igual no celular e na web.
///
/// O `Random` do Dart não garante a mesma sequência nas duas plataformas, e
/// o servidor (Dart compilado para JavaScript) precisa refazer cada partida
/// exatamente. Por isso as contas aqui são feitas em pedaços de 16 bits, que
/// cabem sem perda nos números da web.
abstract final class Rng32 {
  static const mascara = 0xFFFFFFFF;

  static int mult(int a, int b) {
    final x = a & mascara, y = b & mascara;
    final xb = x & 0xFFFF, xa = (x >>> 16) & 0xFFFF;
    final yb = y & 0xFFFF, ya = (y >>> 16) & 0xFFFF;
    final baixo = xb * yb;
    final meio = (xa * yb + xb * ya) & 0xFFFF;
    return (baixo + meio * 65536) & mascara;
  }

  /// Avança o [estado] e devolve (novo estado, número sorteado).
  static (int, int) proximo(int estado) {
    final s = (estado + 0x6D2B79F5) & mascara;
    var t = mult(s ^ (s >>> 15), 1 | s);
    t = ((t + mult(t ^ (t >>> 7), 61 | t)) & mascara) ^ t;
    return (s, (t ^ (t >>> 14)) & mascara);
  }
}

/// Sorteios do robô e da geração de fases: número entre 0 e 1.
class SorteioSeed {
  SorteioSeed(int seed) : _s = seed & Rng32.mascara;
  int _s;

  double proximo() {
    final (s, v) = Rng32.proximo(_s);
    _s = s;
    return v / 4294967296;
  }

  int ate(int n) => (proximo() * n).floor();
}
