// Mede quantas frutas de cada cor saem por partida, para calibrar os degraus
// da Colheita da semana (`lib/retencao/colheita.dart`).
// ignore_for_file: avoid_print
//   dart run tool/medir_colheita.dart 15 100 6
import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/core/rng.dart';
import 'package:capimatch/core/robo.dart';

void main(List<String> a) {
  final de = a.isNotEmpty ? int.parse(a[0]) : 15;
  final ate = a.length > 1 ? int.parse(a[1]) : 100;
  final n = a.length > 2 ? int.parse(a[2]) : 6;
  var partidas = 0, vitorias = 0;
  final porCor = List.filled(Lagoa.tipos, 0);
  final porFase = <double>[];
  for (var i = de; i <= ate; i++) {
    final f = Fases.numero(i);
    var daFase = 0;
    for (var k = 0; k < n; k++) {
      final l = Lagoa.nova(f.config);
      final s = SorteioSeed(i * 1000 + k);
      var usadas = 0;
      while (usadas < f.jogadas && !f.venceu(l)) {
        final t = melhorJogada(l, s, 3, fase: f);
        if (t == null) break;
        l.troca(t.a, t.b);
        usadas++;
      }
      if (f.venceu(l)) vitorias++;
      partidas++;
      for (var t = 0; t < Lagoa.tipos; t++) {
        porCor[t] += l.coletadas[t];
        daFase += l.coletadas[t];
      }
    }
    porFase.add(daFase / n / Lagoa.tipos);
  }
  final total = porCor.reduce((x, y) => x + y);
  print('partidas $partidas, vitórias ${vitorias * 100 ~/ partidas}%');
  for (var t = 0; t < Lagoa.tipos; t++) {
    print('cor $t: ${(porCor[t] / partidas).toStringAsFixed(1)} por partida');
  }
  porFase.sort();
  print(
    'média de uma cor por partida: '
    '${(total / partidas / Lagoa.tipos).toStringAsFixed(1)} '
    '(fases: mín ${porFase.first.toStringAsFixed(1)}, '
    'mediana ${porFase[porFase.length ~/ 2].toStringAsFixed(1)}, '
    'máx ${porFase.last.toStringAsFixed(1)})',
  );
}
