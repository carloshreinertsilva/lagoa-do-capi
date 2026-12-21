import 'dart:convert';
import 'dart:io';

import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/core/rng.dart';
import 'package:capimatch/core/robo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/fases_foto.dart';

/// Lagoa com frutas em padrão sem trios: tipo (r + 2c) % 5. As casas
/// bloqueadas ficam vazias, como no motor.
Lagoa _lagoa(ConfigLagoa cfg) {
  final l = Lagoa.nova(cfg);
  for (var r = 0; r < Lagoa.h; r++) {
    for (var c = 0; c < Lagoa.w; c++) {
      l.cel[r][c] = l.bloqueada(r, c) || (l.cel[r][c]?.eFilhote ?? false)
          ? l.cel[r][c]
          : Peca(1000 + r * 10 + c, (r + 2 * c) % 5);
    }
  }
  return l;
}

void _poe(Lagoa l, int r, int c, int tipo) =>
    l.cel[r][c] = Peca(2000 + r * 10 + c, tipo);

/// Monta um trio no canto de cima à direita: trocar (0,6) com (1,6).
Troca _trioLonge(Lagoa l) {
  _poe(l, 0, 4, 3);
  _poe(l, 0, 5, 3);
  _poe(l, 0, 6, 0);
  _poe(l, 1, 6, 3);
  return const Troca(Pos(0, 6), Pos(1, 6));
}

List<String> _foto(Lagoa l) => [
  for (var r = 0; r < Lagoa.h; r++)
    [
      for (var c = 0; c < Lagoa.w; c++)
        l.tronco[r][c] > 0
            ? 'T${l.tronco[r][c]}'
            : l.aguape[r][c]
            ? 'A'
            : '${l.cel[r][c]?.tipo}',
    ].join(' '),
];

/// Toda casa livre tem peça; toda casa bloqueada está vazia.
void _confereCasas(Lagoa l) {
  for (var r = 0; r < Lagoa.h; r++) {
    for (var c = 0; c < Lagoa.w; c++) {
      expect(l.cel[r][c] == null, l.bloqueada(r, c), reason: 'casa ($r,$c)');
    }
  }
}

