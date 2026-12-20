import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../ui/palette.dart';

/// Desenhos do atlas de efeitos, todos brancos (o lote tinge cada um).
enum Spr { halo, anel, estrela, gota, bolha, faisca, sombra }

/// Retângulo unitário centrado: com `canvas.scale` vira qualquer tamanho
/// sem criar `Rect` novo a cada quadro.
const unitario = Rect.fromLTWH(-0.5, -0.5, 1, 1);

/// Sprites de efeito desenhados uma vez só, no carregamento, com
/// `PictureRecorder`: nada de `MaskFilter.blur` nem degradê novo por quadro.
class AtlasEfeitos {
  AtlasEfeitos._(this.imagem, this.raios, this.espiral);

  /// Lado de cada célula do atlas, em pixels.
  static const lado = 96.0;
  static const grande = 256.0;

  /// Todas as células lado a lado, na ordem de [Spr].
  final ui.Image imagem;

  /// Leque de raios dourados (atrás do elogio de combo).
  final ui.Image raios;

  /// Espiral arco-íris (redemoinho).
  final ui.Image espiral;

  static final fontes = List<Rect>.unmodifiable([
    for (var i = 0; i < Spr.values.length; i++)
      Rect.fromLTWH(i * lado, 0, lado, lado),
  ]);
  static const fonteGrande = Rect.fromLTWH(0, 0, grande, grande);
  static const destinoGrande = Rect.fromLTWH(
    -grande / 2,
    -grande / 2,
    grande,
    grande,
  );

  factory AtlasEfeitos.cria() {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    for (var i = 0; i < Spr.values.length; i++) {
      c
        ..save()
        ..translate(i * lado + lado / 2, lado / 2);
      _celula(c, Spr.values[i], lado / 2 - 2);
      c.restore();
    }
    final img = rec.endRecording().toImageSync(
      (lado * Spr.values.length).toInt(),
      lado.toInt(),
    );
    return AtlasEfeitos._(img, _criaRaios(), _criaEspiral());
  }

  static Shader _radial(double r, List<Color> cores, List<double> paradas) =>
      ui.Gradient.radial(Offset.zero, r, cores, paradas);

