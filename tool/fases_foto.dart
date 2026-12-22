// Foto das fases 1 a 100, para o teste que confere que elas não mudam.
// ignore_for_file: avoid_print
//   dart run tool/fases_foto.dart > test/fases_1a100.json
import 'dart:convert';

import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/core/rng.dart';
import 'package:capimatch/core/robo.dart';

Map<String, Object?> foto(Fase f) {
  List<List<int>> pos(List<Pos> l) => [
    for (final p in l) [p.r, p.c],
  ];
  final inicio = Lagoa.nova(f.config);
  // Dez jogadas do robô: confere que o motor joga igual nessas lagoas.
  final l = inicio.copia(), s = SorteioSeed(f.numero);
  for (var i = 0; i < 10; i++) {
    final t = melhorJogada(l, s, 3, fase: f);
    if (t == null) break;
    l.troca(t.a, t.b);
  }
  return {
    'n': f.numero,
    'jogadas': f.jogadas,
    'dificuldade': f.dificuldade.name,
    'seed': f.config.seed,
    'tipos': f.config.tipos,
    'filhotes': pos(f.config.filhotes),
    'lodo': pos(f.config.lodo),
    'metaPontos': f.metaPontos,
    'metaFilhotes': f.metaFilhotes,
    'limparLodo': f.limparLodo,
    'coletarTipo': f.coletarTipo,
    'coletarQtd': f.coletarQtd,
    'sementes': f.sementes,
    'robo': [l.pontos, l.resgatados, l.lodoRestante, ...l.coletadas],
    'tabuleiro': [
      for (final linha in inicio.cel)
        linha.map((p) => p == null ? '.' : '${p.tipo}').join(),
    ],
  };
}

void main() {
  print(
    const JsonEncoder.withIndent(' ')
        .convert([for (var n = 1; n <= 100; n++) foto(Fases.numero(n))]),
  );
}
