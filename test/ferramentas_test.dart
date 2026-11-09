import 'package:flutter_test/flutter_test.dart';
import 'package:capimatch/core/lagoa.dart';

Lagoa _lagoa({
  List<Pos> filhotes = const [],
  List<Presente> presentes = const [],
  int seed = 321,
  int tipos = Lagoa.tipos,
}) => Lagoa.nova(
  ConfigLagoa(
    seed: seed,
    filhotes: filhotes,
    presentes: presentes,
    tipos: tipos,
  ),
);

/// O que a ferramenta tira de verdade no primeiro passo.
List<CelaLimpa> _limpas(Resultado r) => (r.passos.first as Limpeza).celas;

void main() {
  test('sem configurar, continua com 5 frutas', () {
    expect(const ConfigLagoa(seed: 1).tipos, Lagoa.tipos);
    expect(_lagoa().nTipos, Lagoa.tipos);
  });

  test('com 4 frutas, nenhuma quinta entra nem depois das jogadas', () {
    final l = _lagoa(tipos: 4);
    for (var i = 0; i < 20; i++) {
      final t = l.trocasValidas().first;
      l.troca(t.a, t.b);
    }
    for (final linha in l.cel) {
      for (final p in linha) {
        expect(p!.tipo, lessThan(4));
      }
    }
    expect(l.copia().nTipos, 4);
  });

  test('presentes viram especiais sem mudar a fruta da casa', () {
    final antes = _lagoa();
    final l = _lagoa(
      presentes: const [
        Presente(Pos(6, 1), Especial.linhaH),
        Presente(Pos(6, 3), Especial.pa),
      ],
    );
    expect(l.cel[6][1]!.especial, Especial.linhaH);
    expect(l.cel[6][3]!.especial, Especial.pa);
    expect(l.cel[6][1]!.tipo, antes.cel[6][1]!.tipo);
    expect(l.cel[6][1]!.id, antes.cel[6][1]!.id);
  });

  test('presente em cima de filhote é ignorado', () {
    final l = _lagoa(
      filhotes: const [Pos(6, 1)],
      presentes: const [Presente(Pos(6, 1), Especial.pa)],
    );
    expect(l.cel[6][1]!.eFilhote, isTrue);
  });

  group('ferramentas', () {
    test('Martelo limpa a linha toda', () {
      final l = _lagoa();
      final r = l.ferramenta(Ferramenta.martelo, const Pos(3, 2))!;
      final linhas = _limpas(r).map((x) => x.pos.r).toSet();
      expect(linhas, {3});
      expect(_limpas(r).length, Lagoa.w);
    });

    test('Pá limpa as casas em volta, respeitando a borda', () {
      final meio = _lagoa().ferramenta(Ferramenta.pa, const Pos(3, 3))!;
      expect(_limpas(meio).length, 9);
      final canto = _lagoa().ferramenta(Ferramenta.pa, const Pos(0, 0))!;
      expect(_limpas(canto).length, 4);
    });

    test('Redemoinho limpa todas as frutas iguais à tocada', () {
      final l = _lagoa();
      final tipo = l.cel[4][4]!.tipo;
      final qtd = l.cel.fold(
        0,
        (n, x) => n + x.where((p) => p!.tipo == tipo).length,
      );
      final r = l.ferramenta(Ferramenta.redemoinho, const Pos(4, 4))!;
      expect(_limpas(r).length, qtd);
      expect(_limpas(r).every((x) => x.tipo == tipo), isTrue);
    });

    test('não age em filhote, poupa filhote da área e não gasta jogada', () {
      final l = _lagoa(filhotes: const [Pos(5, 3)]);
      expect(l.ferramenta(Ferramenta.pa, const Pos(5, 3)), isNull);
      expect(l.log, isEmpty);
      final r = l.ferramenta(Ferramenta.martelo, const Pos(5, 2))!;
      expect(_limpas(r).length, Lagoa.w - 1);
      expect(l.filhotesNoTabuleiro + l.resgatados, 1);
    });

    test('refazer com ferramentas dá o mesmo resultado', () {
      const cfg = ConfigLagoa(seed: 99, filhotes: [Pos(6, 2)]);
      final l = Lagoa.nova(cfg);
      for (var i = 0; i < 12; i++) {
        final t = l.trocasValidas().first;
        l.troca(t.a, t.b);
        if (i == 3) l.ferramenta(Ferramenta.martelo, const Pos(2, 2));
        if (i == 7) l.ferramenta(Ferramenta.redemoinho, const Pos(1, 1));
      }
      final r = Lagoa.refaz(cfg, l.log)!;
      expect(r.pontos, l.pontos);
      expect(r.resgatados, l.resgatados);
      for (var a = 0; a < Lagoa.h; a++) {
        for (var b = 0; b < Lagoa.w; b++) {
          expect(r.cel[a][b]?.tipo, l.cel[a][b]?.tipo);
        }
      }
    });
  });
}
