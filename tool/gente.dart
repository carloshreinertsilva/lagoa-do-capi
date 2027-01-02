// Mede as fases com jogadores que só enxergam o tabuleiro, sem prever
// cascatas nem as frutas que ainda vão entrar (o robô prevê as duas coisas).
// ignore_for_file: avoid_print
//   dart run tool/gente.dart 1 100 60     confere a curva
//   dart run tool/gente.dart ajusta       refaz as metas de pontos e de coleta
//                                         (rode sempre depois de `calibra`);
//                                         aceita os números das fases
//   dart run tool/gente.dart aperta 11 300   aperta as fases fáceis demais para
//                                         um jogador atento com a barra de
//                                         vitórias (rode depois de `ajusta`)
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/fases_calibradas.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/core/rng.dart';

/// Uma jogada de gente: com chance [atencao], uma das 3 melhores combinações
/// visíveis (pontos e meta da primeira limpeza); senão, qualquer troca válida.
Troca? jogadaDeGente(Lagoa l, SorteioSeed s, Fase f, double atencao) {
  final trocas = l.trocasValidas();
  if (trocas.isEmpty) return null;
  if (s.proximo() >= atencao) return trocas[s.ate(trocas.length)];
  final notas = <(double, Troca)>[];
  for (final t in trocas) {
    final c = l.copia();
    final r = c.troca(t.a, t.b, checaTravada: false)!;
    final x = r.passos.whereType<Limpeza>().first;
    var nota = x.ganho.toDouble();
    if (f.coletarTipo != null) {
      nota += x.celas.where((e) => e.tipo == f.coletarTipo).length * 40;
    }
    if (f.limparLodo) nota += x.lodoLimpo.length * 50;
    if (f.quebrarTroncos || f.limparAguape) nota += x.danos.length * 50;
    if (f.metaFilhotes != null) {
      for (final e in x.celas) {
        for (var i = e.pos.r + 1; i < Lagoa.h; i++) {
          if (l.cel[i][e.pos.c]?.eFilhote ?? false) nota += 60;
        }
      }
    }
    notas.add((nota, t));
  }
  notas.sort((a, b) => b.$1.compareTo(a.$1));
  return notas[s.ate(min(3, notas.length))].$2;
}

/// Venceu, e os pontos ao fim de todas as jogadas (ou na vitória).
(bool, int) partida(Fase f, int semente, double atencao) {
  final l = Lagoa.nova(f.config), s = SorteioSeed(semente);
  for (var u = 0; u < f.jogadas; u++) {
    if (f.metaPontos == null && f.venceu(l)) break;
    final t = jogadaDeGente(l, s, f, atencao);
    if (t == null) break;
    l.troca(t.a, t.b);
  }
  return (f.venceu(l), l.pontos);
}

const perfis = [0.0, 0.5, 1.0];

String mede(int n, int jogos) {
  final f = Fases.numero(n);
  final out = StringBuffer(
    '${'$n'.padLeft(3)} ${f.dificuldade.name.padRight(7)} '
    '${'${f.jogadas}'.padLeft(2)}j ',
  );
  for (final a in perfis) {
    final p = [for (var k = 0; k < jogos; k++) partida(f, n * 1000 + k, a)];
    final v = p.where((x) => x.$1).length * 100 ~/ jogos;
    out.write('${'$v'.padLeft(4)}%');
    if (f.metaPontos != null) {
      final q = [for (final x in p) x.$2]..sort();
      out.write(' (${q[jogos ~/ 10]}/${q[jogos ~/ 2]}/${q[jogos * 9 ~/ 10]})');
    }
  }
  out.write('  ajuda');
  for (var i = 1; i < f.sementes.length; i++) {
    final g = f.facilitada(i);
    var v = 0;
    for (var k = 0; k < jogos; k++) {
      if (partida(g, n * 3000 + k, 0.5).$1) v++;
    }
    out.write(' ${v * 100 ~/ jogos}%');
  }
  if (f.metaPontos != null) out.write('  META ${f.metaPontos}');
  if (f.metaFilhotes != null) out.write('  filhotes ${f.metaFilhotes}');
  if (f.limparLodo) out.write('  lodo');
  if (f.coletarTipo != null) out.write('  coleta ${f.coletarQtd}');
  if (f.quebrarTroncos) out.write('  troncos');
  if (f.limparAguape) out.write('  aguapé');
  return '$out';
}

/// Vitória esperada do jogador metade atento (0 a 1).
double alvo(int n, Dificuldade d) {
  if (n <= 6) return 0.9;
  if (n <= 8) return 0.8;
  if (n <= 10) return 0.6;
  return switch (d) {
    Dificuldade.normal => 0.45,
    Dificuldade.dificil => 0.3,
    Dificuldade.alivio => 0.7,
  };
}

