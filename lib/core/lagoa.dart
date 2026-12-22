import 'rng.dart';

/// As regras da Lagoa, sem tela. Mesma semente + mesmas jogadas = mesmo
/// resultado: é o que permite ao servidor conferir uma partida.

class Pos {
  const Pos(this.r, this.c);
  final int r, c;

  @override
  bool operator ==(Object other) =>
      other is Pos && other.r == r && other.c == c;

  @override
  int get hashCode => r * 31 + c;

  @override
  String toString() => '($r,$c)';
}

enum Especial { linhaH, linhaV, pa, redemoinho }

/// Ferramentas que o jogador usa numa casa. Não gastam jogada.
enum Ferramenta { martelo, pa, redemoinho }

/// Especial já colocado no tabuleiro no início da partida.
class Presente {
  const Presente(this.pos, this.especial);
  final Pos pos;
  final Especial especial;
}

/// Tronco caído na lagoa: ocupa a casa e aguenta [camadas] golpes.
class Tronco {
  const Tronco(this.pos, [this.camadas = 1]);
  final Pos pos;
  final int camadas;
}

class Peca {
  Peca(this.id, this.tipo, [this.especial]);
  final int id;

  /// 0 a 4 são frutas; [Lagoa.filhote] é um filhote na bolha.
  final int tipo;
  final Especial? especial;

  bool get eFilhote => tipo == Lagoa.filhote;
  Peca copia() => Peca(id, tipo, especial);
}

class ConfigLagoa {
  const ConfigLagoa({
    required this.seed,
    this.filhotes = const [],
    this.lodo = const [],
    this.tipos = Lagoa.tipos,
    this.presentes = const [],
    this.troncos = const [],
    this.aguape = const [],
  });
  final int seed;
  final List<Pos> filhotes, lodo;

  /// Bloqueios: casas sem fruta que não trocam nem se movem (ver [Lagoa]).
  final List<Tronco> troncos;
  final List<Pos> aguape;

  /// Quantas frutas entram em jogo (4 nas primeiras fases).
  final int tipos;
  final List<Presente> presentes;
}

class Troca {
  const Troca(this.a, this.b);
  final Pos a, b;
}

/// O que aconteceu numa jogada, passo a passo, para a tela animar.
sealed class Passo {}

class CelaLimpa {
  const CelaLimpa(this.pos, this.id, this.tipo);
  final Pos pos;
  final int id, tipo;
}

class PecaCriada {
  const PecaCriada(this.pos, this.peca);
  final Pos pos;
  final Peca peca;
}

/// Golpe num bloqueio. [restam] são as camadas que sobraram (0 = a casa
/// ficou livre).
class Dano {
  const Dano(this.pos, this.restam, {this.aguape = false});
  final Pos pos;
  final int restam;
  final bool aguape;
}

class Limpeza extends Passo {
  Limpeza(
    this.celas,
    this.criadas,
    this.lodoLimpo,
    this.ganho,
    this.nivel,
    this.disparos, [
    this.danos = const [],
  ]);
  final List<CelaLimpa> celas;
  final List<PecaCriada> criadas;
  final List<Pos> lodoLimpo;
  final int ganho, nivel, disparos;

  /// Troncos e aguapés atingidos nesta limpeza.
  final List<Dano> danos;
}

class Movimento {
  const Movimento(this.id, this.c, this.de, this.para);
  final int id, c, de, para;
}

class Entrada {
  const Entrada(this.peca, this.c, this.de, this.para);
  final Peca peca;
  final int c, de, para;
}

class Subida extends Passo {
  Subida(this.movimentos, this.entradas);
  final List<Movimento> movimentos;
  final List<Entrada> entradas;
}

class Resgate extends Passo {
  Resgate(this.colunas, this.ids, this.ganho);
  final List<int> colunas, ids;
  final int ganho;
}

class Embaralhada extends Passo {}

