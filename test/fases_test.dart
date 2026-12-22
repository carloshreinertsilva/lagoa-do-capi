import 'package:flutter_test/flutter_test.dart';
import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/core/rng.dart';
import 'package:capimatch/core/robo.dart';

/// Quantas partidas o robô vence em [partidas].
int vitorias(Fase f, int partidas, {int base = 1}) {
  var v = 0;
  for (var k = 0; k < partidas; k++) {
    final l = Lagoa.nova(f.config), s = SorteioSeed(base + k);
    var u = 0;
    while (u < f.jogadas && !f.venceu(l)) {
      final t = melhorJogada(l, s, 3, fase: f)!;
      l.troca(t.a, t.b);
      u++;
    }
    if (f.venceu(l)) v++;
  }
  return v;
}

void main() {
  test('são 300 fases, todas com lagoa jogável e meta', () {
    expect(Fases.total, 300);
    for (var n = 1; n <= Fases.total; n++) {
      final f = Fases.numero(n);
      final l = Lagoa.nova(f.config);
      expect(l.trocasValidas(), isNotEmpty, reason: 'fase $n');
      expect(
        f.metaPontos != null ||
            f.metaFilhotes != null ||
            f.limparLodo ||
            f.quebrarTroncos ||
            f.limparAguape ||
            f.coletarTipo != null,
        isTrue,
        reason: 'fase $n',
      );
      expect(f.jogadas, inInclusiveRange(9, 40), reason: 'fase $n');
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
      expect(vitorias(Fases.numero(n), 10), greaterThanOrEqualTo(8));
    }
  });

  test('nenhuma fase é impossível', () {
    for (var n = 1; n <= Fases.total; n++) {
      expect(vitorias(Fases.numero(n), 12), greaterThan(0), reason: 'fase $n');
    }
  });

  test('as primeiras fases têm 4 frutas e depois entram as 5', () {
    final tipos = <int>{};
    final l = Lagoa.nova(Fases.numero(1).config);
    for (final linha in l.cel) {
      tipos.addAll(linha.map((p) => p!.tipo));
    }
    expect(tipos, {0, 1, 2, 3});
    expect(Fases.numero(Fases.ultimaCom4Frutas).config.tipos, 4);
    expect(Fases.numero(Fases.ultimaCom4Frutas + 1).config.tipos, 5);
  });

  test('as metas variam e o dente de serra se repete', () {
    final fases = [for (var n = 1; n <= Fases.total; n++) Fases.numero(n)];
    expect(fases.any((f) => f.metaPontos != null), isTrue);
    expect(fases.any((f) => f.metaFilhotes != null && !f.limparLodo), isTrue);
    expect(fases.any((f) => f.limparLodo && f.metaFilhotes == null), isTrue);
    expect(fases.any((f) => f.coletarTipo != null), isTrue);
    expect(
      fases.any((f) => f.coletarTipo != null && f.metaFilhotes != null),
      isTrue,
    );
    expect(
      fases.any((f) => f.quebrarTroncos && f.metaFilhotes != null),
      isTrue,
    );
    expect(fases.any((f) => f.limparAguape && !f.quebrarTroncos), isTrue);
    expect(fases.any((f) => f.limparAguape && f.quebrarTroncos), isTrue);
    expect(fases[10].dificuldade, Dificuldade.dificil);
    expect(fases[11].dificuldade, Dificuldade.alivio);
    // O dente de serra segue depois da 100 (a 101 apresenta os troncos).
    expect(fases[106].dificuldade, Dificuldade.dificil);
    expect(fases[107].dificuldade, Dificuldade.alivio);
    expect(fases[298].dificuldade, Dificuldade.dificil);
    expect(fases[299].dificuldade, Dificuldade.alivio);
  });

  group('banco de sementes', () {
    test('toda fase tem 2 ou mais sementes distintas', () {
      for (var n = 1; n <= Fases.total; n++) {
        final s = Fases.numero(n).sementes;
        expect(s.length, greaterThanOrEqualTo(2), reason: 'fase $n');
        expect(s.toSet().length, s.length, reason: 'fase $n');
      }
    });

    test('a primeira semente é a da fase e a ajuda mantém as metas', () {
      final f = Fases.numero(20);
      expect(f.sementes.first, f.config.seed);
      final g = f.facilitada(1);
      expect(g.config.seed, f.sementes[1]);
      expect(g.jogadas, f.jogadas);
      expect(g.metaFilhotes, f.metaFilhotes);
      expect(g.metaPontos, f.metaPontos);
      expect(g.config.lodo, f.config.lodo);
      expect(g.config.filhotes, f.config.filhotes);
      expect(f.facilitada(99).config.seed, f.sementes.last);
    });

    test('a ajuda só cresce a cada 2 derrotas', () {
      expect([0, 1, 2, 3, 4].map(Fases.nivelDeAjuda), [0, 0, 1, 1, 2]);
    });

    test('a semente mais fácil não fica pior que a normal nas difíceis', () {
      var normal = 0, facil = 0;
      for (var n = 11; n <= Fases.total; n += 18) {
        final f = Fases.numero(n);
        normal += vitorias(f, 24, base: 500);
        facil += vitorias(f.facilitada(9), 24, base: 500);
      }
      expect(facil, greaterThanOrEqualTo(normal));
    });
  });

  group('barra de vitórias', () {
    test('entrega os especiais conforme a barra, longe dos filhotes', () {
      final f = Fases.numero(9);
      expect(Fases.presentes(f, 0), isEmpty);
      expect(Fases.presentes(f, 2).map((p) => p.especial), [
        Especial.linhaH,
        Especial.pa,
      ]);
      expect(Fases.presentes(f, 9).length, 3);
      for (var n = 1; n <= Fases.total; n++) {
        final g = Fases.numero(n);
        for (final p in Fases.presentes(g, 3)) {
          expect(g.config.filhotes, isNot(contains(p.pos)), reason: 'fase $n');
          expect(
            [for (final t in g.config.troncos) t.pos, ...g.config.aguape],
            isNot(contains(p.pos)),
            reason: 'fase $n',
          );
        }
      }
    });
  });

  test('fases 101 a 300: jogadas e metas sem estourar', () {
    for (var n = 101; n <= Fases.total; n++) {
      final f = Fases.numero(n);
      expect(f.jogadas, inInclusiveRange(9, 34), reason: 'fase $n');
      expect(f.sementes.first, f.config.seed, reason: 'fase $n');
      if (f.metaPontos != null) {
        expect(f.metaPontos, lessThan(15000), reason: 'fase $n');
      }
      if (f.coletarQtd != null) {
        expect(f.coletarQtd, lessThanOrEqualTo(80), reason: 'fase $n');
      }
      expect(f.config.troncos.length, lessThanOrEqualTo(15), reason: 'fase $n');
      expect(f.config.aguape.length, lessThanOrEqualTo(8), reason: 'fase $n');
    }
  });

  test('ferramentas são prêmio fixo a cada 5 fases', () {
    expect(Fases.premio(4), isNull);
    expect(Fases.premio(5), Ferramenta.martelo);
    expect(Fases.premio(10), Ferramenta.pa);
    expect(Fases.premio(15), Ferramenta.redemoinho);
    expect(Fases.premio(20), Ferramenta.martelo);
  });

  test('modos trocam semente e jogadas sem mexer na fase salva', () {
    final f = Fases.numero(30);
    final m = f.variante(semente: 12345, jogadas: 11);
    expect(m.config.seed, 12345);
    expect(m.jogadas, 11);
    expect(f.jogadas, isNot(0));
    expect(Fases.numero(30).config.seed, f.config.seed);
  });
}