void main() {
  group('tronco', () {
    test('ocupa a casa: sem fruta, não troca e não entra em trocas', () {
      final l = Lagoa.nova(
        const ConfigLagoa(seed: 5, troncos: [Tronco(Pos(3, 3), 2)]),
      );
      expect(l.cel[3][3], isNull);
      expect(l.tronco[3][3], 2);
      expect(l.podeTrocar(const Pos(3, 3), const Pos(3, 4)), isFalse);
      expect(l.troca(const Pos(3, 3), const Pos(2, 3)), isNull);
      for (final t in l.trocasValidas()) {
        expect([t.a, t.b], isNot(contains(const Pos(3, 3))));
      }
      _confereCasas(l);
    });

    test('combinação vizinha tira uma camada; a segunda o quebra', () {
      final l = _lagoa(
        const ConfigLagoa(seed: 9, troncos: [Tronco(Pos(3, 1), 2)]),
      );
      // Linha 4: 4 4 _ e o 4 que falta embaixo, em (5,2).
      _poe(l, 4, 0, 4);
      _poe(l, 4, 1, 4);
      _poe(l, 4, 2, 0);
      _poe(l, 5, 2, 4);
      final res = l.troca(const Pos(4, 2), const Pos(5, 2));
      expect(res, isNotNull);
      final primeira = res!.passos.whereType<Limpeza>().first;
      expect(
        primeira.danos.map((d) => (d.pos, d.restam)),
        contains((const Pos(3, 1), 1)),
      );
      expect(l.tronco[3][1], lessThanOrEqualTo(1));
      _confereCasas(l);

      // Ferramenta direto no tronco: a Pá tira a última camada.
      if (l.tronco[3][1] == 1) {
        final r2 = l.ferramenta(Ferramenta.pa, const Pos(3, 1));
        expect(r2, isNotNull);
      }
      expect(l.tronco[3][1], 0);
      expect(l.troncosRestantes, 0);
      expect(l.cel[3][1], isNotNull, reason: 'a casa livre ganha fruta');
      _confereCasas(l);
    });

    test('leva só um golpe por limpeza, mesmo com dois motivos', () {
      final l = _lagoa(
        const ConfigLagoa(seed: 3, troncos: [Tronco(Pos(4, 3), 2)]),
      );
      // Martelo na linha 4 atinge o tronco e as frutas vizinhas dele.
      final res = l.ferramenta(Ferramenta.martelo, const Pos(4, 0))!;
      final danos = res.passos.whereType<Limpeza>().first.danos;
      expect(danos.where((d) => d.pos == const Pos(4, 3)).length, 1);
    });

    test('as frutas sobem por trás do tronco e entram pelo fundo', () {
      final l = _lagoa(
        const ConfigLagoa(seed: 21, troncos: [Tronco(Pos(2, 3), 2)]),
      );
      final antes = l.cel[6][3]!.id;
      // Martelo na linha 1: a coluna 3 perde a fruta de cima do tronco.
      final res = l.ferramenta(Ferramenta.martelo, const Pos(1, 0))!;
      final subida = res.passos.whereType<Subida>().first;
      final daColuna = subida.movimentos.where((m) => m.c == 3).toList();
      // A fruta de (3,3) passa por trás do tronco e vai para (1,3).
      expect(daColuna.first.de, 3);
      expect(daColuna.first.para, 1);
      expect(daColuna.any((m) => m.para == 2), isFalse);
      expect(subida.entradas.where((e) => e.c == 3).single.para, 7);
      expect(l.cel[5][3]!.id, antes, reason: 'subiu uma casa');
      expect(l.tronco[2][3], 2, reason: 'martelo na linha 1 não o atinge');
      _confereCasas(l);
    });

    test('o filhote é salvo na primeira casa livre embaixo do tronco', () {
      final l = Lagoa.nova(
        const ConfigLagoa(
          seed: 11,
          filhotes: [Pos(7, 3)],
          troncos: [Tronco(Pos(0, 3), 5)],
        ),
      );
      expect(l.topo(3), 1);
      l.coluna(3);
      expect(l.resgatados, 1);
      expect(
        l.tronco[0][3],
        inInclusiveRange(1, 4),
        reason: 'a bicada também golpeia o tronco, que segue lá',
      );
      _confereCasas(l);
    });
  });

  group('aguapé', () {
    test('cresce sobre uma fruta comum vizinha quando ninguém o quebra', () {
      final l = _lagoa(const ConfigLagoa(seed: 77, aguape: [Pos(7, 0)]));
      final t = _trioLonge(l);
      final antes = l.cel.map((x) => List.of(x)).toList();
      final res = l.troca(t.a, t.b)!;
      final cresceu = res.passos.whereType<Espalha>().toList();
      if (l.aguape[7][0]) {
        expect(cresceu, hasLength(1));
        final e = cresceu.single;
        expect(e.de, const Pos(7, 0));
        expect([const Pos(6, 0), const Pos(7, 1)], contains(e.para));
        expect(l.aguapeRestante, 2);
        final coberta = antes[e.para.r][e.para.c];
        expect(e.id, isNot(-1));
        expect(coberta == null || !coberta.eFilhote, isTrue);
      }
      _confereCasas(l);
    });

    test('não cresce na jogada em que um aguapé é destruído', () {
      final l = _lagoa(const ConfigLagoa(seed: 4, aguape: [Pos(3, 1)]));
      _poe(l, 4, 0, 4);
      _poe(l, 4, 1, 4);
      _poe(l, 4, 2, 0);
      _poe(l, 5, 2, 4);
      final res = l.troca(const Pos(4, 2), const Pos(5, 2))!;
      expect(res.passos.whereType<Espalha>(), isEmpty);
      expect(l.aguape[3][1], isFalse);
      expect(res.passos.whereType<Limpeza>().first.danos.single.aguape, isTrue);
    });

    test('nunca cobre filhote nem especial', () {
      final l = _lagoa(
        const ConfigLagoa(seed: 8, aguape: [Pos(7, 0)], filhotes: [Pos(6, 0)]),
      );
      l.cel[7][1] = Peca(3000, 2, Especial.pa);
      expect(l.cel[6][0]!.eFilhote, isTrue);
      // Sem vizinho comum: não cresce.
      final t = _trioLonge(l);
      final res = l.troca(t.a, t.b)!;
      expect(res.passos.whereType<Espalha>(), isEmpty);
      expect(l.aguapeRestante, 1);
    });

    test('o crescimento é reproduzível pela semente e pelas jogadas', () {
      final cfg = Fases.numero(160).config;
      expect(cfg.aguape, isNotEmpty);
      final l = Lagoa.nova(cfg), s = SorteioSeed(1);
      final f = Fases.numero(160);
      for (var i = 0; i < 20; i++) {
        final t = melhorJogada(l, s, 3, fase: f);
        if (t == null) break;
        l.troca(t.a, t.b);
      }
      final r = Lagoa.refaz(cfg, l.log)!;
      expect(_foto(r), _foto(l));
      expect(r.pontos, l.pontos);
      expect(r.aguapeRestante, l.aguapeRestante);
      _confereCasas(r);
    });

    test('para de crescer no teto', () {
      final l = _lagoa(
        ConfigLagoa(
          seed: 13,
          aguape: [
            for (var c = 0; c < 7; c++) Pos(7, c),
            ...[for (var c = 0; c < Lagoa.maxAguape - 7; c++) Pos(6, c)],
          ],
        ),
      );
      expect(l.aguapeRestante, Lagoa.maxAguape);
      final t = _trioLonge(l);
      final res = l.troca(t.a, t.b)!;
      final quebrou = res.passos.whereType<Limpeza>().any(
        (x) => x.danos.isNotEmpty,
      );
      if (!quebrou) expect(res.passos.whereType<Espalha>(), isEmpty);
      expect(l.aguapeRestante, lessThanOrEqualTo(Lagoa.maxAguape));
    });
  });

  group('metas', () {
    test('quebrar troncos e limpar aguapé contam na vitória', () {
      final f = Fases.numero(160);
      expect(f.quebrarTroncos, isTrue);
      expect(f.limparAguape, isTrue);
      final l = Lagoa.nova(f.config);
      expect(f.venceu(l), isFalse);
      for (final linha in l.tronco) {
        linha.fillRange(0, linha.length, 0);
      }
      expect(f.venceu(l), isFalse, reason: 'ainda tem aguapé');
      for (final linha in l.aguape) {
        linha.fillRange(0, linha.length, false);
      }
      expect(f.venceu(l), isTrue);
    });

    test(
      'troncos a partir da 101, 2 camadas a partir da 130, aguapé da 151',
      () {
        for (var n = 1; n <= 100; n++) {
          final c = Fases.numero(n).config;
          expect(c.troncos, isEmpty, reason: 'fase $n');
          expect(c.aguape, isEmpty, reason: 'fase $n');
        }
        expect(Fases.numero(101).quebrarTroncos, isTrue);
        expect(
          Fases.numero(101).config.troncos.every((t) => t.camadas == 1),
          isTrue,
        );
        expect(
          Fases.numero(Fases.faseTroncos2).config.troncos
              .any((t) => t.camadas == 2),
          isTrue,
        );
        expect(Fases.numero(151).limparAguape, isTrue);
        for (var n = 101; n < 151; n++) {
          expect(Fases.numero(n).config.aguape, isEmpty, reason: 'fase $n');
        }
      },
    );

    test('bloqueios nunca caem em filhote, lodo ou fora do tabuleiro', () {
      for (var n = 101; n <= Fases.total; n++) {
        final c = Fases.numero(n).config;
        final bloqueios = [for (final t in c.troncos) t.pos, ...c.aguape];
        expect(bloqueios.toSet().length, bloqueios.length, reason: 'fase $n');
        for (final p in bloqueios) {
          expect(Lagoa.dentro(p.r, p.c), isTrue, reason: 'fase $n');
          expect(c.filhotes, isNot(contains(p)), reason: 'fase $n');
          expect(c.lodo, isNot(contains(p)), reason: 'fase $n');
        }
        final l = Lagoa.nova(c);
        _confereCasas(l);
        expect(l.trocasValidas(), isNotEmpty, reason: 'fase $n');
      }
    });
  });

  test('as fases 1 a 100 não mudaram', () {
    final antes =
        jsonDecode(File('test/fases_1a100.json').readAsStringSync()) as List;
    expect(antes, hasLength(100));
    for (var n = 1; n <= 100; n++) {
      expect(
        jsonDecode(jsonEncode(foto(Fases.numero(n)))),
        antes[n - 1],
        reason: 'fase $n',
      );
    }
  });
}
