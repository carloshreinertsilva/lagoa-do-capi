import 'lagoa.dart';
import 'rng.dart';

enum Dificuldade { normal, dificil, alivio }

class Fase {
  const Fase({
    required this.numero,
    required this.config,
    required this.jogadas,
    required this.dificuldade,
    this.metaPontos,
    this.metaFilhotes,
    this.limparLodo = false,
    this.coletarTipo,
    this.coletarQtd,
  });

  final int numero, jogadas;
  final ConfigLagoa config;
  final Dificuldade dificuldade;
  final int? metaPontos, metaFilhotes, coletarTipo, coletarQtd;
  final bool limparLodo;

  bool venceu(Lagoa l) =>
      (metaPontos == null || l.pontos >= metaPontos!) &&
      (metaFilhotes == null || l.resgatados >= metaFilhotes!) &&
      (!limparLodo || l.lodoRestante == 0) &&
      (coletarTipo == null || l.coletadas[coletarTipo!] >= coletarQtd!);
}

enum _Tipo { pontos, filhotes, coleta, lodo, lodoFilhotes }

/// Fases geradas a partir do número: a fase 17 é igual para todo mundo.
/// Dente de serra como no CapiBlocks: quatro fases de subida, uma difícil e
/// uma de alívio.
abstract final class Fases {
  static const total = 30;

  // Calibrados com tool/simulate.dart.
  static const _pontosPorJogada = 165.0, _pontosSubida = 13.0;

  static Dificuldade _dificuldade(int n) => switch ((n - 1) % 6) {
    4 => Dificuldade.dificil,
    5 => Dificuldade.alivio,
    _ => Dificuldade.normal,
  };

  /// Pressão da fase: cresce devagar, salta na difícil e cai no alívio.
  static double _pressao(int n) {
    final ciclo = (n - 1) ~/ 6, pos = (n - 1) % 6;
    return ciclo +
        switch (pos) {
          4 => 1.5,
          5 => -0.5,
          _ => pos * 0.25,
        };
  }

  static _Tipo _tipo(int n, SorteioSeed s) {
    switch (n) {
      case 1 || 2 || 4 || 6:
        return _Tipo.pontos;
      case 3 || 7:
        return _Tipo.filhotes;
      case 5:
        return _Tipo.coleta;
      case 8:
        return _Tipo.lodo;
    }
    final lista = [
      _Tipo.filhotes,
      _Tipo.coleta,
      _Tipo.lodo,
      _Tipo.filhotes,
      _Tipo.pontos,
      if (n >= 13) _Tipo.lodoFilhotes,
    ];
    return lista[s.ate(lista.length)];
  }

  static List<Pos> _filhotes(int qtd, int n, SorteioSeed s) {
    final colunas = List.generate(Lagoa.w, (c) => c);
    for (var i = colunas.length - 1; i > 0; i--) {
      final j = s.ate(i + 1);
      final x = colunas[i];
      colunas[i] = colunas[j];
      colunas[j] = x;
    }
    final fundo = n < 10 ? 2 : (n < 20 ? 3 : 4);
    return [for (var i = 0; i < qtd; i++) Pos(4 + s.ate(fundo), colunas[i])];
  }

  static List<Pos> _lodo(int n, SorteioSeed s) {
    final cresce = (n / 6).floor().clamp(0, 4);
    final out = <Pos>{};
    switch (s.ate(3)) {
      case 0: // bloco central
        final alt = 2 + (cresce / 2).ceil(), larg = 3 + (cresce / 2).floor();
        final r0 = 3, c0 = (Lagoa.w - larg) ~/ 2;
        for (var r = r0; r < r0 + alt && r < Lagoa.h; r++) {
          for (var c = c0; c < c0 + larg; c++) {
            out.add(Pos(r, c));
          }
        }
      case 1: // faixas
        for (var r = 3; r < 3 + 2 + (cresce > 2 ? 1 : 0); r += 1) {
          for (var c = 0; c < Lagoa.w; c++) {
            if ((r + c).isEven || cresce >= 2) out.add(Pos(r, c));
          }
        }
      default: // losango
        final raio = 1 + (cresce / 2).ceil();
        const rc = 4, cc = 3;
        for (var r = 1; r < Lagoa.h; r++) {
          for (var c = 0; c < Lagoa.w; c++) {
            if ((r - rc).abs() + (c - cc).abs() <= raio) out.add(Pos(r, c));
          }
        }
    }
    return out.toList();
  }

  static final _cache = <int, Fase>{};
  static Fase numero(int n) => _cache[n] ??= _gera(n);

  static Fase _gera(int n) {
    final s = SorteioSeed(n * 7919 + 17);
    final seed = n * 7919 + 17;
    final p = _pressao(n);
    final dif = _dificuldade(n);
    final tipo = _tipo(n, s);
    final extra = switch (dif) {
      Dificuldade.dificil => -2,
      Dificuldade.alivio => 3,
      Dificuldade.normal => 0,
    };
    final fator = switch (dif) {
      Dificuldade.dificil => 1.12,
      Dificuldade.alivio => 0.85,
      Dificuldade.normal => 1.0,
    };
    int folga(int base) => (base + extra - p * 0.35).round().clamp(9, 40);

    switch (tipo) {
      case _Tipo.pontos:
        final j = folga(n <= 2 ? 14 : 18);
        return Fase(
          numero: n,
          config: ConfigLagoa(seed: seed),
          jogadas: j,
          dificuldade: dif,
          metaPontos: (_meta(j, p, n) * fator / 50).round() * 50,
        );
      case _Tipo.filhotes:
        final qtd = n == 3 ? 1 : (n < 10 ? 2 : (n < 24 ? 3 : 4));
        return Fase(
          numero: n,
          config: ConfigLagoa(seed: seed, filhotes: _filhotes(qtd, n, s)),
          jogadas: folga(n == 3 ? 16 : 13 + qtd * 5),
          dificuldade: dif,
          metaFilhotes: qtd,
        );
      case _Tipo.coleta:
        final j = folga(18);
        return Fase(
          numero: n,
          config: ConfigLagoa(seed: seed),
          jogadas: j,
          dificuldade: dif,
          coletarTipo: s.ate(Lagoa.tipos),
          coletarQtd: (j * (2.3 + p * 0.07) * fator).round(),
        );
      case _Tipo.lodo:
        final lodo = _lodo(n, s);
        return Fase(
          numero: n,
          config: ConfigLagoa(seed: seed, lodo: lodo),
          jogadas: folga(9 + (lodo.length * 0.4).round()),
          dificuldade: dif,
          limparLodo: true,
        );
      case _Tipo.lodoFilhotes:
        final lodo = _lodo(n, s);
        final qtd = (n / 10).ceil().clamp(1, 3);
        return Fase(
          numero: n,
          config: ConfigLagoa(
            seed: seed,
            lodo: lodo,
            filhotes: _filhotes(qtd, n, s),
          ),
          jogadas: folga(12 + qtd * 4 + (lodo.length * 0.35).round()),
          dificuldade: dif,
          metaFilhotes: qtd,
          limparLodo: true,
        );
    }
  }

  static int _meta(int jogadas, double p, int n) {
    final v = jogadas * (_pontosPorJogada + _pontosSubida * p);
    return (v / 50).round() * 50;
  }
}
