import 'fases_calibradas.dart';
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
    this.sementes = const [],
    this.livre = false,
  });

  final int numero, jogadas;
  final ConfigLagoa config;
  final Dificuldade dificuldade;
  final int? metaPontos, metaFilhotes, coletarTipo, coletarQtd;
  final bool limparLodo;

  /// Partida por pontos sem meta: só termina quando as jogadas acabam.
  final bool livre;

  /// Banco medido pelo robô: da semente normal da fase até a mais fácil.
  final List<int> sementes;

  /// A mesma fase com outra semente, outras jogadas ou especiais de início.
  /// As metas e a disposição de filhotes e lodo não mudam.
  Fase variante({int? semente, int? jogadas, List<Presente>? presentes}) =>
      Fase(
        numero: numero,
        config: ConfigLagoa(
          seed: semente ?? config.seed,
          filhotes: config.filhotes,
          lodo: config.lodo,
          tipos: config.tipos,
          presentes: presentes ?? config.presentes,
        ),
        jogadas: jogadas ?? this.jogadas,
        dificuldade: dificuldade,
        metaPontos: metaPontos,
        metaFilhotes: metaFilhotes,
        limparLodo: limparLodo,
        coletarTipo: coletarTipo,
        coletarQtd: coletarQtd,
        sementes: sementes,
        livre: livre,
      );

  /// Usa a semente do [nivel] de ajuda (0 = normal), limitada ao banco.
  Fase facilitada(int nivel) => sementes.isEmpty
      ? this
      : variante(semente: sementes[nivel.clamp(0, sementes.length - 1)]);

  bool venceu(Lagoa l) =>
      !livre &&
      (metaPontos == null || l.pontos >= metaPontos!) &&
      (metaFilhotes == null || l.resgatados >= metaFilhotes!) &&
      (!limparLodo || l.lodoRestante == 0) &&
      (coletarTipo == null || l.coletadas[coletarTipo!] >= coletarQtd!);
}

enum _Tipo { pontos, filhotes, coleta, lodo, lodoFilhotes, coletaFilhotes }

/// Fases geradas a partir do número: a fase 17 é igual para todo mundo.
/// Dente de serra: quatro fases de subida, uma difícil e uma de alívio. A
/// estrutura sai de [base]; jogadas, metas de pontos e sementes vêm da tabela
/// medida pelo robô em `fases_calibradas.dart`.
abstract final class Fases {
  static const total = 100;

  /// Até esta fase jogam-se só 4 frutas.
  static const ultimaCom4Frutas = 8;

  /// A partir de quando aparecem as ferramentas e a barra de vitórias.
  static const faseFerramentas = 6, faseBarra = 7;

  /// Ajuda invisível: a cada 2 derrotas seguidas na mesma fase, uma semente
  /// mais fácil. Só as derrotas contam; o que o jogador gasta nunca conta.
  static int nivelDeAjuda(int derrotas) => derrotas ~/ 2;

  /// Ferramenta ganha ao vencer pela primeira vez as fases múltiplas de 5.
  static Ferramenta? premio(int n) =>
      n % 5 == 0 ? Ferramenta.values[(n ~/ 5 - 1) % 3] : null;

  /// Estrelas pela sobra de jogadas.
  static int estrelas(int sobra, int jogadas) {
    final k = sobra / jogadas;
    return k >= limite3Estrelas ? 3 : (k >= limite2Estrelas ? 2 : 1);
  }

  static const limite3Estrelas = 0.3, limite2Estrelas = 0.12;

  /// Especiais de início conforme a barra de vitórias: Martelo, Pá, Redemoinho.
  static List<Presente> presentes(Fase f, int barra) {
    const lugares = [
      (1, Especial.linhaH),
      (3, Especial.pa),
      (5, Especial.redemoinho),
    ];
    return [
      for (final (c, e) in lugares.take(barra.clamp(0, lugares.length)))
        Presente(
          [
            for (final r in const [6, 5, 7, 4])
              if (!f.config.filhotes.contains(Pos(r, c))) Pos(r, c),
          ].first,
          e,
        ),
    ];
  }

  // Calibrados com tool/simulate.dart.
  static const _pontosPorJogada = 165.0, _pontosSubida = 13.0;

