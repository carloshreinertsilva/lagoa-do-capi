// Joga as fases com o robô para conferir a curva de dificuldade.
// ignore_for_file: avoid_print
//   dart run tool/simulate.dart 1 30 40
import 'dart:math';

import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/core/rng.dart';
import 'package:capimatch/core/robo.dart';

(bool, int) joga(Fase f, int semente, int top) {
  final l = Lagoa.nova(f.config);
  final s = SorteioSeed(semente);
  var usadas = 0;
  while (usadas < f.jogadas && !f.venceu(l)) {
    final t = melhorJogada(l, s, top, fase: f)!;
    l.troca(t.a, t.b);
    usadas++;
  }
  return (f.venceu(l), usadas);
}

void main(List<String> a) {
  final de = int.parse(a[0]), ate = int.parse(a[1]), n = int.parse(a[2]);
  const top = 3;
  final porDif = <Dificuldade, List<double>>{};
  for (var i = de; i <= ate; i++) {
    final f = Fases.numero(i);
    var v = 0, u = 0;
    for (var k = 0; k < n; k++) {
      final (ok, usadas) = joga(f, i * 1000 + k, top);
      if (ok) v++;
      u += usadas;
    }
    final pct = v * 100 / n;
    (porDif[f.dificuldade] ??= []).add(pct);
    final meta = [
      if (f.metaPontos != null) 'pontos ${f.metaPontos}',
      if (f.metaFilhotes != null) 'filhotes ${f.metaFilhotes}',
      if (f.limparLodo) 'lodo ${f.config.lodo.length}',
      if (f.coletarTipo != null) 'coleta ${f.coletarQtd}',
    ].join(' + ');
    print(
      '${i.toString().padLeft(2)} ${f.dificuldade.name.padRight(7)} '
      '${f.jogadas.toString().padLeft(2)}j ${pct.round().toString().padLeft(3)}%  '
      'média ${(u / n).toStringAsFixed(1)}j  $meta',
    );
  }
  porDif.forEach((d, l) {
    print('${d.name}: ${(l.reduce((x, y) => x + y) / l.length).round()}%');
  });

  // Corrida: quanto o placar varia entre jogadores de mesmo nível na mesma
  // lagoa. Quanto menor, mais a habilidade pesa.
  final faixas = <double>[];
  final todas = <int>[];
  for (var m = 0; m < 60; m++) {
    final cfg = ConfigLagoa(seed: 7000 + m);
    final placares = <int>[];
    for (var k = 0; k < 12; k++) {
      final l = Lagoa.nova(cfg), s = SorteioSeed(m * 97 + k);
      for (var j = 0; j < 10; j++) {
        final t = melhorJogada(l, s, 3)!;
        l.troca(t.a, t.b);
      }
      placares.add(l.pontos);
    }
    placares.sort();
    todas.addAll(placares);
    faixas.add(placares[10] / max(placares[1], 1));
  }
  todas.sort();
  print(
    'Corrida: mediana ${todas[todas.length ~/ 2]}, '
    '10% ${todas[todas.length ~/ 10]}, 90% ${todas[todas.length * 9 ~/ 10]}, '
    'razão maior/menor na mesma lagoa ${(faixas.reduce((x, y) => x + y) / faixas.length).toStringAsFixed(2)}x',
  );
}
