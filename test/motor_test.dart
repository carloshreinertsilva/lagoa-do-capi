import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/core/rng.dart';

String _nome(Especial e) => e.name;

List<String> _foto(Lagoa l) => [
  for (final linha in l.cel)
    linha
        .map(
          (p) => p == null
              ? '.'
              : '${p.tipo}${p.especial == null ? '' : ':${_nome(p.especial!)}'}',
        )
        .join(' '),
];

void main() {
  group('gerador de 32 bits', () {
    test('multiplicação estoura como 32 bits', () {
      expect(Rng32.mult(0xFFFFFFFF, 0xFFFFFFFF), 1);
      expect(Rng32.mult(0x12345678, 0x9ABCDEF0), 0x242D2080);
    });
  });

  group('igual ao motor do protótipo', () {
    final casos =
        jsonDecode(File('test/golden_motor.json').readAsStringSync()) as List;
    for (final caso in casos.cast<Map<String, dynamic>>()) {
      test('semente ${caso['seed']}', () {
        List<Pos> pos(String k) => [
          for (final p in caso[k] as List) Pos(p[0] as int, p[1] as int),
        ];
        final cfg = ConfigLagoa(
          seed: caso['seed'] as int,
          filhotes: pos('filhotes'),
          lodo: pos('lodo'),
        );
        expect(_foto(Lagoa.nova(cfg)), caso['inicio']);
        final log = [
          for (final m in caso['log'] as List)
            m[0] == 's'
                ? <int>[m[1] as int, m[2] as int, m[3] as int, m[4] as int]
                : <int>[m[1] as int],
        ];
        final fim = Lagoa.refaz(cfg, log);
        expect(fim, isNotNull);
        expect(_foto(fim!), caso['fim']);
        expect(fim.resgatados, caso['resgatados']);
        expect(fim.lodoRestante, caso['lodoRestante']);
      });
    }
  });

  test('refazer dá o mesmo placar e tabuleiro', () {
    const cfg = ConfigLagoa(seed: 42);
    final l = Lagoa.nova(cfg);
    for (var i = 0; i < 25; i++) {
      final t = l.trocasValidas().first;
      expect(l.troca(t.a, t.b), isNotNull);
    }
    final r = Lagoa.refaz(cfg, l.log)!;
    expect(r.pontos, l.pontos);
    expect(_foto(r), _foto(l));
  });

  test('troca que não junta nada é recusada', () {
    final l = Lagoa.nova(const ConfigLagoa(seed: 7));
    final validas = l.trocasValidas();
    Troca? ruim;
    for (var r = 0; r < Lagoa.h && ruim == null; r++) {
      for (var c = 0; c + 1 < Lagoa.w; c++) {
        final t = Troca(Pos(r, c), Pos(r, c + 1));
        if (!validas.any((v) => v.a == t.a && v.b == t.b)) {
          ruim = t;
          break;
        }
      }
    }
    final antes = _foto(l);
    expect(l.troca(ruim!.a, ruim.b), isNull);
    expect(_foto(l), antes);
    expect(l.log, isEmpty);
  });

  test('filhote nunca é destruído e sobe quando abre espaço acima', () {
    final cfg = ConfigLagoa(seed: 11, filhotes: const [Pos(7, 3)]);
    final l = Lagoa.nova(cfg);
    final idInicial = l.cel[7][3]!.id;
    final col = l.coluna(3);
    expect(col.limpas, greaterThanOrEqualTo(7));
    expect(l.resgatados, 1, reason: 'sem frutas acima, chega à superfície');
    expect(col.passos.whereType<Resgate>().first.ids, contains(idInicial));
    expect(l.filhotesNoTabuleiro, 0);
  });
}