/// O aguapé cresceu: a planta em [de] cobriu a fruta [id] em [para].
class Espalha extends Passo {
  Espalha(this.de, this.para, this.id);
  final Pos de, para;
  final int id;
}

class Resultado {
  Resultado(this.passos, this.ganho, this.niveis, this.grande, this.limpas);
  final List<Passo> passos;
  final int ganho, niveis, limpas;

  /// Juntou 4 ou mais, ou disparou um especial.
  final bool grande;
}

class _Grupo {
  _Grupo(this.celas, this.maior, this.especial, this.tipo);
  final List<Pos> celas, maior;
  final Especial? especial;
  final int tipo;
}

class _Seq {
  _Seq(this.celas, this.horizontal);
  final List<Pos> celas;
  final bool horizontal;
}

/// Troncos e aguapés ("bloqueios") ocupam uma casa: não são fruta, não
/// trocam, não combinam e não se movem. Levam um golpe por limpeza quando uma
/// combinação acontece numa casa vizinha (cima, baixo, lados) ou quando um
/// especial ou ferramenta os atinge. Sem camadas, a casa fica livre.
///
/// Gravidade com bloqueios: as frutas continuam subindo pela coluna e passam
/// por trás do bloqueio, que fica parado no lugar. É a regra mais simples de
/// ler (a coluna nunca "trava" embaixo de um tronco) e não muda nada nas
/// lagoas sem bloqueio. O filhote é salvo na primeira casa livre do alto da
/// coluna: o tronco não segura ninguém embaixo dele.
///
/// O aguapé tem uma camada e cresce: ao fim de uma troca em que nenhum
/// aguapé foi destruído, um deles cobre uma fruta comum vizinha (nunca
/// filhote nem especial), até o teto de [maxAguape] casas. Quem cresce e para
/// onde sai de um sorteio próprio da partida, separado do que escolhe as
/// frutas.
class Lagoa {
  Lagoa._(
    this.seed,
    this.rng,
    this.cel,
    this.lodo,
    this.nTipos,
    this.tronco,
    this.aguape,
    this.rngAguape,
  );

  static const w = 7, h = 8, tipos = 5, filhote = -1;

  /// Pontos: a sequência de combos multiplica devagar e tem teto, para a
  /// sorte das frutas que entram não decidir uma Corrida.
  static const _porFruta = 10, _porDisparo = 15, _porCriado = 20;
  static const _porGolpe = 20;

  /// O aguapé para de crescer quando cobre este tanto de casas.
  static const maxAguape = 12;
  static const pontosFilhote = 100, _tetoMultiplicador = 6;

  static int _pontos(int base, int nivel) {
    final m =
        2 +
        (nivel - 1 > _tetoMultiplicador - 2
            ? _tetoMultiplicador - 2
            : nivel - 1);
    return base * m ~/ 2;
  }

  final int seed;

  /// Frutas em jogo nesta partida; [tipos] é o máximo do jogo.
  final int nTipos;
  final List<int> rng;
  final List<List<Peca?>> cel;
  final List<List<bool>> lodo;

  /// Camadas de tronco em cada casa (0 = sem tronco) e casas com aguapé.
  final List<List<int>> tronco;
  final List<List<bool>> aguape;

  /// Estado do sorteio do crescimento do aguapé.
  int rngAguape;
  int nid = 1, pontos = 0, resgatados = 0;
  final List<int> coletadas = List.filled(tipos, 0);

  /// Jogadas feitas: trocas (r1,c1,r2,c2), bicadas de coluna (c) e
  /// ferramentas (índice da ferramenta,r,c).
  final List<List<int>> log = [];

  static bool dentro(int r, int c) => r >= 0 && r < h && c >= 0 && c < w;

