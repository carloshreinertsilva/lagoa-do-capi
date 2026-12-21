import 'fases.dart';
import 'lagoa.dart';
import 'rng.dart';

/// O robô: testa cada troca numa cópia e escolhe entre as [top] melhores.
/// Serve para calibrar as fases e para a dica do jogo.
Troca? melhorJogada(Lagoa l, SorteioSeed s, int top, {Fase? fase}) {
  final notas = <(double, Troca)>[];
  for (final t in l.trocasValidas()) {
    final c = l.copia();
    final antes = _subida(c), lodo = c.lodoRestante, salvos = c.resgatados;
    final troncos = c.camadasTronco, aguape = c.aguapeRestante;
    final coleta = fase?.coletarTipo;
    final col = coleta == null ? 0 : c.coletadas[coleta];
    final res = c.troca(t.a, t.b, checaTravada: false)!;
    var nota = res.ganho.toDouble();
    if (fase != null) {
      nota += (c.resgatados - salvos) * 400;
      if (fase.metaFilhotes != null) nota += (antes - _subida(c)) * 60;
      if (fase.limparLodo) nota += (lodo - c.lodoRestante) * 50;
      if (fase.quebrarTroncos) nota += (troncos - c.camadasTronco) * 50;
      if (fase.limparAguape) nota += (aguape - c.aguapeRestante) * 70;
      if (coleta != null) nota += (c.coletadas[coleta] - col) * 40;
    }
    notas.add((nota, t));
  }
  if (notas.isEmpty) return null;
  notas.sort((a, b) => b.$1.compareTo(a.$1));
  return notas[s.ate(top.clamp(1, notas.length))].$2;
}

/// Soma das linhas onde estão os filhotes (menor = mais perto da superfície).
int _subida(Lagoa l) {
  var soma = 0;
  for (var r = 0; r < Lagoa.h; r++) {
    for (var c = 0; c < Lagoa.w; c++) {
      if (l.cel[r][c]?.eFilhote ?? false) soma += r;
    }
  }
  return soma;
}