  static void _celula(Canvas c, Spr s, double r) {
    const branco = Color(0xFFFFFFFF);
    switch (s) {
      case Spr.halo:
        c.drawCircle(
          Offset.zero,
          r,
          Paint()
            ..shader = _radial(
              r,
              const [
                branco,
                Color(0x8CFFFFFF),
                Color(0x2EFFFFFF),
                Color(0x00000000),
              ],
              const [0, 0.22, 0.55, 1],
            ),
        );
      case Spr.anel:
        c.drawCircle(
          Offset.zero,
          r,
          Paint()
            ..shader = _radial(
              r,
              const [
                Color(0x00000000),
                Color(0x00000000),
                branco,
                Color(0x80FFFFFF),
                Color(0x00000000),
              ],
              const [0, 0.6, 0.8, 0.88, 1],
            ),
        );
      case Spr.estrela:
        c.drawCircle(
          Offset.zero,
          r * 0.5,
          Paint()
            ..shader = _radial(
              r * 0.5,
              const [Color(0xB3FFFFFF), Color(0x00000000)],
              const [0, 1],
            ),
        );
        final p = Path();
        for (var i = 0; i < 8; i++) {
          final ang = i * pi / 4 - pi / 2;
          final raio = i.isEven ? r * 0.98 : r * 0.17;
          final x = cos(ang) * raio, y = sin(ang) * raio;
          i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
        }
        p.close();
        c.drawPath(p, Paint()..color = branco);
      case Spr.gota:
        c.drawCircle(
          Offset.zero,
          r * 0.8,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset(-r * 0.25, -r * 0.3),
              r * 1.1,
              const [branco, Color(0xFFE2E2E2), Color(0xFFA8A8A8)],
              const [0, 0.55, 1],
            ),
        );
        c.drawOval(
          Rect.fromCenter(
            center: Offset(-r * 0.28, -r * 0.34),
            width: r * 0.36,
            height: r * 0.24,
          ),
          Paint()..color = branco,
        );
      case Spr.bolha:
        c.drawCircle(
          Offset.zero,
          r * 0.8,
          Paint()..color = const Color(0x24FFFFFF),
        );
        c.drawCircle(
          Offset.zero,
          r * 0.78,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.1
            ..color = const Color(0xD9FFFFFF),
        );
        c.drawCircle(
          Offset(-r * 0.3, -r * 0.3),
          r * 0.18,
          Paint()..color = branco,
        );
      case Spr.faisca:
        c
          ..save()
          ..scale(1, 0.34)
          ..drawCircle(
            Offset.zero,
            r,
            Paint()
              ..shader = _radial(
                r,
                const [branco, Color(0x99FFFFFF), Color(0x00000000)],
                const [0, 0.35, 1],
              ),
          )
          ..restore();
      case Spr.sombra:
        c
          ..save()
          ..scale(1, 0.34)
          ..drawCircle(
            Offset.zero,
            r,
            Paint()
              ..shader = _radial(
                r,
                const [Color(0xE6FFFFFF), Color(0x80FFFFFF), Color(0x00000000)],
                const [0, 0.45, 1],
              ),
          )
          ..restore();
    }
  }

  static ui.Image _criaRaios() {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)..translate(grande / 2, grande / 2);
    const n = 14, r = grande / 2;
    final p = Path();
    for (var i = 0; i < n; i++) {
      final a0 = i * 2 * pi / n, a1 = a0 + pi / n * 0.9;
      p
        ..moveTo(0, 0)
        ..lineTo(cos(a0) * r, sin(a0) * r)
        ..lineTo(cos(a1) * r, sin(a1) * r)
        ..close();
    }
    c.drawPath(
      p,
      Paint()
        ..shader = _radial(
          r,
          const [Color(0xFFFFFFFF), Color(0xCCFFE27A), Color(0x00FFC93C)],
          const [0, 0.32, 1],
        ),
    );
    return rec.endRecording().toImageSync(grande.toInt(), grande.toInt());
  }

  static ui.Image _criaEspiral() {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)..translate(grande / 2, grande / 2);
    final arco = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = ui.Gradient.sweep(
        Offset.zero,
        const [
          Color(0xFFFF4D6D),
          Color(0xFFFFA62B),
          Color(0xFFFFE14D),
          Color(0xFF5BE36B),
          Color(0xFF3FD8FF),
          Color(0xFF6C7BFF),
          Color(0xFFC86BFF),
          Color(0xFFFF4D6D),
        ],
        const [0, 1 / 7, 2 / 7, 3 / 7, 4 / 7, 5 / 7, 6 / 7, 1],
      );
    const voltas = 2.4 * pi;
    for (var braco = 0; braco < 4; braco++) {
      final p = Path();
      for (var i = 0; i <= 60; i++) {
        final th = i / 60 * voltas;
        final raio = 10 + th / voltas * 108;
        final ang = th + braco * pi / 2;
        final x = cos(ang) * raio, y = sin(ang) * raio;
        i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
      }
      c.drawPath(p, arco..strokeWidth = 15);
    }
    c.drawCircle(
      Offset.zero,
      46,
      Paint()
        ..shader = _radial(
          46,
          const [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
          const [0, 1],
        ),
    );
    return rec.endRecording().toImageSync(grande.toInt(), grande.toInt());
  }

  void dispose() {
    imagem.dispose();
    raios.dispose();
    espiral.dispose();
  }
}

/// Um lote de sprites do atlas desenhado num só `drawRawAtlas`, com buffers
/// pré-alocados. Duas camadas: normal e "luz" (aditiva).
class Lote {
  Lote(this.atlas, this.capacidade)
    : _normal = _Buffer(capacidade),
      _luz = _Buffer(capacidade);