  factory Lagoa.nova(ConfigLagoa cfg) {
    for (var tentativa = 0; tentativa < 200; tentativa++) {
      final seed = _int32(cfg.seed + tentativa * 977);
      final l = Lagoa._(
        cfg.seed,
        [for (var c = 0; c < w; c++) Rng32.mult(seed, 31) + c * 104729],
        List.generate(h, (_) => List<Peca?>.filled(w, null)),
        List.generate(h, (_) => List<bool>.filled(w, false)),
        cfg.tipos,
        List.generate(h, (_) => List<int>.filled(w, 0)),
        List.generate(h, (_) => List<bool>.filled(w, false)),
        Rng32.mult(seed, 2654435761),
      );
      for (final p in cfg.lodo) {
        l.lodo[p.r][p.c] = true;
      }
      for (final t in cfg.troncos) {
        l.tronco[t.pos.r][t.pos.c] = t.camadas;
      }
      for (final p in cfg.aguape) {
        l.aguape[p.r][p.c] = true;
      }
      for (final p in cfg.filhotes) {
        l.cel[p.r][p.c] = l._peca(filhote);
      }
      for (var r = 0; r < h; r++) {
        for (var c = 0; c < w; c++) {
          if (l.cel[r][c] != null || l.bloqueada(r, c)) continue;
          int t;
          var guarda = 0;
          do {
            t = l._sorteia(c) % l.nTipos;
            guarda++;
          } while (guarda < 40 && l._fariaTrio(r, c, t));
          l.cel[r][c] = l._peca(t);
        }
      }
      if (l._grupos().isEmpty && l.trocasValidas().length >= 3) {
        l._colocaPresentes(cfg.presentes);
        return l;
      }
    }
    throw StateError('Não foi possível gerar a lagoa');
  }

  static int _int32(int v) {
    final u = v & Rng32.mascara;
    return u >= 0x80000000 ? u - 0x100000000 : u;
  }

  void _colocaPresentes(List<Presente> lista) {
    for (final x in lista) {
      final p = cel[x.pos.r][x.pos.c];
      if (p != null && !p.eFilhote) {
        cel[x.pos.r][x.pos.c] = Peca(p.id, p.tipo, x.especial);
      }
    }
  }

  bool _fariaTrio(int r, int c, int t) {
    bool igual(int rr, int cc) => cel[rr][cc]?.tipo == t;
    return (c >= 2 && igual(r, c - 1) && igual(r, c - 2)) ||
        (r >= 2 && igual(r - 1, c) && igual(r - 2, c));
  }

  int _sorteia(int c) {
    final (s, v) = Rng32.proximo(rng[c]);
    rng[c] = s;
    return v;
  }

  Peca _peca(int t, [Especial? e]) => Peca(nid++, t, e);

  Lagoa copia() {
    final l = Lagoa._(
      seed,
      List.of(rng),
      [
        for (final linha in cel) [for (final p in linha) p?.copia()],
      ],
      [for (final linha in lodo) List.of(linha)],
      nTipos,
      [for (final linha in tronco) List.of(linha)],
      [for (final linha in aguape) List.of(linha)],
      rngAguape,
    );
    l.nid = nid;
    l.pontos = pontos;
    l.resgatados = resgatados;
    l.coletadas.setAll(0, coletadas);
    l.log.addAll(log);
    return l;
  }

  int get lodoRestante => lodo.fold(0, (n, l) => n + l.where((x) => x).length);

  /// Casa ocupada por tronco ou aguapé.
  bool bloqueada(int r, int c) => tronco[r][c] > 0 || aguape[r][c];

  /// Primeira casa livre do alto da coluna (onde o filhote é salvo); [h] se a
  /// coluna inteira estiver bloqueada.
  int topo(int c) {
    var r = 0;
    while (r < h && bloqueada(r, c)) {
      r++;
    }
    return r;
  }

  /// Troncos que ainda estão no tabuleiro (qualquer camada).
  int get troncosRestantes =>
      tronco.fold(0, (n, l) => n + l.where((x) => x > 0).length);

  /// Golpes que faltam para quebrar todos os troncos.
  int get camadasTronco =>
      tronco.fold(0, (n, l) => n + l.fold(0, (a, b) => a + b));

