import 'dart:math' show max, min;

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
    this.quebrarTroncos = false,
    this.limparAguape = false,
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

  /// Metas dos bloqueios (fase 101 em diante): quebrar todos os troncos e
  /// limpar todo o aguapé.
  final bool quebrarTroncos, limparAguape;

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
          troncos: config.troncos,
          aguape: config.aguape,
        ),
        jogadas: jogadas ?? this.jogadas,
        dificuldade: dificuldade,
        metaPontos: metaPontos,
        metaFilhotes: metaFilhotes,
        limparLodo: limparLodo,
        quebrarTroncos: quebrarTroncos,
        limparAguape: limparAguape,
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
      (!quebrarTroncos || l.troncosRestantes == 0) &&
      (!limparAguape || l.aguapeRestante == 0) &&
      (coletarTipo == null || l.coletadas[coletarTipo!] >= coletarQtd!);
}

enum _Tipo {
  pontos,
  filhotes,
  coleta,
  lodo,
  lodoFilhotes,
  coletaFilhotes,
  troncos,
  troncosFilhotes,
  aguape,
  aguapeTroncos,
}

/// Fases geradas a partir do número: a fase 17 é igual para todo mundo.
/// Dente de serra: quatro fases de subida, uma difícil e uma de alívio. A
/// estrutura sai de [base]; jogadas, metas de pontos e sementes vêm da tabela
/// medida pelo robô em `fases_calibradas.dart`.
abstract final class Fases {
  static const total = 300;

