import 'dart:async' as a;
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../core/fases.dart';
import '../core/lagoa.dart';
import '../core/rng.dart';
import '../core/robo.dart';
import '../l10n/idioma.dart';
import '../services/sons.dart';

const _frutas = ['acerola', 'caju', 'jabuticaba', 'limao', 'coco'];
const _corFruta = [
  Color(0xFFE5202A),
  Color(0xFFFFB31A),
  Color(0xFF5A1FC0),
  Color(0xFF55C92E),
  Color(0xFFB98A5C),
];

class _Spr {
  _Spr(this.r, this.c, this.p);
  double r, c;
  double esc = 1, alfa = 1;
  final Peca p;
}

class _Tw {
  _Tw(this.s, this.r, this.c, this.esc, this.alfa, this.dur, this.volta)
    : r0 = s.r,
      c0 = s.c,
      e0 = s.esc,
      a0 = s.alfa;
  final _Spr s;
  final double? r, c, esc, alfa;
  final double r0, c0, e0, a0, dur;
  final bool volta;
  double t = 0;
  final fim = a.Completer<void>();
}

class _Part {
  _Part(
    this.x,
    this.y,
    this.vx,
    this.vy,
    this.cor,
    this.tam, {
    this.boia = false,
  });
  double x, y, vx, vy, vida = 0.5;
  final Color cor;
  final double tam;

  /// Bolha da esteira: sobe em vez de cair.
  final bool boia;
}

class _Texto {
  _Texto(this.x, this.y, this.linha, this.cheio);
  double x, y, vida = 0.95;
  final TextPainter linha, cheio;

  /// Elogio de combo: o novo substitui o anterior, sem empilhar.
  bool elogio = false;
}

class _Bolha {
  _Bolha(this.x, this.y, this.raio, this.v);
  double x, y;
  final double raio, v;
}

/// A cena do jogo. O HUD e os cartões são widgets Flutter por cima.
class LagoaGame extends FlameGame {
  LagoaGame({required this.fase, required this.aoMudar, required this.aoFim});

  final Fase fase;
  final void Function() aoMudar;
  final void Function(bool venceu) aoFim;

  /// Chamado em jogadas bonitas: o Capi comemora.
  void Function()? aoComemorar;

  /// Cada jogada concluída, para as missões do dia.
  void Function(Resultado)? aoJogar;

  /// Ferramenta usada com sucesso numa casa; quem chama desconta o saldo.
  void Function(Ferramenta)? aoUsarFerramenta;

  /// Ferramenta escolhida, à espera do toque numa fruta.
  Ferramenta? armada;

  /// Tutorial: mostra a dica e a mãozinha sem esperar o jogador parar.
  bool dicaImediata = false;

  bool get ocupado => isLoaded && _cena.ocupado;

  late Lagoa lagoa;
  int usadas = 0;
  late final _Cena _cena;

  int get restantes => fase.jogadas - usadas;

  @override
  Color backgroundColor() => const Color(0x00000000);

  @override
  Future<void> onLoad() async {
    images.prefix = 'assets/';
    final m = <String, ui.Image>{};
    for (final n in [
      ..._frutas,
      'bolha',
      'esp_linhah',
      'esp_linhav',
      'esp_pa',
      'esp_redemoinho',
    ]) {
      m[n] = await images.load('frutas/$n.webp');
    }
    m['filhote'] = await images.load('capi/filhote.webp');
    lagoa = Lagoa.nova(fase.config);
    _cena = _Cena(m);
    await add(_cena);
    _cena.sincroniza();
  }

  void continuar(int extra) {
    usadas -= extra;
    _cena.terminou = false;
    aoMudar();
  }
}

