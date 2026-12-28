import 'package:capimatch/core/fases.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/gente.dart';

/// Quem só enxerga o tabuleiro precisa conseguir vencer. A fase 6 já saiu
/// pedindo 19.800 pontos, porque a meta vinha do placar do robô.
void main() {
  double vitorias(int n) {
    final f = Fases.numero(n);
    var v = 0;
    for (var k = 0; k < 60; k++) {
      if (partida(f, n * 9000 + k, 0.5).$1) v++;
    }
    return v / 60;
  }

  test('o começo do jogo é fácil para gente', () {
    for (var n = 1; n <= 8; n++) {
      expect(vitorias(n), greaterThan(0.6), reason: 'fase $n');
    }
  });

  test('toda fase de pontos ou só de coleta é possível para gente', () {
    for (var n = 9; n <= Fases.total; n++) {
      final f = Fases.numero(n);
      final soColeta = f.coletarTipo != null && f.metaFilhotes == null;
      if (f.metaPontos == null && !soColeta) continue;
      expect(vitorias(n), greaterThan(0.1), reason: 'fase $n');
    }
  });
}