  final AtlasEfeitos atlas;
  final int capacidade;
  final _Buffer _normal, _luz;
  final _pNormal = Paint()..filterQuality = FilterQuality.low;
  final _pLuz = Paint()
    ..filterQuality = FilterQuality.low
    ..blendMode = BlendMode.plus;

  /// [tam] é o diâmetro em pixels; [rgb] é 0xRRGGBB (o alfa vem de [alfa]).
  void add(
    Spr s,
    double x,
    double y,
    double tam,
    int rgb,
    double alfa, {
    double rot = 0,
    bool luz = false,
  }) {
    if (alfa <= 0.004 || tam <= 0.3) return;
    final b = luz ? _luz : _normal;
    if (b.n >= capacidade) return;
    const meio = AtlasEfeitos.lado / 2;
    final esc = tam / AtlasEfeitos.lado;
    final sc = cos(rot) * esc, sn = sin(rot) * esc;
    final i = b.n * 4;
    b.tr[i] = sc;
    b.tr[i + 1] = sn;
    b.tr[i + 2] = x - sc * meio + sn * meio;
    b.tr[i + 3] = y - sn * meio - sc * meio;
    final x0 = s.index * AtlasEfeitos.lado;
    b.rc[i] = x0;
    b.rc[i + 1] = 0;
    b.rc[i + 2] = x0 + AtlasEfeitos.lado;
    b.rc[i + 3] = AtlasEfeitos.lado;
    final a = (alfa > 1 ? 255 : (alfa * 255).round());
    b.cor[b.n] = (a << 24) | (rgb & 0xFFFFFF);
    b.n++;
  }

  void desenha(Canvas c) {
    _normal.desenha(c, atlas.imagem, _pNormal);
    _luz.desenha(c, atlas.imagem, _pLuz);
  }
}

class _Buffer {
  _Buffer(int cap)
    : tr = Float32List(cap * 4),
      rc = Float32List(cap * 4),
      cor = Int32List(cap);
  final Float32List tr, rc;
  final Int32List cor;
  int n = 0;

  void desenha(Canvas c, ui.Image img, Paint p) {
    if (n == 0) return;
    c.drawRawAtlas(
      img,
      Float32List.sublistView(tr, 0, n * 4),
      Float32List.sublistView(rc, 0, n * 4),
      Int32List.sublistView(cor, 0, n),
      BlendMode.modulate,
      null,
      p,
    );
    n = 0;
  }
}

/// Partícula do pool: sem alocação depois de criada.
class Particula {
  bool viva = false, luz = false;
  Spr spr = Spr.halo;
  double x = 0, y = 0, vx = 0, vy = 0, ay = 0, arrasto = 0;
  double t = 0, dur = 1, atraso = 0;
  double tam0 = 1, tam1 = 1, rot = 0, vrot = 0, alfa = 1;
  int cor = 0xFFFFFF;
}

/// Pool fixo de partículas com teto. Cheio, a partícula nova é ignorada.
class Particulas {
  Particulas(this.capacidade)
    : _pool = List.generate(capacidade, (_) => Particula(), growable: false);

  final int capacidade;
  final List<Particula> _pool;
  int _cursor = 0;

  int get vivas {
    var n = 0;
    for (final p in _pool) {
      if (p.viva) n++;
    }
    return n;
  }

  Particula? emite(
    Spr spr,
    double x,
    double y, {
    double vx = 0,
    double vy = 0,
    double ay = 0,
    double arrasto = 0,
    double dur = 0.5,
    double atraso = 0,
    required double tam,
    double? tamFim,
    double rot = 0,
    double vrot = 0,
    int cor = 0xFFFFFF,
    double alfa = 1,
    bool luz = false,
  }) {
    for (var k = 0; k < capacidade; k++) {
      final i = (_cursor + k) % capacidade;
      final p = _pool[i];
      if (p.viva) continue;
      _cursor = (i + 1) % capacidade;
      return p
        ..viva = true
        ..spr = spr
        ..x = x
        ..y = y
        ..vx = vx
        ..vy = vy
        ..ay = ay
        ..arrasto = arrasto
        ..t = 0
        ..dur = dur
        ..atraso = atraso
        ..tam0 = tam
        ..tam1 = tamFim ?? tam
        ..rot = rot
        ..vrot = vrot
        ..cor = cor
        ..alfa = alfa
        ..luz = luz;
    }
    return null;
  }