  int get aguapeRestante =>
      aguape.fold(0, (n, l) => n + l.where((x) => x).length);

  int get filhotesNoTabuleiro =>
      cel.fold(0, (n, l) => n + l.where((p) => p?.eFilhote ?? false).length);

  /// Sequências de 3 ou mais; as que se cruzam viram um grupo só.
  List<_Grupo> _grupos() {
    final seqs = <_Seq>[];
    void varre(int fora, int dentroMax, Peca? Function(int, int) em, bool h_) {
      for (var a = 0; a < fora; a++) {
        var b = 0;
        while (b < dentroMax) {
          final p = em(a, b);
          if (p == null || p.eFilhote) {
            b++;
            continue;
          }
          var e = b + 1;
          while (e < dentroMax && em(a, e)?.tipo == p.tipo) {
            e++;
          }
          if (e - b >= 3) {
            seqs.add(
              _Seq([
                for (var i = b; i < e; i++) h_ ? Pos(a, i) : Pos(i, a),
              ], h_),
            );
          }
          b = e;
        }
      }
    }

    varre(h, w, (r, c) => cel[r][c], true);
    varre(w, h, (c, r) => cel[r][c], false);
    if (seqs.isEmpty) return const [];

    final pai = List.generate(seqs.length, (i) => i);
    int acha(int i) => pai[i] == i ? i : (pai[i] = acha(pai[i]));
    final dono = <Pos, int>{};
    for (var i = 0; i < seqs.length; i++) {
      for (final p in seqs[i].celas) {
        final d = dono[p];
        if (d != null) {
          pai[acha(i)] = acha(d);
        } else {
          dono[p] = i;
        }
      }
    }

    final porRaiz = <int, List<_Seq>>{};
    for (var i = 0; i < seqs.length; i++) {
      (porRaiz[acha(i)] ??= []).add(seqs[i]);
    }

    return [
      for (final lista in porRaiz.values)
        () {
          final celas = <Pos>{for (final s in lista) ...s.celas}.toList();
          var maior = lista.first;
          for (final s in lista) {
            if (s.celas.length > maior.celas.length) maior = s;
          }
          final cruza =
              lista.any((s) => s.horizontal) && lista.any((s) => !s.horizontal);
          Especial? e;
          if (maior.celas.length >= 5) {
            e = Especial.redemoinho;
          } else if (cruza) {
            e = Especial.pa;
          } else if (maior.celas.length == 4) {
            e = maior.horizontal ? Especial.linhaH : Especial.linhaV;
          }
          final p0 = maior.celas.first;
          return _Grupo(celas, maior.celas, e, cel[p0.r][p0.c]!.tipo);
        }(),
    ];
  }

  Subida _assenta() {
    final mov = <Movimento>[];
    final ent = <Entrada>[];
    for (var c = 0; c < w; c++) {
      // As casas bloqueadas ficam de fora: as frutas passam por trás delas.
      final livres = [
        for (var r = 0; r < h; r++)
          if (!bloqueada(r, c)) r,
      ];
      var escreve = 0;
      for (final r in livres) {
        final p = cel[r][c];
        if (p == null) continue;
        final para = livres[escreve];
        if (r != para) {
          mov.add(Movimento(p.id, c, r, para));
          cel[para][c] = p;
          cel[r][c] = null;
        }
        escreve++;
      }
      var fila = 0;
      for (var i = escreve; i < livres.length; i++) {
        final r = livres[i];
        final p = _peca(_sorteia(c) % nTipos);
        cel[r][c] = p;
        ent.add(Entrada(p.copia(), c, h + fila, r));
        fila++;
      }
    }
    return Subida(mov, ent);
  }

