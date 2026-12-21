// Joga as fases com o robô para conferir a curva de dificuldade.
// ignore_for_file: avoid_print
//   dart run tool/simulate.dart 1 100 40      confere a curva
//   dart run tool/simulate.dart calibra 80    refaz lib/core/fases_calibradas.dart
//   dart run tool/simulate.dart calibra 80 101 300   refaz só as fases 101 a 300
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/fases_calibradas.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/core/rng.dart';
import 'package:capimatch/core/robo.dart';

const _top = 3;

/// Quantas sementes o calibrador experimenta por fase, e o teto de jogadas
/// usado para medir quanto cada lagoa demora.
const _candidatas = 10, _teto = 60;

/// Partidas por semente candidata e na conferência das escolhidas.
const _porCandidata = 40, _conferencia = 80;

/// Quantos lotes de sementes tentar até achar uma mais fácil que a normal.
const _lotes = 3;

/// Mais jogadas que isso cansa: a fase precisa ser mais curta de estrutura.
const _maxJogadas = 34;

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

double taxa(Fase f, int base, int n) {
  var v = 0;
  for (var k = 0; k < n; k++) {
    if (joga(f, base + k, _top).$1) v++;
  }
  return v * 100 / n;
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// Vitória esperada do robô em cada fase (0 a 1).
double alvoVitoria(int n, Dificuldade d) {
  if (n <= 6) return 0.98;
  if (n > 100) {
    // Fases 101 a 300: alvos parecidos com os da primeira centena, caindo
    // bem devagar.
    final t = (n - 101) / 199;
    return switch (d) {
      Dificuldade.normal => _lerp(0.74, 0.71, t),
      Dificuldade.dificil => _lerp(0.52, 0.47, t),
      Dificuldade.alivio => _lerp(0.95, 0.92, t),
    };
  }
  final t = (n - 1) / 99;
  return switch (d) {
    Dificuldade.normal => n <= 10 ? 0.88 : _lerp(0.76, 0.70, t),
    Dificuldade.dificil => _lerp(0.56, 0.45, t),
    Dificuldade.alivio => _lerp(0.93, 0.88, t),
  };
}

/// Quantas jogadas o robô levou para vencer ([_teto]+1 se não venceu).
int _demora(Fase f, int semente) {
  final l = Lagoa.nova(f.config), s = SorteioSeed(semente);
  for (var u = 0; u < _teto; u++) {
    if (f.venceu(l)) return u;
    final t = melhorJogada(l, s, _top, fase: f);
    if (t == null) break;
    l.troca(t.a, t.b);
  }
  return f.venceu(l) ? _teto : _teto + 1;
}

/// Pontos do robô depois de [jogadas].
int _placar(Fase f, int jogadas, int semente) {
  final l = Lagoa.nova(f.config), s = SorteioSeed(semente);
  for (var u = 0; u < jogadas; u++) {
    final t = melhorJogada(l, s, _top, fase: f);
    if (t == null) break;
    l.troca(t.a, t.b);
  }
  return l.pontos;
}

/// As primeiras fases têm folga para o jogador aprender.
int minJogadas(int n) => n <= 8 ? 14 : 9;

/// Mede a fase [n] e devolve a linha da tabela. Se a semente original não
/// serve (nenhuma é mais fácil que ela, ou não chega ao alvo no teto de
/// jogadas), a fase passa a usar outra e é medida de novo.
List<int> calibraFase(int n, int jogos) {
  final b = Fases.base(n);
  var linha = <int>[];
  int? troca = b.config.seed;
  for (var t = 0; t < 4 && troca != null; t++) {
    (linha, troca) = _tenta(
      n,
      jogos,
      b.variante(semente: troca),
      b.config.seed,
    );
  }
  return linha;
}

(List<int>, int?) _tenta(int n, int jogos, Fase b, int original) {
  final alvo = alvoVitoria(n, b.dificuldade);
  final corte = (alvo * jogos).ceil().clamp(1, jogos) - 1;
  final sementes = [
    b.config.seed,
    for (var k = 0; k < _candidatas; k++)
      if (original + k * 104729 != b.config.seed) original + k * 104729,
  ];
  int robo(int k) => n * 31337 + k * 101;

  late int jogadas, meta;
  late double Function(int semente, int partidas, int deslocamento) mede;
  if (b.metaPontos != null) {
    jogadas = b.jogadas;
    final p = [for (var k = 0; k < jogos; k++) _placar(b, jogadas, robo(k))]
      ..sort((x, y) => y.compareTo(x));
    meta = p[corte] ~/ 50 * 50;
    mede = (s, partidas, d) {
      final f = b.variante(semente: s);
      var v = 0;
      for (var k = 0; k < partidas; k++) {
        if (_placar(f, jogadas, robo(k + d)) >= meta) v++;
      }
      return v / partidas;
    };
  } else {
    final m = [for (var k = 0; k < jogos; k++) _demora(b, robo(k))]..sort();
    jogadas = m[corte].clamp(minJogadas(n), _maxJogadas);
    meta = 0;
    mede = (s, partidas, d) {
      final f = b.variante(semente: s);
      var v = 0;
      for (var k = 0; k < partidas; k++) {
        if (_demora(f, robo(k + d)) <= jogadas) v++;
      }
      return v / partidas;
    };
  }

  // As candidatas são medidas por alto; as promissoras são conferidas com
  // outras partidas, para a sorte da medição não trocar a ordem do banco. Se
  // nenhuma for mais fácil que a normal, experimenta mais sementes.
  final base = mede(sementes.first, _conferencia, 1000);
  final conferidas = <(double, int)>[];
  for (
    var lote = 0;
    lote < _lotes && !conferidas.any((x) => x.$1 >= base);
    lote++
  ) {
    final por = [
      for (final s in sementes.skip(1))
        (mede(s + lote * 7907, _porCandidata, 0), s + lote * 7907),
    ]..sort((x, y) => y.$1.compareTo(x.$1));
    conferidas.addAll([
      for (final (_, s) in por.take(5)) (mede(s, _conferencia, 1000), s),
    ]);
  }
  // Um lote pode cair de novo na semente em uso: ela não entra no banco duas
  // vezes.
  conferidas
    ..removeWhere((x) => x.$2 == sementes.first)
    ..sort((x, y) => x.$1.compareTo(y.$1));
  final maisFaceis = conferidas.where((x) => x.$1 >= base).toList();
  final banco = <int>[sementes.first];
  final longe = jogadas >= _maxJogadas && base < alvo - 0.1;
  if (maisFaceis.isEmpty || longe) {
    return ([jogadas, meta, ...banco, conferidas.last.$2], conferidas.last.$2);
  }
  if (maisFaceis.length >= 2) {
    banco.add(maisFaceis[(maisFaceis.length - 1) ~/ 2].$2);
  }
  banco.add(maisFaceis.last.$2);
  return ([jogadas, meta, ...banco], null);
}

/// Refaz as linhas das fases [de] a [ate]; as outras ficam como estão na
/// tabela atual (as que faltarem são medidas também).
Future<void> calibra(int jogos, {int de = 1, int ate = Fases.total}) async {
  final nucleos = max(1, Platform.numberOfProcessors - 1);
  final linhas = <int, List<int>>{
    for (var n = 1; n <= min(fasesCalibradas.length, Fases.total); n++)
      if (n < de || n > ate) n: fasesCalibradas[n - 1],
  };
  final fila = [
    for (var n = 1; n <= Fases.total; n++)
      if (!linhas.containsKey(n)) n,
  ];
  var feitas = 0;
  final total = fila.length;
  Future<void> trabalhador() async {
    while (fila.isNotEmpty) {
      final n = fila.removeAt(0);
      linhas[n] = await Isolate.run(() => calibraFase(n, jogos));
      feitas++;
      print('fase $n: ${linhas[n]} ($feitas de $total)');
    }
  }

  await Future.wait([for (var i = 0; i < nucleos; i++) trabalhador()]);
  final corpo = StringBuffer();
  for (var n = 1; n <= Fases.total; n++) {
    corpo.writeln('  [${linhas[n]!.join(', ')}],');
  }
  File('lib/core/fases_calibradas.dart').writeAsStringSync(
    '// Gerado por `dart run tool/simulate.dart calibra`. Não edite à mão.\n\n'
    '/// Por fase: jogadas, meta de pontos (0 se não houver) e sementes em ordem\n'
    '/// de dificuldade, da normal à mais fácil.\n'
    'const fasesCalibradas = <List<int>>[\n$corpo];\n',
  );
  print('Tabela gravada com ${linhas.length} fases.');
}

Future<void> main(List<String> a) async {
  if (a.isNotEmpty && a[0] == 'calibra') {
    await calibra(
      a.length > 1 ? int.parse(a[1]) : 80,
      de: a.length > 2 ? int.parse(a[2]) : 1,
      ate: a.length > 3 ? int.parse(a[3]) : Fases.total,
    );
    return;
  }
  final de = int.parse(a[0]), ate = int.parse(a[1]), n = int.parse(a[2]);
  final porDif = <Dificuldade, List<double>>{};
  final banco = <int, List<double>>{};
  final estrelas = List.filled(4, 0);
  for (var i = de; i <= ate; i++) {
    final f = Fases.numero(i);
    var v = 0, u = 0;
    for (var k = 0; k < n; k++) {
      final (ok, usadas) = joga(f, i * 1000 + k, _top);
      if (ok) {
        v++;
        estrelas[Fases.estrelas(f.jogadas - usadas, f.jogadas)]++;
      }
      u += usadas;
    }
    final pct = v * 100 / n;
    (porDif[f.dificuldade] ??= []).add(pct);
    final facil = [
      for (var s = 1; s < f.sementes.length; s++)
        taxa(f.facilitada(s), i * 2000, n ~/ 2),
    ];
    for (var s = 0; s < facil.length; s++) {
      (banco[s + 1] ??= []).add(facil[s]);
    }
    final meta = [
      if (f.metaPontos != null) 'pontos ${f.metaPontos}',
      if (f.metaFilhotes != null) 'filhotes ${f.metaFilhotes}',
      if (f.limparLodo) 'lodo ${f.config.lodo.length}',
      if (f.coletarTipo != null) 'coleta ${f.coletarQtd}',
      if (f.quebrarTroncos)
        'troncos ${f.config.troncos.length}'
            '(${f.config.troncos.fold(0, (n, t) => n + t.camadas)})',
      if (f.limparAguape) 'aguapé ${f.config.aguape.length}',
      if (!f.quebrarTroncos && f.config.troncos.isNotEmpty)
        '[${f.config.troncos.length} troncos]',
    ].join(' + ');
    print(
      '${i.toString().padLeft(3)} ${f.dificuldade.name.padRight(7)} '
      '${f.jogadas.toString().padLeft(2)}j ${pct.round().toString().padLeft(3)}%  '
      'banco ${facil.map((x) => x.round()).join('/')}  '
      'média ${(u / n).toStringAsFixed(1)}j  $meta',
    );
  }
  double media(List<double> l) => l.reduce((x, y) => x + y) / l.length;
  porDif.forEach((d, l) {
    print(
      '${d.name}: ${media(l).round()}% '
      '(de ${l.reduce(min).round()}% a ${l.reduce(max).round()}%)',
    );
  });
  banco.forEach((s, l) => print('banco, ajuda $s: ${media(l).round()}%'));
  final vitorias = estrelas.reduce((x, y) => x + y);
  print(
    'estrelas nas vitórias: '
    '${[for (var e = 1; e <= 3; e++) '$e: ${estrelas[e] * 100 ~/ max(vitorias, 1)}%'].join(', ')}',
  );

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