  void atualiza(double dt) {
    for (final p in _pool) {
      if (!p.viva) continue;
      if (p.atraso > 0) {
        p.atraso -= dt;
        continue;
      }
      p.t += dt;
      if (p.t >= p.dur) {
        p.viva = false;
        continue;
      }
      if (p.arrasto > 0) {
        final f = max(0.0, 1 - p.arrasto * dt);
        p
          ..vx *= f
          ..vy *= f;
      }
      p
        ..vy += p.ay * dt
        ..x += p.vx * dt
        ..y += p.vy * dt
        ..rot += p.vrot * dt;
    }
  }

  void desenha(Lote lote) {
    for (final p in _pool) {
      if (!p.viva || p.atraso > 0) continue;
      final k = p.t / p.dur;
      final tam = p.tam0 + (p.tam1 - p.tam0) * (1 - (1 - k) * (1 - k));
      final a = p.alfa * (k < 0.55 ? 1 : (1 - k) / 0.45);
      lote.add(p.spr, p.x, p.y, tam, p.cor, a, rot: p.rot, luz: p.luz);
    }
  }

  void limpa() {
    for (final p in _pool) {
      p.viva = false;
    }
  }
}

/// Texto de jogo pré-desenhado numa imagem, uma vez por evento: no quadro só
/// há `drawImageRect` com alfa, sem `TextPainter` nem `saveLayer`.
class Rotulo {
  Rotulo._(this.imagem, this.largura, this.altura)
    : fonte = Rect.fromLTWH(
        0,
        0,
        imagem.width.toDouble(),
        imagem.height.toDouble(),
      ),
      destino = Rect.fromLTWH(-largura / 2, -altura / 2, largura, altura);

  /// Densidade de pixels da imagem (texto nítido em telas densas).
  static double densidade = 2;

  final ui.Image imagem;
  final double largura, altura;
  final Rect fonte, destino;