  bool podeTrocar(Pos a, Pos b) {
    if ((a.r - b.r).abs() + (a.c - b.c).abs() != 1) return false;
    if (!dentro(a.r, a.c) || !dentro(b.r, b.c)) return false;
    final pa = cel[a.r][a.c], pb = cel[b.r][b.c];
    if (pa == null || pb == null) return false;
    if ((pa.especial != null && !pb.eFilhote) ||
        (pb.especial != null && !pa.eFilhote)) {
      return true;
    }
    cel[a.r][a.c] = pb;
    cel[b.r][b.c] = pa;
    final ok = _grupos().isNotEmpty;
    cel[a.r][a.c] = pa;
    cel[b.r][b.c] = pb;
    return ok;
  }

  List<Troca> trocasValidas() {
    final out = <Troca>[];
    for (var r = 0; r < h; r++) {
      for (var c = 0; c < w; c++) {
        final a = Pos(r, c);
        if (c + 1 < w && podeTrocar(a, Pos(r, c + 1))) {
          out.add(Troca(a, Pos(r, c + 1)));
        }
        if (r + 1 < h && podeTrocar(a, Pos(r + 1, c))) {
          out.add(Troca(a, Pos(r + 1, c)));
        }
      }
    }
    return out;
  }

  void _embaralha() {
    final vagas = <Pos>[];
    final saco = <Peca>[];
    for (var r = 0; r < h; r++) {
      for (var c = 0; c < w; c++) {
        final p = cel[r][c];
        if (p != null && !p.eFilhote) {
          vagas.add(Pos(r, c));
          saco.add(p);
        }
      }
    }
    for (var t = 0; t < 80; t++) {
      for (var i = saco.length - 1; i > 0; i--) {
        final j = _sorteia(0) % (i + 1);
        final x = saco[i];
        saco[i] = saco[j];
        saco[j] = x;
      }
      for (var i = 0; i < vagas.length; i++) {
        cel[vagas[i].r][vagas[i].c] = saco[i];
      }
      if (_grupos().isEmpty && trocasValidas().isNotEmpty) return;
    }
  }