/// Joga todas as jogadas, sem parar na vitória: pontos e frutas da coleta
/// (-1 se faltou resgatar filhote).
int _total(Fase f, int semente) {
  final l = Lagoa.nova(f.config), s = SorteioSeed(semente);
  for (var u = 0; u < f.jogadas; u++) {
    final t = jogadaDeGente(l, s, f, 0.5);
    if (t == null) break;
    l.troca(t.a, t.b);
  }
  if (f.metaPontos != null) return l.pontos;
  if (l.resgatados < (f.metaFilhotes ?? 0)) return -1;
  return l.coletadas[f.coletarTipo!];
}

/// A linha da fase [n] com a meta que gente alcança. A meta só diminui, e a
/// coleta nunca cai abaixo de 55% da original. As sementes de ajuda também
/// são escolhidas por gente. Nas outras metas, só as 8 primeiras fases mudam:
/// ganham jogadas até chegar ao alvo.
List<int> ajustaFase(int n) {
  final f = Fases.numero(n), linha = [...fasesCalibradas[n - 1]];
  final a = alvo(n, f.dificuldade);
  if (f.metaPontos == null && f.coletarTipo == null) {
    if (n > 8) return linha;
    for (var j = f.jogadas; j <= 34; j++) {
      final g = f.variante(jogadas: j);
      var v = 0;
      for (var k = 0; k < 300; k++) {
        if (partida(g, n * 5000 + k, 0.5).$1) v++;
      }
      if (v >= a * 300) return linha..[0] = j;
    }
    return linha..[0] = 34;
  }
  final q = [for (var k = 0; k < 300; k++) _total(f, n * 5000 + k)]
    ..sort((x, y) => y.compareTo(x));
  final medida = q[(a * 300).ceil() - 1];
  // A base guarda a meta original da coleta; a dos pontos está na tabela.
  final original = f.metaPontos ?? Fases.base(n).coletarQtd!;
  linha[1] = f.metaPontos != null
      ? min(original, max(medida, 500) ~/ 50 * 50)
      : medida.clamp((original * 0.55).ceil(), original);

  double taxa(int semente, int jogos, int d) {
    final g = f.variante(semente: semente);
    var v = 0;
    for (var k = 0; k < jogos; k++) {
      if (_total(g, n * 7000 + d + k) >= linha[1]) v++;
    }
    return v / jogos;
  }

  final normal = linha[2], base = taxa(normal, 200, 500);
  var boas = <(double, int)>[];
  var melhor = (-1.0, normal);
  // Nenhuma mais fácil que a normal? Experimenta outro lote de sementes.
  for (var lote = 0; lote < 24 && boas.isEmpty; lote++) {
    final por = [
      for (var k = 1; k <= 12; k++)
        (
          taxa(normal + (lote * 12 + k) * 104729, 60, 0),
          normal + (lote * 12 + k) * 104729,
        ),
    ]..sort((x, y) => y.$1.compareTo(x.$1));
    final conferidas = [
      for (final (_, s) in por.take(5)) (taxa(s, 200, 500), s),
    ]..sort((x, y) => x.$1.compareTo(y.$1));
    if (conferidas.last.$1 > melhor.$1) melhor = conferidas.last;
    boas = conferidas.where((x) => x.$1 >= base).toList();
  }
  if (boas.isEmpty) {
    print('fase $n: ajuda ${melhor.$1} abaixo da normal $base');
    boas = [melhor];
  }
  return [
    ...linha.take(3),
    if (boas.length > 1) boas[(boas.length - 1) ~/ 2].$2,
    boas.last.$2,
  ];
}

/// Teto de vitórias do jogador atento, na média da barra de vitórias (0 a 3
/// especiais de início). Sobe devagar: a fase 11 é onde o desafio começa.
double teto(int n, Dificuldade d) => switch (d) {
  Dificuldade.normal => n <= 20 ? 0.62 : (n <= 40 ? 0.56 : 0.52),
  Dificuldade.dificil =>
    n <= 11
        ? 0.52
        : n <= 20
        ? 0.42
        : (n <= 40 ? 0.38 : 0.36),
  Dificuldade.alivio => n <= 20 ? 0.85 : 0.80,
};

/// Nas metas de pontos e de coleta, o total ao fim das jogadas; nas outras,
/// quantas jogadas a vitória levou (999 se não veio).
int _resultado(Fase f, int semente, double atencao) {
  final l = Lagoa.nova(f.config), s = SorteioSeed(semente);
  final porTotal = f.metaPontos != null || f.coletarTipo != null;
  for (var u = 0; u < f.jogadas; u++) {
    if (!porTotal && f.venceu(l)) return u;
    final t = jogadaDeGente(l, s, f, atencao);
    if (t == null) break;
    l.troca(t.a, t.b);
  }
  if (!porTotal) return f.venceu(l) ? f.jogadas : 999;
  if (f.metaPontos != null) return l.pontos;
  return l.resgatados < (f.metaFilhotes ?? 0)
      ? -1
      : l.coletadas[f.coletarTipo!];
}

/// Fases que já estavam no limite: apertadas, ficavam duras demais na medição.
const _semAperto = {
  11,
  41,
  71,
  104,
  113,
  115,
  124,
  137,
  143,
  149,
  155,
  161,
  197,
  203,
  205,
  227,
  245,
  257,
  262,
  263,
  268,
  269,
  283,
  287,
  293,
};