  factory Rotulo.cria(
    String texto,
    double tam, {
    Color cor = Colors.white,
    List<Color>? degrade,
    Color contorno = Cores.contorno,
    double espessura = 0.2,
  }) {
    final estilo = TextStyle(fontFamily: 'Lilita', fontSize: tam, height: 1.1);
    final traco = TextPainter(
      text: TextSpan(
        text: texto,
        style: estilo.copyWith(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = tam * espessura
            ..strokeJoin = StrokeJoin.round
            ..color = contorno,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final tinta = Paint();
    if (degrade != null) {
      tinta.shader = ui.Gradient.linear(
        Offset(0, traco.height * 0.15),
        Offset(0, traco.height * 0.9),
        degrade,
        [for (var i = 0; i < degrade.length; i++) i / (degrade.length - 1)],
      );
    } else {
      tinta.color = cor;
    }
    final cheio = TextPainter(
      text: TextSpan(
        text: texto,
        style: estilo.copyWith(foreground: tinta),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final m = tam * espessura * 0.6 + 1, sombra = tam * 0.08;
    final w = cheio.width + 2 * m, h = cheio.height + 2 * m + sombra;
    final k = densidade;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)
      ..scale(k)
      ..translate(m, m);
    c
      ..save()
      ..translate(0, sombra);
    traco.paint(c, Offset.zero);
    c.restore();
    traco.paint(c, Offset.zero);
    cheio.paint(c, Offset.zero);
    traco.dispose();
    cheio.dispose();
    final img = rec.endRecording().toImageSync(
      max(1, (w * k).ceil()),
      max(1, (h * k).ceil()),
    );
    return Rotulo._(img, w, h);
  }

  void desenha(
    Canvas c,
    Paint p,
    double x,
    double y, {
    double escala = 1,
    double rot = 0,
  }) {
    c
      ..save()
      ..translate(x, y);
    if (rot != 0) c.rotate(rot);
    if (escala != 1) c.scale(escala);
    c
      ..drawImageRect(imagem, fonte, destino, p)
      ..restore();
  }

  void dispose() => imagem.dispose();
}

Color _alfa(double a) => Color.fromRGBO(255, 255, 255, a.clamp(0.0, 1.0));

/// "+N" que salta (0.6 → 1.15 → 1), sobe e some.
class Flutua {
  Flutua(this.rotulo, this.x, this.y, this.subida, {this.dur = 1.0});
  final Rotulo rotulo;
  final double x, y, subida, dur;
  double t = 0;

  bool get morto => t >= dur;

  void desenha(Canvas c, Paint p) {
    final k = (t / dur).clamp(0.0, 1.0);
    final double e;
    if (k < 0.12) {
      e = 0.6 + 0.55 * Curves.easeOut.transform(k / 0.12);
    } else if (k < 0.24) {
      e = 1.15 - 0.15 * Curves.easeInOut.transform((k - 0.12) / 0.12);
    } else {
      e = 1;
    }
    p.color = _alfa(k < 0.62 ? 1 : 1 - (k - 0.62) / 0.38);
    rotulo.desenha(
      c,
      p,
      x,
      y - subida * Curves.easeOutCubic.transform(k),
      escala: e,
    );
  }
}

/// Faixa grande no centro (elogio de combo, fim de fase): entra com escala
/// elástica e giro, raios de luz atrás, e sai subindo.
class Faixa {
  Faixa(
    this.principal,
    this.sub, {
    required this.x,
    required this.y,
    required this.dur,
    required this.subida,
    this.raios = true,
    this.ajuste = 1,
  });

  final Rotulo principal;
  final Rotulo? sub;
  final double x, y, dur, subida, ajuste;
  final bool raios;
  double t = 0;

  static const _elastica = ElasticOutCurve(0.55);
  static const _entra = 0.36, _sai = 0.3;

  bool get morta => t >= dur;

  void desenha(Canvas c, Paint p, AtlasEfeitos atlas) {
    final e = t < _entra ? _elastica.transform(t / _entra) : 1.0;
    final q = t > dur - _sai
        ? ((t - (dur - _sai)) / _sai).clamp(0.0, 1.0)
        : 0.0;
    final a = 1 - q;
    final yy = y - subida * Curves.easeIn.transform(q);
    if (raios) {
      final lado = principal.largura * ajuste * 1.35;
      p.color = _alfa(0.6 * a * min(1, t / 0.18));
      c
        ..save()
        ..translate(x, yy)
        ..rotate(t * 0.9)
        ..scale(lado / AtlasEfeitos.grande * (0.35 + 0.65 * e.clamp(0, 1.2)))
        ..drawImageRect(
          atlas.raios,
          AtlasEfeitos.fonteGrande,
          AtlasEfeitos.destinoGrande,
          p,
        )
        ..restore();
    }
    p.color = _alfa(a * min(1, t / 0.06));
    principal.desenha(
      c,
      p,
      x,
      yy,
      escala: (0.25 + 0.75 * e) * ajuste * (1 + 0.08 * q),
      rot: -0.26 * (1 - e),
    );
    final s = sub;
    final ts = t - 0.1;
    if (s != null && ts > 0) {
      final e2 = ts < _entra ? Curves.easeOutBack.transform(ts / _entra) : 1.0;
      s.desenha(
        c,
        p,
        x,
        yy + (principal.altura * 0.46 + s.altura * 0.42) * ajuste,
        escala: max(0.01, e2) * ajuste,
      );
    }
  }

  void dispose() {
    principal.dispose();
    sub?.dispose();
  }
}

/// Feixe de luz/jato d'água que atravessa uma linha ou coluna inteira:
/// estica rápido e afina até sumir.
class Feixe {
  Feixe(this.horizontal, this.x, this.y, this.comprimento, this.grossura);
  final bool horizontal;
  final double x, y, comprimento, grossura;
  double t = 0;
  static const dur = 0.46;

  bool get morto => t >= dur;

  void desenha(Canvas c, AtlasEfeitos atlas, Paint pCor, Paint pBranco) {
    final k = (t / dur).clamp(0.0, 1.0);
    final abre = Curves.easeOutCubic.transform((k / 0.2).clamp(0.0, 1.0));
    final fino = 1 - Curves.easeInCubic.transform(k);
    final len = comprimento * (0.2 + 1.05 * abre);
    final g = grossura * (0.15 + 1.1 * fino);
    final fonte = AtlasEfeitos.fontes[Spr.halo.index];
    c
      ..save()
      ..translate(x, y);
    if (!horizontal) c.rotate(pi / 2);
    pCor.color = _alfa(fino);
    c
      ..save()
      ..scale(len, g * 1.6)
      ..drawImageRect(atlas.imagem, fonte, unitario, pCor)
      ..restore();
    pBranco.color = _alfa(fino);
    c
      ..scale(len * 0.92, g * 0.55)
      ..drawImageRect(atlas.imagem, fonte, unitario, pBranco)
      ..restore();
  }
}

/// Redemoinho disparado: espiral girando no centro e raios curvos até cada
/// fruta atingida, com uma faísca correndo por cada raio.
class Giro {
  Giro(this.x, this.y, List<Offset> alvos, this.tam)
    : _alvos = alvos,
      _ctrl = [
        for (final a in alvos)
          Offset(
            (x + a.dx) / 2 - (a.dy - y) * 0.35,
            (y + a.dy) / 2 + (a.dx - x) * 0.35,
          ),
      ],
      caminho = Path() {
    for (var i = 0; i < alvos.length; i++) {
      caminho
        ..moveTo(x, y)
        ..quadraticBezierTo(_ctrl[i].dx, _ctrl[i].dy, alvos[i].dx, alvos[i].dy);
    }
  }

  final double x, y, tam;
  final List<Offset> _alvos, _ctrl;
  final Path caminho;
  double t = 0;
  static const dur = 0.72;

  bool get morto => t >= dur;

  void desenha(
    Canvas c,
    AtlasEfeitos atlas,
    Paint pImg,
    Paint pRaio,
    Lote lote,
  ) {
    final k = (t / dur).clamp(0.0, 1.0);
    final a = k < 0.65 ? 1.0 : 1 - (k - 0.65) / 0.35;
    final cresce = k < 0.22 ? Curves.easeOutBack.transform(k / 0.22) : 1.0;
    pImg.color = _alfa(a);
    c
      ..save()
      ..translate(x, y)
      ..rotate(t * 11)
      ..scale(tam / AtlasEfeitos.grande * max(0.05, cresce))
      ..drawImageRect(
        atlas.espiral,
        AtlasEfeitos.fonteGrande,
        AtlasEfeitos.destinoGrande,
        pImg,
      )
      ..restore();
    pRaio.color = Color.fromRGBO(236, 214, 255, 0.85 * a);
    c.drawPath(caminho, pRaio);
    final u = (k * 2.2).clamp(0.0, 1.0);
    final v = 1 - u;
    for (var i = 0; i < _alvos.length; i++) {
      final al = _alvos[i], ct = _ctrl[i];
      final px = v * v * x + 2 * v * u * ct.dx + u * u * al.dx;
      final py = v * v * y + 2 * v * u * ct.dy + u * u * al.dy;
      lote.add(
        Spr.estrela,
        px,
        py,
        tam * 0.16,
        0xFFF4C8,
        a,
        rot: t * 7,
        luz: true,
      );
    }
  }
}