  Resultado _resolve({
    List<Pos> dispara = const [],
    List<Pos> forcadas = const [],
    List<Pos> preferidas = const [],
    Map<Pos, int> corDe = const {},
    bool checaTravada = true,
    bool cresce = false,
  }) {
    final passos = <Passo>[];
    var nivel = 0, ganho = 0, limpasTotal = 0;
    var grande = false, aguapeQuebrado = false;
    var fogo = dispara, forca = forcadas;

    for (;;) {
      final grupos = _grupos();
      if (grupos.isEmpty && fogo.isEmpty && forca.isEmpty) break;
      nivel++;

      final limpar = <Pos, CelaLimpa>{};
      final fila = <(Pos, Peca)>[];
      final golpes = <Pos>{};
      var disparos = 0;
      void adiciona(int r, int c) {
        if (!dentro(r, c)) return;
        final pos = Pos(r, c);
        if (bloqueada(r, c)) {
          golpes.add(pos);
          return;
        }
        final p = cel[r][c];
        if (p == null || p.eFilhote || limpar.containsKey(pos)) return;
        limpar[pos] = CelaLimpa(pos, p.id, p.tipo);
        if (p.especial != null) fila.add((pos, p));
      }

      final criar = <(Pos, int, Especial)>[];
      for (final g in grupos) {
        if (g.celas.length >= 4) grande = true;
        for (final p in g.celas) {
          adiciona(p.r, p.c);
          for (final (dr, dc) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
            final r = p.r + dr, c = p.c + dc;
            if (dentro(r, c) && bloqueada(r, c)) golpes.add(Pos(r, c));
          }
        }
        final e = g.especial;
        if (e != null) {
          Pos? escolhida;
          for (final x in preferidas) {
            if (g.celas.contains(x)) {
              escolhida = x;
              break;
            }
          }
          criar.add((escolhida ?? g.maior[g.maior.length ~/ 2], g.tipo, e));
        }
      }
      for (final p in fogo) {
        adiciona(p.r, p.c);
      }
      for (final p in forca) {
        adiciona(p.r, p.c);
      }
      fogo = const [];
      forca = const [];

      while (fila.isNotEmpty) {
        final (pos, p) = fila.removeAt(0);
        disparos++;
        grande = true;
        switch (p.especial!) {
          case Especial.linhaH:
            for (var i = 0; i < w; i++) {
              adiciona(pos.r, i);
            }
          case Especial.linhaV:
            for (var i = 0; i < h; i++) {
              adiciona(i, pos.c);
            }
          case Especial.pa:
            for (var i = -1; i <= 1; i++) {
              for (var j = -1; j <= 1; j++) {
                adiciona(pos.r + i, pos.c + j);
              }
            }
          case Especial.redemoinho:
            final cor = corDe[pos] ?? p.tipo;
            for (var i = 0; i < h; i++) {
              for (var j = 0; j < w; j++) {
                if (cel[i][j]?.tipo == cor) adiciona(i, j);
              }
            }
        }
      }

      final lista = limpar.values.toList();
      final lodoLimpo = <Pos>[];
      for (final x in lista) {
        cel[x.pos.r][x.pos.c] = null;
        coletadas[x.tipo]++;
        if (lodo[x.pos.r][x.pos.c]) {
          lodo[x.pos.r][x.pos.c] = false;
          lodoLimpo.add(x.pos);
        }
      }
      final danos = <Dano>[];
      for (final q in golpes) {
        if (aguape[q.r][q.c]) {
          aguape[q.r][q.c] = false;
          aguapeQuebrado = true;
          danos.add(Dano(q, 0, aguape: true));
        } else {
          danos.add(Dano(q, --tronco[q.r][q.c]));
        }
      }
      final criadas = <PecaCriada>[];
      final usadas = <Pos>{};
      for (final (pos, tipo, e) in criar) {
        if (!usadas.add(pos)) continue;
        final p = _peca(tipo, e);
        cel[pos.r][pos.c] = p;
        criadas.add(PecaCriada(pos, p.copia()));
      }
      final ganhou = _pontos(
        lista.length * _porFruta +
            disparos * _porDisparo +
            criadas.length * _porCriado +
            danos.length * _porGolpe,
        nivel,
      );
      ganho += ganhou;
      limpasTotal += lista.length;
      passos.add(
        Limpeza(lista, criadas, lodoLimpo, ganhou, nivel, disparos, danos),
      );
      passos.add(_assenta());

      for (;;) {
        final colunas = <int>[], ids = <int>[];
        for (var c = 0; c < w; c++) {
          final t = topo(c);
          if (t >= h) continue;
          final p = cel[t][c];
          if (p != null && p.eFilhote) {
            colunas.add(c);
            ids.add(p.id);
            cel[t][c] = null;
            resgatados++;
          }
        }
        if (colunas.isEmpty) break;
        final bonus = colunas.length * pontosFilhote;
        ganho += bonus;
        passos.add(Resgate(colunas, ids, bonus));
        passos.add(_assenta());
      }
    }

    if (cresce && !aguapeQuebrado) {
      final e = _cresceAguape();
      if (e != null) passos.add(e);
    }
    if (checaTravada && trocasValidas().isEmpty) {
      _embaralha();
      passos.add(Embaralhada());
    }
    pontos += ganho;
    return Resultado(passos, ganho, nivel, grande, limpasTotal);
  }

  /// Um aguapé cobre uma fruta comum vizinha. Candidatos em ordem de leitura
  /// (aguapé por linha e coluna; vizinho em cima, embaixo, esquerda, direita)
  /// e um sorteio do gerador próprio do aguapé.
  Espalha? _cresceAguape() {
    if (aguapeRestante >= maxAguape) return null;
    final opcoes = <(Pos, Pos)>[];
    for (var r = 0; r < h; r++) {
      for (var c = 0; c < w; c++) {
        if (!aguape[r][c]) continue;
        for (final (dr, dc) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
          final rr = r + dr, cc = c + dc;
          if (!dentro(rr, cc)) continue;
          final p = cel[rr][cc];
          if (p == null || p.eFilhote || p.especial != null) continue;
          opcoes.add((Pos(r, c), Pos(rr, cc)));
        }
      }
    }
    if (opcoes.isEmpty) return null;
    final (s, v) = Rng32.proximo(rngAguape);
    rngAguape = s;
    final (de, para) = opcoes[v % opcoes.length];
    final id = cel[para.r][para.c]!.id;
    cel[para.r][para.c] = null;
    aguape[para.r][para.c] = true;
    return Espalha(de, para, id);
  }