class _Cena extends PositionComponent
    with HasGameReference<LagoaGame>, DragCallbacks, TapCallbacks {
  _Cena(this.img);

  final Map<String, ui.Image> img;
  static const _w = Lagoa.w, _h = Lagoa.h;

  double cs = 40, sb = 24, ox = 0, oy = 0;
  final _spr = <int, _Spr>{};
  final _tweens = <_Tw>[];
  final _parts = <_Part>[];
  final _textos = <_Texto>[];
  final _bolhas = <_Bolha>[];
  final _rnd = Random();
  late List<List<bool>> _lodoVisto;
  bool ocupado = false, terminou = false;
  Pos? _sel, _inicio;
  Troca? _dica;
  double _parado = 0, _tempo = 0, _tremor = 0;
  bool _arrastou = false;
  Paint? _agua;
  Rect _rect = Rect.zero;
  final _dicaSorteio = SorteioSeed(1);

  Lagoa get l => game.lagoa;

  void sincroniza() {
    _spr.clear();
    for (var r = 0; r < _h; r++) {
      for (var c = 0; c < _w; c++) {
        final p = l.cel[r][c];
        if (p != null) _spr[p.id] = _Spr(r.toDouble(), c.toDouble(), p);
      }
    }
    _lodoVisto = [for (final x in l.lodo) List.of(x)];
  }

  @override
  void onGameResize(Vector2 tam) {
    super.onGameResize(tam);
    size = tam;
    cs = min(tam.x / _w, tam.y / (_h + 0.62));
    sb = cs * 0.62;
    ox = (tam.x - cs * _w) / 2;
    oy = 0;
    _rect = Rect.fromLTWH(ox, oy, cs * _w, cs * _h + sb);
    _agua = Paint()
      ..shader = ui.Gradient.linear(
        _rect.topCenter,
        _rect.bottomCenter,
        const [
          Color(0xFF7FE3EA),
          Color(0xFF2FB7CF),
          Color(0xFF14709F),
          Color(0xFF0D3F73),
        ],
        const [0, 0.1, 0.65, 1],
      );
  }

  double _x(double c) => ox + (c + 0.5) * cs;
  double _y(double r) => oy + sb + (r + 0.5) * cs;

  Pos? _celaEm(Vector2 p) {
    final c = ((p.x - ox) / cs).floor(), r = ((p.y - oy - sb) / cs).floor();
    return Lagoa.dentro(r, c) ? Pos(r, c) : null;
  }

  Future<void> _anima(
    _Spr s, {
    double? r,
    double? c,
    double? esc,
    double? alfa,
    int ms = 200,
    bool volta = false,
  }) {
    final tw = _Tw(s, r, c, esc, alfa, ms / 1000, volta);
    _tweens.add(tw);
    return tw.fim.future;
  }

  Future<void> _espera(int ms) => Future.delayed(Duration(milliseconds: ms));

  _Texto _texto(double x, double y, String t, double tam, Color cor) {
    final base = TextStyle(fontFamily: 'Lilita', fontSize: tam);
    final fora = TextPainter(
      text: TextSpan(
        text: t,
        style: base.copyWith(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = tam * 0.2
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xFF2A1650),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dentro = TextPainter(
      text: TextSpan(
        text: t,
        style: base.copyWith(color: cor),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final novo = _Texto(x, y, fora, dentro);
    _textos.add(novo);
    return novo;
  }

  /// Bolhas que ficam para trás de quem sobe.
  void _esteira(double c, double de, double para, Color cor) {
    if (_parts.length > 150) return;
    for (var i = 0; i < 2; i++) {
      _parts.add(
        _Part(
          _x(c) + (_rnd.nextDouble() - 0.5) * cs * 0.5,
          _y(para + (de - para) * _rnd.nextDouble()),
          (_rnd.nextDouble() - 0.5) * cs * 0.3,
          -cs * (0.8 + _rnd.nextDouble()),
          cor,
          cs * (0.03 + _rnd.nextDouble() * 0.04),
          boia: true,
        ),
      );
    }
  }

  void _estouro(Pos p, Color cor) {
    for (var i = 0; i < 6; i++) {
      final ang = _rnd.nextDouble() * 6.28;
      final v = (0.8 + _rnd.nextDouble()) * cs * 2.4;
      _parts.add(
        _Part(
          _x(p.c.toDouble()),
          _y(p.r.toDouble()),
          cos(ang) * v,
          sin(ang) * v - cs,
          cor,
          cs * (0.05 + _rnd.nextDouble() * 0.06),
        ),
      );
    }
  }

  void _elogio(int nivel) {
    if (nivel < 2) return;
    final (t, som) = switch (nivel) {
      2 => (tr('Boa!'), 'praise2.wav'),
      3 => (tr('Muito bem!'), 'praise3.wav'),
      4 => (tr('Incrível!'), 'praise3.wav'),
      _ => (tr('Espetacular!'), 'praise4.wav'),
    };
    _textos.removeWhere((x) => x.elogio);
    _texto(
      size.x / 2,
      _y(_h / 2) - cs,
      t,
      cs * 0.86,
      const Color(0xFFFFD25C),
    ).elogio = true;
    _texto(
      size.x / 2,
      _y(_h / 2) - cs * 0.15,
      tr('Combo x{n}', {'n': nivel}),
      cs * (0.48 + min(nivel, 6) * 0.04),
      const Color(0xFF8FF0FF),
    ).elogio = true;
    if (nivel >= 3) _tremor = max(_tremor, 0.1 + min(nivel, 6) * 0.02);
    Sons.toca(som, volume: 0.8);
    game.aoComemorar?.call();
  }

  Future<void> _toca(List<Passo> passos) async {
    for (final p in passos) {
      switch (p) {
        case Limpeza():
          var sx = 0.0, sy = 0.0;
          for (final x in p.celas) {
            sx += _x(x.pos.c.toDouble());
            sy += _y(x.pos.r.toDouble());
            _estouro(x.pos, _corFruta[x.tipo]);
            final s = _spr[x.id];
            if (s != null) {
              _anima(
                s,
                esc: 0,
                alfa: 0,
                ms: 150,
              ).then((_) => _spr.remove(x.id));
            }
          }
          for (final q in p.lodoLimpo) {
            _lodoVisto[q.r][q.c] = false;
          }
          for (final n in p.criadas) {
            final s = _Spr(n.pos.r.toDouble(), n.pos.c.toDouble(), n.peca)
              ..esc = 0;
            _spr[n.peca.id] = s;
            _anima(s, esc: 1, ms: 260, volta: true);
          }
          _texto(
            sx / p.celas.length,
            sy / p.celas.length,
            '+${p.ganho}',
            cs * 0.46,
            const Color(0xFFFFF5C2),
          );
          Sons.toca('clear${min(p.nivel, 5)}.wav', volume: 0.7);
          if (p.disparos > 0) _tremor = 0.22;
          _elogio(p.nivel);
          await _espera(p.disparos > 0 ? 260 : 170);
        case Subida():
          final fila = <Future<void>>[];
          var filhoteSubiu = false;
          for (final m in p.movimentos) {
            final s = _spr[m.id];
            if (s != null) {
              final de = m.de.toDouble(), para = m.para.toDouble();
              fila.add(_anima(s, r: para, ms: 110 + 42 * (m.de - m.para)));
              if (s.p.eFilhote) {
                filhoteSubiu = true;
                _esteira(s.c, de, para, const Color(0xFF8FF0FF));
                _esteira(s.c, de, para, const Color(0xFF8FF0FF));
              } else {
                _esteira(s.c, de, para, const Color(0x99D7F6FF));
              }
            }
          }
          if (filhoteSubiu) Sons.toca('place.wav', volume: 0.45);
          for (final e in p.entradas) {
            final s = _Spr(e.de.toDouble(), e.c.toDouble(), e.peca);
            _spr[e.peca.id] = s;
            fila.add(
              _anima(s, r: e.para.toDouble(), ms: 110 + 42 * (e.de - e.para)),
            );
          }
          await Future.wait(fila);
        case Resgate():
          for (var i = 0; i < p.ids.length; i++) {
            final id = p.ids[i];
            final s = _spr[id];
            if (s != null) {
              _anima(
                s,
                r: -1.2,
                alfa: 0,
                esc: 1.25,
                ms: 420,
              ).then((_) => _spr.remove(id));
            }
            _texto(
              _x(p.colunas[i].toDouble()),
              _y(0),
              tr('Salvo!'),
              cs * 0.5,
              const Color(0xFF8FF0FF),
            );
          }
          for (final c in p.colunas) {
            _estouro(Pos(0, c), const Color(0xFF8FF0FF));
            _estouro(Pos(0, c), Colors.white);
          }
          Sons.toca('praise2.wav');
          game.aoComemorar?.call();
          await _espera(360);
        case Embaralhada():
          _texto(
            size.x / 2,
            _y(_h / 2),
            tr('A lagoa se mexeu'),
            cs * 0.55,
            Colors.white,
          );
          sincroniza();
          await _espera(350);
      }
      game.aoMudar();
    }
    sincroniza();
  }

  bool get _podeJogar => !ocupado && !terminou && game.restantes > 0;

  Future<void> _joga(Pos a_, Pos b) async {
    if (!_podeJogar) return;
    ocupado = true;
    _sel = null;
    _dica = null;
    _parado = 0;
    final pa = l.cel[a_.r][a_.c]!, pb = l.cel[b.r][b.c]!;
    final sa = _spr[pa.id]!, sb_ = _spr[pb.id]!;
    double d(int v) => v.toDouble();
    Sons.toca('click.wav', volume: 0.5);
    if (!l.podeTrocar(a_, b)) {
      await Future.wait([
        _anima(sa, r: d(b.r), c: d(b.c), ms: 110),
        _anima(sb_, r: d(a_.r), c: d(a_.c), ms: 110),
      ]);
      await Future.wait([
        _anima(sa, r: d(a_.r), c: d(a_.c), ms: 130),
        _anima(sb_, r: d(b.r), c: d(b.c), ms: 130),
      ]);
      ocupado = false;
      return;
    }
    await Future.wait([
      _anima(sa, r: d(b.r), c: d(b.c), ms: 130),
      _anima(sb_, r: d(a_.r), c: d(a_.c), ms: 130),
    ]);
    final res = l.troca(a_, b)!;
    game.aoJogar?.call(res);
    game.usadas++;
    game.aoMudar();
    await _toca(res.passos);
    await _fechaJogada();
  }

  Future<void> _usaFerramenta(Ferramenta f, Pos p) async {
    if (!_podeJogar) return;
    final res = l.ferramenta(f, p);
    if (res == null) return;
    ocupado = true;
    _sel = null;
    _dica = null;
    _parado = 0;
    game.armada = null;
    game.aoUsarFerramenta?.call(f);
    game.aoJogar?.call(res);
    game.aoMudar();
    Sons.toca('place.wav');
    _tremor = 0.22;
    await _toca(res.passos);
    await _fechaJogada();
  }

  Future<void> _fechaJogada() async {
    ocupado = false;
    _parado = 0;
    game.aoMudar();
    if (game.fase.venceu(l)) {
      terminou = true;
      await _espera(250);
      game.aoFim(true);
    } else if (game.restantes <= 0) {
      terminou = true;
      await _espera(250);
      game.aoFim(false);
    }
  }

  @override
  void onDragStart(DragStartEvent e) {
    super.onDragStart(e);
    final f = game.armada;
    if (f != null) {
      _inicio = null;
      final p = _celaEm(e.localPosition);
      if (p != null) _usaFerramenta(f, p);
      return;
    }
    _inicio = _podeJogar ? _celaEm(e.localPosition) : null;
    _arrastou = false;
    _parado = 0;
    _dica = null;
  }

  @override
  void onDragUpdate(DragUpdateEvent e) {
    super.onDragUpdate(e);
    final ini = _inicio;
    if (ini == null || _arrastou) return;
    final ax = (ini.c + 0.5) * cs + ox, ay = (ini.r + 0.5) * cs + oy + sb;
    final dx = e.localEndPosition.x - ax, dy = e.localEndPosition.y - ay;
    if (max(dx.abs(), dy.abs()) < cs * 0.4) return;
    _arrastou = true;
    final alvo = dx.abs() > dy.abs()
        ? Pos(ini.r, ini.c + dx.sign.toInt())
        : Pos(ini.r + dy.sign.toInt(), ini.c);
    if (Lagoa.dentro(alvo.r, alvo.c)) _joga(ini, alvo);
  }

  @override
  void onTapUp(TapUpEvent e) {
    super.onTapUp(e);
    if (!_podeJogar) return;
    _parado = 0;
    _dica = null;
    final p = _celaEm(e.localPosition);
    if (p == null) return;
    final f = game.armada;
    if (f != null) {
      _usaFerramenta(f, p);
      return;
    }
    final s = _sel;
    if (s != null && (s.r - p.r).abs() + (s.c - p.c).abs() == 1) {
      _joga(s, p);
    } else {
      _sel = s == p ? null : p;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _tempo += dt;
    _tweens.removeWhere((t) {
      t.t += dt;
      final k = min(1.0, t.t / t.dur);
      final e = t.volta
          ? Curves.easeOutBack.transform(k)
          : Curves.easeOutCubic.transform(k);
      if (t.r != null) t.s.r = t.r0 + (t.r! - t.r0) * e;
      if (t.c != null) t.s.c = t.c0 + (t.c! - t.c0) * e;
      if (t.esc != null) t.s.esc = t.e0 + (t.esc! - t.e0) * e;
      if (t.alfa != null) t.s.alfa = t.a0 + (t.alfa! - t.a0) * e;
      if (k >= 1) {
        t.fim.complete();
        return true;
      }
      return false;
    });
    _parts.removeWhere((p) {
      p.vida -= dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      if (!p.boia) p.vy += cs * 9 * dt;
      return p.vida <= 0;
    });
    _textos.removeWhere((t) {
      t.vida -= dt;
      t.y -= cs * 0.9 * dt;
      return t.vida <= 0;
    });
    if (_rnd.nextDouble() < dt * 3 && _bolhas.length < 24) {
      _bolhas.add(
        _Bolha(
          ox + _rnd.nextDouble() * cs * _w,
          _rect.bottom,
          cs * (0.03 + _rnd.nextDouble() * 0.07),
          cs * (0.7 + _rnd.nextDouble() * 0.9),
        ),
      );
    }
    _bolhas.removeWhere((b) {
      b.y -= b.v * dt;
      return b.y < oy + sb;
    });
    if (_tremor > 0) _tremor = max(0, _tremor - dt);
    if (_podeJogar) {
      _parado += dt;
      if (_dica == null && (game.dicaImediata || _parado > 7)) {
        _dica = melhorJogada(l, _dicaSorteio, 1, fase: game.fase);
      }
    }
  }

  void _desenha(
    Canvas c,
    ui.Image im,
    double cx,
    double cy,
    double lado, [
    double alfa = 1,
  ]) {
    final origem = Rect.fromLTWH(
      0,
      0,
      im.width.toDouble(),
      im.height.toDouble(),
    );
    final alt = lado * im.height / im.width;
    c.drawImageRect(
      im,
      origem,
      Rect.fromCenter(center: Offset(cx, cy), width: lado, height: alt),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, alfa.clamp(0, 1)),
    );
  }

  /// Setinhas acima do filhote: é para lá que ele vai.
  void _setas(Canvas c, double cx, double cy, double lado, double alfa) {
    for (var i = 0; i < 2; i++) {
      final k = (_tempo * 1.2 + i * 0.5) % 1;
      final y = cy - lado * (0.46 + k * 0.3);
      final abre = lado * 0.13;
      c.drawPath(
        Path()
          ..moveTo(cx - abre, y + abre * 0.7)
          ..lineTo(cx, y)
          ..lineTo(cx + abre, y + abre * 0.7),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(2, lado * 0.05)
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white.withValues(
            alpha: (alfa * (1 - k) * 0.9).clamp(0, 1),
          ),
      );
    }
  }

  /// A bolinha que mostra o arraste no tutorial.
  void _maozinha(Canvas c, Troca d) {
    final k = Curves.easeInOut.transform((_tempo * 0.8) % 1);
    final centro = Offset(
      _x(d.a.c + (d.b.c - d.a.c) * k),
      _y(d.a.r + (d.b.r - d.a.r) * k),
    );
    c.drawCircle(centro, cs * 0.2, Paint()..color = const Color(0xE6FFFFFF));
    c.drawCircle(
      centro,
      cs * 0.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = const Color(0xFF2A1650),
    );
  }

  String _medalha(Especial e) => switch (e) {
    Especial.linhaH => 'esp_linhah',
    Especial.linhaV => 'esp_linhav',
    Especial.pa => 'esp_pa',
    Especial.redemoinho => 'esp_redemoinho',
  };

  @override
  void render(Canvas c) {
    final agua = _agua;
    if (agua == null) return;
    c.save();
    if (_tremor > 0) {
      c.translate(sin(_tempo * 70) * cs * 0.06, cos(_tempo * 61) * cs * 0.05);
    }
    final borda = RRect.fromRectAndRadius(_rect, Radius.circular(cs * 0.32));
    c.drawRRect(borda, agua);
    if (game.armada != null) {
      c.drawRRect(
        borda,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 + sin(_tempo * 6) * 1.2
          ..color = const Color(0xFFFFC94D),
      );
    }
    c.save();
    c.clipRRect(borda);

    // superfície com ondinha
    final onda = Path()..moveTo(ox, oy);
    onda.lineTo(ox, oy + sb * 0.72);
    for (var x = 0.0; x <= cs * _w; x += 8) {
      onda.lineTo(
        ox + x,
        oy + sb * 0.72 + sin(x / cs * 2.4 + _tempo * 2.1) * sb * 0.1,
      );
    }
    onda
      ..lineTo(_rect.right, oy)
      ..close();
    c.drawPath(onda, Paint()..color = const Color(0x47FFFFFF));
    final rotulo = TextPainter(
      text: TextSpan(
        text: tr('superfície'),
        style: TextStyle(
          fontFamily: 'Fredoka',
          fontSize: sb * 0.36,
          fontWeight: FontWeight.w600,
          color: const Color(0xB8083054),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    rotulo.paint(
      c,
      Offset(size.x / 2 - rotulo.width / 2, oy + sb * 0.34 - rotulo.height / 2),
    );

    final riscoB = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x4DFFFFFF);
    for (final b in _bolhas) {
      c.drawCircle(Offset(b.x + sin(b.y / 16) * 3, b.y), b.raio, riscoB);
    }

    // casas e lodo
    final xadrez = Paint()..color = const Color(0x0EFFFFFF);
    final lodo = Paint()..color = const Color(0xFF3F5A2A);
    final pinta = Paint()..color = const Color(0x59A0C85A);
    for (var r = 0; r < _h; r++) {
      for (var k = 0; k < _w; k++) {
        final x = ox + k * cs, y = oy + sb + r * cs;
        if ((r + k).isEven) c.drawRect(Rect.fromLTWH(x, y, cs, cs), xadrez);
        if (_lodoVisto[r][k]) {
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x + 2, y + 2, cs - 4, cs - 4),
              Radius.circular(cs * 0.2),
            ),
            lodo,
          );
          c.drawCircle(Offset(x + cs * 0.28, y + cs * 0.3), cs * 0.08, pinta);
          c.drawCircle(Offset(x + cs * 0.72, y + cs * 0.68), cs * 0.1, pinta);
        }
      }
    }

    final s = _sel;
    if (s != null) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            ox + s.c * cs + 3,
            oy + sb + s.r * cs + 3,
            cs - 6,
            cs - 6,
          ),
          Radius.circular(cs * 0.22),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..color = Colors.white,
      );
    }

    // peças
    final sombra = Paint()..color = const Color(0x38001428);
    final pulso = 1 + 0.1 * sin(_tempo * 7.7);
    final d = _dica;
    for (final sp in _spr.values) {
      final dica =
          d != null &&
          ((d.a.r == sp.r && d.a.c == sp.c) ||
              (d.b.r == sp.r && d.b.c == sp.c));
      final lado = cs * 0.92 * sp.esc * (dica ? pulso : 1);
      if (lado <= 0.5) continue;
      final cx = _x(sp.c), cy = _y(sp.r);
      if (sp.p.eFilhote) {
        _desenha(
          c,
          img['filhote']!,
          cx,
          cy + lado * 0.04,
          lado * 0.62,
          sp.alfa,
        );
        _desenha(c, img['bolha']!, cx, cy, lado, sp.alfa);
        if (sp.r > 0) _setas(c, cx, cy, lado, sp.alfa);
      } else {
        c.drawOval(
          Rect.fromCenter(
            center: Offset(cx, cy + lado * 0.42),
            width: lado * 0.62,
            height: lado * 0.13,
          ),
          sombra,
        );
        _desenha(c, img[_frutas[sp.p.tipo]]!, cx, cy, lado, sp.alfa);
        final e = sp.p.especial;
        if (e != null) {
          final brilho = 0.5 + 0.5 * sin(_tempo * 5 + sp.p.id);
          c.drawCircle(
            Offset(cx, cy),
            lado * 0.36,
            Paint()
              ..color = Color.fromRGBO(255, 225, 130, 0.25 + 0.2 * brilho)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
          );
          _desenha(c, img[_medalha(e)]!, cx, cy, lado * 0.58, sp.alfa);
        }
      }
    }
    if (game.dicaImediata && d != null) _maozinha(c, d);
    c.restore();

    for (final p in _parts) {
      c.drawCircle(
        Offset(p.x, p.y),
        p.tam,
        Paint()..color = p.cor.withValues(alpha: (p.vida / 0.5).clamp(0, 1)),
      );
    }
    for (final t in _textos) {
      final op = Offset(t.x - t.cheio.width / 2, t.y - t.cheio.height / 2);
      final alfa = (t.vida / 0.95 * 2.4).clamp(0.0, 1.0);
      c.saveLayer(null, Paint()..color = Color.fromRGBO(255, 255, 255, alfa));
      t.linha.paint(c, op);
      t.cheio.paint(c, op);
      c.restore();
    }
    c.restore();
  }
}