  /// Primeira fase com troncos, com troncos de 2 camadas e com aguapé.
  static const faseTroncos = 101, faseTroncos2 = 130, faseAguape = 151;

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
            for (final r in const [6, 5, 7, 4, 3, 2, 1, 0])
              if (!f.config.filhotes.contains(Pos(r, c)) &&
                  !_bloqueios(f.config).contains(Pos(r, c)))
                Pos(r, c),
          ].first,
          e,
        ),
    ];
  }

  static Set<Pos> _bloqueios(ConfigLagoa c) => {
    for (final t in c.troncos) t.pos,
    ...c.aguape,
  };

  // Calibrados com tool/simulate.dart.
  static const _pontosPorJogada = 165.0, _pontosSubida = 13.0;

  /// A fase 101 apresenta os troncos: fica normal em vez de difícil.
  static Dificuldade _dificuldade(int n) => switch ((n - 1) % 6) {
    4 when n > 10 && n != faseTroncos => Dificuldade.dificil,
    5 => Dificuldade.alivio,
    _ => Dificuldade.normal,
  };

  /// Pressão da fase: cresce devagar, salta na difícil e cai no alívio.
  /// Depois da fase 102 o ciclo pesa menos (0,3 por ciclo): a pressão das
  /// fases 101 a 300 cresce devagar, sem estourar jogadas nem metas.
  static double _pressao(int n) {
    final c = (n - 1) ~/ 6, pos = (n - 1) % 6;
    final ciclo = c <= 16 ? c.toDouble() : 16 + (c - 16) * 0.3;
    return ciclo +
        switch (pos) {
          4 => 1.5,
          5 => -0.5,
          _ => pos * 0.25,
        };
  }

  static _Tipo _tipo(int n, SorteioSeed s) {
    if (n > 100) return _tipoNovo(n, s);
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

  /// Fases 101 em diante: os troncos entram (sozinhos como meta ou no meio
  /// das metas de antes) e, da 151 em diante, o aguapé.
  static _Tipo _tipoNovo(int n, SorteioSeed s) {
    switch (n) {
      case faseTroncos || 102 || faseTroncos2:
        return _Tipo.troncos;
      case faseAguape || 152:
        return _Tipo.aguape;
      case 105:
        return _Tipo.troncosFilhotes;
      case 160:
        return _Tipo.aguapeTroncos;
    }
    final lista = [
      _Tipo.troncos,
      _Tipo.troncos,
      _Tipo.troncosFilhotes,
      _Tipo.filhotes,
      _Tipo.coleta,
      _Tipo.lodo,
      _Tipo.pontos,
      _Tipo.lodoFilhotes,
      _Tipo.coletaFilhotes,
      if (n >= faseAguape) ...[_Tipo.aguape, _Tipo.aguape, _Tipo.aguapeTroncos],
    ];
    final tipo = lista[s.ate(lista.length)];
    // Alívio é alívio: as metas duplas batiam no teto de jogadas e o robô
    // vencia só 63% (fases 192 e 240). Nelas fica só a meta simples.
    if (_dificuldade(n) != Dificuldade.alivio) return tipo;
    return switch (tipo) {
      _Tipo.lodoFilhotes => _Tipo.filhotes,
      _Tipo.coletaFilhotes => _Tipo.coleta,
      _ => tipo,
    };
  }

  /// Formas dos troncos. Cada bloco de 10 fases sorteia entre duas formas
  /// próprias, para o tabuleiro mudar bastante ao longo do mapa.
  static const _formas = <List<(int, int)>>[
    // linha
    [(3, 1), (3, 2), (3, 3), (3, 4), (3, 5), (3, 0), (3, 6)],
    // cantos
    [(2, 0), (2, 6), (6, 0), (6, 6), (2, 1), (2, 5), (6, 1), (6, 5)],
    // cruz
    [(4, 3), (3, 3), (5, 3), (4, 2), (4, 4), (2, 3), (4, 1), (4, 5)],
    // moldura
    [(3, 2), (3, 4), (5, 2), (5, 4), (3, 3), (5, 3), (4, 2), (4, 4)],
    // diagonal
    [(2, 1), (3, 2), (4, 3), (5, 4), (6, 5), (1, 0), (7, 6)],
    // pilares
    [(3, 1), (4, 1), (3, 5), (4, 5), (5, 1), (5, 5), (2, 1), (2, 5)],
    // xadrez
    [(3, 1), (3, 3), (3, 5), (5, 2), (5, 4), (5, 0), (5, 6), (1, 3)],
    // ponte (dois braços com vão no meio)
    [(2, 0), (2, 1), (2, 5), (2, 6), (2, 2), (2, 4), (5, 3)],
    // ilhas 2x2
    [(3, 1), (3, 2), (4, 1), (4, 2), (3, 4), (3, 5), (4, 4), (4, 5)],
    // escada
    [(6, 1), (5, 2), (4, 3), (3, 4), (2, 5), (5, 1), (4, 2), (3, 3)],
  ];

  /// Troncos da fase, fora das casas em [ocupadas]. Como meta são de 6 a 15
  /// troncos ([menos] a menos quando dividem a fase com filhotes); como
  /// enfeite de outra meta, 2 a 4. De [faseTroncos2] em diante
  /// uma parte deles tem 2 camadas (nunca nas fases de alívio).
  static List<Tronco> _troncos(
    int n,
    SorteioSeed s,
    Set<Pos> ocupadas, {
    required bool meta,
    int menos = 0,
  }) {
    final bloco = (n - faseTroncos) ~/ 10;
    final k = (bloco + s.ate(2) * 5) % _formas.length;
    // Como meta, a forma do bloco ganha a companhia de uma segunda forma.
    final forma = [
      ..._formas[k],
      if (meta) ..._formas[(k + 3) % _formas.length],
    ];
    final alivio = _dificuldade(n) == Dificuldade.alivio;
    final qtd = meta
        ? max(
            3,
            (alivio ? 6 : (10 + (n - faseTroncos) ~/ 60).clamp(10, 13)) +
                (_dificuldade(n) == Dificuldade.dificil ? 2 : 0) -
                menos,
          )
        : 2 + s.ate(3);
    final duplos = n < faseTroncos2 || alivio
        ? 0.0
        : (0.35 + (n - faseTroncos2) / 170 * 0.5).clamp(0.35, 0.85) *
              (meta ? 1 : 0.5);
    final out = <Tronco>[];
    for (final (r, c) in forma) {
      if (out.length >= qtd) break;
      final p = Pos(r, c);
      if (ocupadas.contains(p) || out.any((t) => t.pos == p)) continue;
      out.add(Tronco(p, s.proximo() < duplos ? 2 : 1));
    }
    return out;
  }

  static const _manchasAguape = <List<(int, int)>>[
    [(7, 0), (6, 0), (7, 1), (6, 1), (5, 0), (7, 2), (5, 1), (6, 2)],
    [(7, 6), (6, 6), (7, 5), (6, 5), (5, 6), (7, 4), (5, 5), (6, 4)],
    [(5, 3), (4, 3), (5, 2), (5, 4), (6, 3), (4, 2), (4, 4), (6, 2)],
    [(0, 0), (0, 6), (1, 0), (1, 6), (0, 1), (0, 5), (2, 0), (2, 6)],
    [(3, 0), (3, 6), (4, 0), (4, 6), (2, 0), (2, 6), (5, 0), (5, 6)],
  ];

  /// Aguapé da fase: uma ou duas manchas de 3 a 8 casas.
  static List<Pos> _aguape(int n, SorteioSeed s, Set<Pos> ocupadas) {
    final mancha = _manchasAguape[s.ate(_manchasAguape.length)];
    final alivio = _dificuldade(n) == Dificuldade.alivio;
    final qtd = alivio
        ? 3
        : (5 + (n - faseAguape) ~/ 50).clamp(5, 7) +
              (_dificuldade(n) == Dificuldade.dificil ? 1 : 0);
    return [
      for (final (r, c) in mancha)
        if (!ocupadas.contains(Pos(r, c))) Pos(r, c),
    ].take(qtd).toList();
  }

  /// Nas fases 101 em diante, as metas de antes ganham troncos de enfeite
  /// (sem meta) em metade das vezes.
  static List<Tronco> _enfeite(int n, SorteioSeed s, Set<Pos> ocupadas) =>
      n > 100 && s.ate(2) == 0
      ? _troncos(n, s, ocupadas, meta: false)
      : const [];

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
        (n > 10 && _dificuldade(n) == Dificuldade.dificil ? 2 : 0) -
        // Depois da 100, o alívio tem menos lodo.
        (n > 100 && _dificuldade(n) == Dificuldade.alivio ? 3 : 0);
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
      quebrarTroncos: b.quebrarTroncos,
      limparAguape: b.limparAguape,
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
      // Depois da 100, o alívio pede menos frutas.
      Dificuldade.alivio => n > 100 ? 0.72 : 0.85,
      Dificuldade.normal => 1.0,
    };
    // Depois da 100 a folga para de encolher: a pressão sobe pelas metas.
    final pf = n > 100 ? min(p, 17.0) : p;
    int folga(int base) => (base + extra - pf * 0.35).round().clamp(9, 40);
    // Coleta: depois da 100 a quantidade cresce até a pressão 20.
    final pc = n > 100 ? min(p, 20.0) : p;

    switch (tipo) {
      case _Tipo.pontos:
        final j = folga(n <= 2 ? 14 : 18);
        return Fase(
          numero: n,
          config: ConfigLagoa(
            seed: seed,
            tipos: frutas,
            troncos: _enfeite(n, s, const {}),
          ),
          jogadas: j,
          dificuldade: dif,
          metaPontos: (_meta(j, p, n) * fator / 50).round() * 50,
        );
      case _Tipo.filhotes:
        final qtd = _qtdFilhotes(n);
        final filhotes = _filhotes(qtd, n, s);
        return Fase(
          numero: n,
          config: ConfigLagoa(
            seed: seed,
            filhotes: filhotes,
            tipos: frutas,
            troncos: _enfeite(n, s, filhotes.toSet()),
          ),
          jogadas: folga(n == 3 ? 16 : 13 + qtd * 5),
          dificuldade: dif,
          metaFilhotes: qtd,
        );
      case _Tipo.coleta:
        final j = folga(18);
        final alvo = s.ate(frutas);
        return Fase(
          numero: n,
          config: ConfigLagoa(
            seed: seed,
            tipos: frutas,
            troncos: _enfeite(n, s, const {}),
          ),
          jogadas: j,
          dificuldade: dif,
          coletarTipo: alvo,
          coletarQtd: (18 * (2.3 + pc * 0.07) * fator).round(),
        );
      case _Tipo.lodo:
        final lodo = _lodo(n, s);
        return Fase(
          numero: n,
          config: ConfigLagoa(
            seed: seed,
            lodo: lodo,
            tipos: frutas,
            troncos: _enfeite(n, s, lodo.toSet()),
          ),
          jogadas: folga(9 + (lodo.length * 0.4).round()),
          dificuldade: dif,
          limparLodo: true,
        );
      case _Tipo.lodoFilhotes:
        final lodo = _lodo(n, s);
        final qtd = _noAlivio(n, (n / 10).ceil().clamp(1, 3));
        final filhotes = _filhotes(qtd, n, s);
        return Fase(
          numero: n,
          config: ConfigLagoa(
            seed: seed,
            lodo: lodo,
            filhotes: filhotes,
            troncos: _enfeite(n, s, {...lodo, ...filhotes}),
          ),
          jogadas: folga(12 + qtd * 4 + (lodo.length * 0.35).round()),
          dificuldade: dif,
          metaFilhotes: qtd,
          limparLodo: true,
        );
      case _Tipo.coletaFilhotes:
        final qtd = _noAlivio(n, (n / 25).ceil().clamp(2, 3));
        final filhotes = _filhotes(qtd, n, s);
        final alvo = s.ate(Lagoa.tipos);
        return Fase(
          numero: n,
          config: ConfigLagoa(
            seed: seed,
            filhotes: filhotes,
            troncos: _enfeite(n, s, filhotes.toSet()),
          ),
          jogadas: folga(16 + qtd * 4),
          dificuldade: dif,
          metaFilhotes: qtd,
          coletarTipo: alvo,
          coletarQtd: ((26 + pc * 1.1) * fator).round(),
        );
      case _Tipo.troncos:
        final troncos = _troncos(n, s, const {}, meta: true);
        return Fase(
          numero: n,
          config: ConfigLagoa(seed: seed, troncos: troncos),
          jogadas: folga(10 + _camadas(troncos)),
          dificuldade: dif,
          quebrarTroncos: true,
        );
      case _Tipo.troncosFilhotes:
        final qtd = _noAlivio(n, (2 + (n - 100) ~/ 100).clamp(2, 3));
        final filhotes = _filhotes(qtd, n, s);
        // Com filhotes, a meta dos troncos é menor (a partida já é longa).
        final troncos = _troncos(n, s, filhotes.toSet(), meta: true, menos: 5);
        return Fase(
          numero: n,
          config: ConfigLagoa(seed: seed, filhotes: filhotes, troncos: troncos),
          jogadas: folga(10 + qtd * 4 + _camadas(troncos)),
          dificuldade: dif,
          metaFilhotes: qtd,
          quebrarTroncos: true,
        );
      case _Tipo.aguape:
        final aguape = _aguape(n, s, const {});
        return Fase(
          numero: n,
          config: ConfigLagoa(seed: seed, aguape: aguape),
          jogadas: folga(10 + aguape.length * 2),
          dificuldade: dif,
          limparAguape: true,
        );
      case _Tipo.aguapeTroncos:
        final aguape = _aguape(n, s, const {});
        final troncos = _troncos(n, s, aguape.toSet(), meta: false);
        return Fase(
          numero: n,
          config: ConfigLagoa(seed: seed, aguape: aguape, troncos: troncos),
          jogadas: folga(10 + aguape.length * 2 + _camadas(troncos)),
          dificuldade: dif,
          quebrarTroncos: true,
          limparAguape: true,
        );
    }
  }

  static int _camadas(List<Tronco> t) => t.fold(0, (n, x) => n + x.camadas);

  static int _meta(int jogadas, double p, int n) {
    final v = jogadas * (_pontosPorJogada + _pontosSubida * p);
    return (v / 50).round() * 50;
  }
}