/// Aperta a fase [n] até o [teto]: sobe a meta ou tira jogadas (no máximo
/// 30%). Nunca afrouxa; as que já estão no ponto ficam como estão.
List<int> apertaFase(int n) {
  final f = Fases.numero(n), linha = [...fasesCalibradas[n - 1]];
  if (_semAperto.contains(n)) return linha;
  final porTotal = f.metaPontos != null || f.coletarTipo != null;
  final r = [
    for (var barra = 0; barra <= 3; barra++)
      for (var k = 0; k < 60; k++)
        _resultado(
          f.variante(presentes: Fases.presentes(f, barra)),
          n * 11003 + barra * 101 + k * 7,
          1,
        ),
  ]..sort((x, y) => porTotal ? y.compareTo(x) : x.compareTo(y));
  final medida = r[(teto(n, f.dificuldade) * r.length).ceil() - 1];
  final int novo;
  if (porTotal) {
    final atual = f.metaPontos ?? f.coletarQtd!;
    novo = f.metaPontos != null ? medida ~/ 50 * 50 : medida;
    if (novo <= atual) return linha;
    linha[1] = novo;
  } else {
    novo = max(medida, max(9, (f.jogadas * 0.7).ceil()));
    if (novo >= f.jogadas) return linha;
    linha[0] = novo;
  }

  // As sementes de ajuda são para quem está perdendo: barra vazia.
  double taxa(int semente, int jogos) {
    final g = f.variante(semente: semente);
    var v = 0;
    for (var k = 0; k < jogos; k++) {
      final x = _resultado(g, n * 13007 + k * 11, 0.5);
      if (porTotal ? x >= novo : x <= novo) v++;
    }
    return v / jogos;
  }

  final normal = linha[2], base = taxa(normal, 100);
  List<(double, int)> boas(Iterable<int> sementes) =>
      [for (final s in sementes.toSet()) (taxa(s, 100), s)]
          .where((x) => x.$1 > base)
          .toList();
  var ajuda = boas(linha.skip(3));
  for (var lote = 0; lote < 4 && ajuda.length < 2; lote++) {
    ajuda = [
      ...ajuda,
      ...boas([
        for (var k = 1; k <= 4; k++)
          if (!linha.contains(normal + (lote * 4 + k) * 104729 + 7907))
            normal + (lote * 4 + k) * 104729 + 7907,
      ]),
    ];
  }
  if (ajuda.isEmpty) return linha;
  ajuda.sort((x, y) => x.$1.compareTo(y.$1));
  return [
    ...linha.take(3),
    if (ajuda.length > 1) ajuda[(ajuda.length - 1) ~/ 2].$2,
    ajuda.last.$2,
  ];
}

/// Refaz só as fases de [quais] (todas, se vazia).
Future<void> ajusta(
  List<int> quais, {
  List<int> Function(int) como = ajustaFase,
}) async {
  final linhas = [...fasesCalibradas];
  final fila = quais.isEmpty
      ? [for (var n = 1; n <= Fases.total; n++) n]
      : [...quais];
  Future<void> trabalha() async {
    while (fila.isNotEmpty) {
      final n = fila.removeAt(0);
      linhas[n - 1] = await Isolate.run(() => como(n));
    }
  }

  await Future.wait([
    for (var i = 0; i < max(1, Platform.numberOfProcessors ~/ 2); i++)
      trabalha(),
  ]);
  File('lib/core/fases_calibradas.dart').writeAsStringSync(
    '// Gerado por `dart run tool/simulate.dart calibra` seguido de\n'
    '// `dart run tool/gente.dart ajusta` e `aperta`. Não edite à mão.\n\n'
    '/// Por fase: jogadas, meta de pontos ou de coleta (0 = a da base) e\n'
    '/// sementes em ordem de dificuldade, da normal à mais fácil.\n'
    'const fasesCalibradas = <List<int>>[\n'
    '${linhas.map((l) => '  [${l.join(', ')}],\n').join()}];\n',
  );
}

Future<void> main(List<String> a) async {
  if (a.first == 'ajusta') {
    return ajusta([for (final x in a.skip(1)) int.parse(x)]);
  }
  if (a.first == 'aperta') {
    return ajusta([
      for (var n = int.parse(a[1]); n <= int.parse(a[2]); n++) n,
    ], como: apertaFase);
  }
  final de = int.parse(a[0]), ate = int.parse(a[1]), jogos = int.parse(a[2]);
  final linhas = <int, String>{};
  var prox = de;
  Future<void> trabalha() async {
    while (prox <= ate) {
      final n = prox++;
      linhas[n] = await Isolate.run(() => mede(n, jogos));
    }
  }

  await Future.wait([
    for (var i = 0; i < max(1, Platform.numberOfProcessors ~/ 2); i++)
      trabalha(),
  ]);
  print('fase            ao acaso | metade atento | atento (10%/50%/90%)');
  for (var n = de; n <= ate; n++) {
    print(linhas[n]);
  }
}