  static Dificuldade _dificuldade(int n) => switch ((n - 1) % 6) {
    4 when n > 10 => Dificuldade.dificil,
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
      case 13:
        return _Tipo.lodoFilhotes;
      case 31:
        return _Tipo.coletaFilhotes;
    }
    final lista = [
      _Tipo.filhotes,
      _Tipo.coleta,
      _Tipo.lodo,
      _Tipo.filhotes,
      _Tipo.pontos,
      if (n >= 13) _Tipo.lodoFilhotes,
      if (n > 31) _Tipo.coletaFilhotes,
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
    final cresce =
        (n <= 30
            ? (n / 6).floor().clamp(0, 4)
            : (4 + (n - 30) ~/ 25).clamp(4, 6)) +
        (n > 10 && _dificuldade(n) == Dificuldade.dificil ? 2 : 0);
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

  /// Filhotes da fase. As de alívio ficam em no máximo 2.
  static int _qtdFilhotes(int n) =>
      _noAlivio(n, n == 3 ? 1 : (n < 10 ? 2 : (n < 60 ? 3 : 4)));

  static int _noAlivio(int n, int qtd) =>
      _dificuldade(n) == Dificuldade.alivio && qtd > 2 ? 2 : qtd;

  static final _cache = <int, Fase>{};
  static Fase numero(int n) => _cache[n] ??= _calibrada(base(n));

  static Fase _calibrada(Fase b) {
    if (b.numero > fasesCalibradas.length) return b;
    final t = fasesCalibradas[b.numero - 1];
    return Fase(
      numero: b.numero,
      config: b.variante(semente: t[2]).config,
      jogadas: t[0],
      dificuldade: b.dificuldade,
      metaPontos: b.metaPontos == null ? null : _metaNovato(b.numero, t[1]),
      metaFilhotes: b.metaFilhotes,
      limparLodo: b.limparLodo,
      coletarTipo: b.coletarTipo,
      coletarQtd: b.coletarQtd,
      sementes: t.sublist(2),
    );
  }

  /// O robô vence fácil as primeiras fases de pontos; quem está aprendendo não.
  /// As quatro primeiras têm 60% da meta calibrada.
  static int _metaNovato(int fase, int meta) =>
      fase > 4 ? meta : (meta * 0.6 / 50).round() * 50;

  /// A fase antes da calibragem, com a semente de partida do calibrador.
  static Fase base(int n) {
    final s = SorteioSeed(n * 7919 + 17);
    final seed = n * 7919 + 17;
    final frutas = n <= ultimaCom4Frutas ? 4 : Lagoa.tipos;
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
          config: ConfigLagoa(seed: seed, tipos: frutas),
          jogadas: j,
          dificuldade: dif,
          metaPontos: (_meta(j, p, n) * fator / 50).round() * 50,
        );
      case _Tipo.filhotes:
        final qtd = _qtdFilhotes(n);
        return Fase(
          numero: n,
          config: ConfigLagoa(
            seed: seed,
            filhotes: _filhotes(qtd, n, s),
            tipos: frutas,
          ),
          jogadas: folga(n == 3 ? 16 : 13 + qtd * 5),
          dificuldade: dif,
          metaFilhotes: qtd,
        );
      case _Tipo.coleta:
        final j = folga(18);
        return Fase(
          numero: n,
          config: ConfigLagoa(seed: seed, tipos: frutas),
          jogadas: j,
          dificuldade: dif,
          coletarTipo: s.ate(frutas),
          coletarQtd: (18 * (2.3 + p * 0.07) * fator).round(),
        );
      case _Tipo.lodo:
        final lodo = _lodo(n, s);
        return Fase(
          numero: n,
          config: ConfigLagoa(seed: seed, lodo: lodo, tipos: frutas),
          jogadas: folga(9 + (lodo.length * 0.4).round()),
          dificuldade: dif,
          limparLodo: true,
        );
      case _Tipo.lodoFilhotes:
        final lodo = _lodo(n, s);
        final qtd = _noAlivio(n, (n / 10).ceil().clamp(1, 3));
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
      case _Tipo.coletaFilhotes:
        final qtd = _noAlivio(n, (n / 25).ceil().clamp(2, 3));
        return Fase(
          numero: n,
          config: ConfigLagoa(seed: seed, filhotes: _filhotes(qtd, n, s)),
          jogadas: folga(16 + qtd * 4),
          dificuldade: dif,
          metaFilhotes: qtd,
          coletarTipo: s.ate(Lagoa.tipos),
          coletarQtd: ((26 + p * 1.1) * fator).round(),
        );
    }
  }

  static int _meta(int jogadas, double p, int n) {
    final v = jogadas * (_pontosPorJogada + _pontosSubida * p);
    return (v / 50).round() * 50;
  }
}
