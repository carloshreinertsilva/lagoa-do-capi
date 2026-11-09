import 'package:flutter_test/flutter_test.dart';
import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/core/rng.dart';
import 'package:capimatch/core/robo.dart';

void main() {
  test('todas as fases geram uma lagoa jogável e têm meta', () {
    for (var n = 1; n <= Fases.total; n++) {
      final f = Fases.numero(n);
      final l = Lagoa.nova(f.config);
      expect(l.trocasValidas(), isNotEmpty, reason: 'fase $n');
      expect(
        f.metaPontos != null ||
            f.metaFilhotes != null ||
            f.limparLodo ||
            f.coletarTipo != null,
        isTrue,
        reason: 'fase $n',
      );
      expect(f.jogadas, greaterThanOrEqualTo(9), reason: 'fase $n');
      expect(
        l.filhotesNoTabuleiro,
        f.config.filhotes.length,
        reason: 'filhotes em casas distintas, fase $n',
      );
    }
  });

  test('a fase é igual toda vez', () {
    final a = Lagoa.nova(Fases.numero(17).config);
    final b = Lagoa.nova(Fases.numero(17).config);
    for (var r = 0; r < Lagoa.h; r++) {
      for (var c = 0; c < Lagoa.w; c++) {
        expect(a.cel[r][c]?.tipo, b.cel[r][c]?.tipo);
      }
    }
  });

  test('o robô vence as primeiras fases na maioria das vezes', () {
    for (final n in [1, 2, 3]) {
      final f = Fases.numero(n);
      var v = 0;
      for (var k = 0; k < 10; k++) {
        final l = Lagoa.nova(f.config), s = SorteioSeed(k + 1);
        var u = 0;
        while (u < f.jogadas && !f.venceu(l)) {
          final t = melhorJogada(l, s, 3, fase: f)!;
          l.troca(t.a, t.b);
          u++;
        }
        if (f.venceu(l)) v++;
      }
      expect(v, greaterThanOrEqualTo(8), reason: 'fase $n');
    }
  });
}