  /// Faz a troca; null se ela não for válida.
  Resultado? troca(Pos a, Pos b, {bool checaTravada = true}) {
    if (!podeTrocar(a, b)) return null;
    final pa = cel[a.r][a.c]!, pb = cel[b.r][b.c]!;
    cel[a.r][a.c] = pb;
    cel[b.r][b.c] = pa;
    log.add([a.r, a.c, b.r, b.c]);
    final dispara = <Pos>[];
    final corDe = <Pos, int>{};
    if (pb.especial != null && !pa.eFilhote) {
      dispara.add(a);
      if (pb.especial == Especial.redemoinho && pa.especial == null) {
        corDe[a] = pa.tipo;
      }
    }
    if (pa.especial != null && !pb.eFilhote) {
      dispara.add(b);
      if (pa.especial == Especial.redemoinho && pb.especial == null) {
        corDe[b] = pb.tipo;
      }
    }
    return _resolve(
      dispara: dispara,
      corDe: corDe,
      preferidas: [b, a],
      checaTravada: checaTravada,
      cresce: true,
    );
  }

  /// A bicada do tucano: limpa a coluna inteira (menos filhotes).
  Resultado coluna(int c) {
    log.add([c]);
    return _resolve(forcadas: [for (var r = 0; r < h; r++) Pos(r, c)]);
  }

  /// Usa uma ferramenta na casa [p]; null se ali não houver fruta.
  /// Martelo limpa a linha, Pá limpa em volta e Redemoinho limpa todas as
  /// frutas iguais à tocada. Filhotes nunca são atingidos. Martelo e Pá
  /// também podem ser usados direto num tronco ou aguapé.
  Resultado? ferramenta(Ferramenta f, Pos p) {
    if (!dentro(p.r, p.c)) return null;
    final alvo = cel[p.r][p.c];
    final bloqueio = bloqueada(p.r, p.c) && f != Ferramenta.redemoinho;
    if (!bloqueio && (alvo == null || alvo.eFilhote)) return null;
    log.add([f.index, p.r, p.c]);
    return _resolve(forcadas: _areaFerramenta(f, p, alvo?.tipo ?? -2));
  }

  List<Pos> _areaFerramenta(Ferramenta f, Pos p, int tipo) => switch (f) {
    Ferramenta.martelo => [for (var c = 0; c < w; c++) Pos(p.r, c)],
    Ferramenta.pa => [
      for (var r = p.r - 1; r <= p.r + 1; r++)
        for (var c = p.c - 1; c <= p.c + 1; c++) Pos(r, c),
    ],
    Ferramenta.redemoinho => [
      for (var r = 0; r < h; r++)
        for (var c = 0; c < w; c++)
          if (cel[r][c]?.tipo == tipo) Pos(r, c),
    ],
  };

  /// Refaz uma partida só com a semente e as jogadas.
  static Lagoa? refaz(ConfigLagoa cfg, List<List<int>> log) {
    final l = Lagoa.nova(cfg);
    for (final m in log) {
      if (m.length == 1) {
        l.coluna(m[0]);
      } else if (m.length == 3) {
        if (l.ferramenta(Ferramenta.values[m[0]], Pos(m[1], m[2])) == null) {
          return null;
        }
      } else if (l.troca(Pos(m[0], m[1]), Pos(m[2], m[3])) == null) {
        return null;
      }
    }
    return l;
  }
}
