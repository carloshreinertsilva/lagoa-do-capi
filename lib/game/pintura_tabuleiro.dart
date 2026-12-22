import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/lagoa.dart';
import '../ui/palette.dart';

/// Geometria e pintura do tabuleiro "vidro d'água": moldura, ladrilhos,
/// lodo, superfície com onda e vinheta. As partes paradas ficam gravadas
/// em `ui.Picture` (refeitas só quando o tamanho ou o lodo mudam).
class PinturaTabuleiro {
  /// Lado da casa, altura da faixa da superfície e canto do tabuleiro.
  double cs = 40, sb = 24, ox = 0, oy = 0, borda = 6;
  Rect interior = Rect.zero;
  RRect rrInterior = RRect.zero, rrMoldura = RRect.zero;

  ui.Picture? _fundo, _frente;
  ui.Image? _vinheta;
  Rect _fonteVinheta = Rect.zero;

  final _onda = Path(), _crista = Path();
  final _pEspuma = Paint()..color = const Color(0x3DFFFFFF);
  final _pCrista = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xE6FFFFFF);
  final _pCrista2 = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0x38FFFFFF);
  final _pPonto = Paint()..color = const Color(0xCCFFFFFF);
  final _pBrilho = Paint()..strokeCap = StrokeCap.round;
  final _pBolhaLodo = Paint()..style = PaintingStyle.stroke;

  /// Reflexo diagonal que varre o tabuleiro parado: faixa em degradê feita
  /// uma vez por tamanho, só transladada no quadro.
  final _pReflexo = Paint()..blendMode = BlendMode.plus;
  Rect _faixaReflexo = Rect.zero;

  double get largura => cs * Lagoa.w;

  /// Recalcula a geometria: o tabuleiro fica centrado na área.
  void ajusta(double w, double h) {
    cs = min(w / (Lagoa.w + 0.36), h / (Lagoa.h + 0.62 + 0.5));
    sb = cs * 0.62;
    borda = cs * 0.17;
    final lh = cs * Lagoa.h + sb;
    ox = (w - largura) / 2;
    oy = (h - lh) / 2 - cs * 0.04;
    interior = Rect.fromLTWH(ox, oy, largura, lh);
    rrInterior = RRect.fromRectAndRadius(interior, Radius.circular(cs * 0.3));
    rrMoldura = RRect.fromRectAndRadius(
      interior.inflate(borda),
      Radius.circular(cs * 0.3 + borda),
    );
    _frente?.dispose();
    _frente = _gravaFrente();
    _vinheta?.dispose();
    _vinheta = _criaVinheta();
    final lf = cs * 1.5, alto = lh + cs * 4;
    _faixaReflexo = Rect.fromLTWH(-lf / 2, -alto / 2, lf, alto);
    _pReflexo.shader = ui.Gradient.linear(
      Offset(-lf / 2, 0),
      Offset(lf / 2, 0),
      const [
        Color(0x00FFFFFF),
        Color(0x1AFFFFFF),
        Color(0x52FFFFFF),
        Color(0x1AFFFFFF),
        Color(0x00FFFFFF),
      ],
      const [0, 0.3, 0.5, 0.7, 1],
    );
  }

  /// Reflexo de luz atravessando o vidro na diagonal; [k] vai de 0 a 1.
  /// Chamar já recortado no interior.
  void desenhaReflexo(Canvas c, double k) {
    // Inclinada, a faixa avança meio-alto·sen(giro) além do centro.
    final m = _faixaReflexo.width + interior.height * 0.5 * sin(0.42);
    final x = interior.left - m + k * (interior.width + m * 2);
    c
      ..save()
      ..translate(x, interior.center.dy)
      ..rotate(0.42)
      ..drawRect(_faixaReflexo, _pReflexo)
      ..restore();
  }

  /// Regrava o fundo (moldura, ladrilhos e manchas de lodo).
  void refaz(List<List<bool>> lodo) {
    if (interior.isEmpty) return;
    _fundo?.dispose();
    _fundo = _gravaFundo(lodo);
  }

  void desenhaFundo(Canvas c) {
    final f = _fundo;
    if (f != null) c.drawPicture(f);
  }

  void desenhaFrente(Canvas c) {
    final f = _frente;
    if (f != null) c.drawPicture(f);
  }

  /// Vinheta colorida nas bordas do vidro ([p] já traz a cor e o alfa).
  void desenhaVinheta(Canvas c, Paint p) {
    final v = _vinheta;
    if (v != null) c.drawImageRect(v, _fonteVinheta, interior, p);
  }

  double _ondaY(double x, double t) =>
      oy +
      sb * 0.5 +
      sin(x / cs * 2.3 + t * 2.0) * sb * 0.09 +
      sin(x / cs * 4.3 - t * 2.7) * sb * 0.045;

  /// Onda viva da superfície: espuma, crista, bolinhas e cintilações.
  void desenhaSuperficie(Canvas c, double t) {
    final x0 = ox, x1 = ox + largura;
    final passo = max(4.0, cs * 0.16);
    _onda
      ..reset()
      ..moveTo(x0, oy - 2);
    _crista.reset();
    for (var x = x0; ; x += passo) {
      final xx = min(x, x1);
      final y = _ondaY(xx - ox, t);
      _onda.lineTo(xx, y);
      xx == x0 ? _crista.moveTo(xx, y) : _crista.lineTo(xx, y);
      if (xx >= x1) break;
    }
    _onda
      ..lineTo(x1, oy - 2)
      ..close();
    c.drawPath(_onda, _pEspuma);
    _pCrista.strokeWidth = max(1.5, cs * 0.05);
    _pCrista2.strokeWidth = max(1.0, cs * 0.035);
    c
      ..drawPath(_crista, _pCrista)
      ..save()
      ..translate(0, sb * 0.3)
      ..drawPath(_crista, _pCrista2)
      ..restore();
    for (var i = 0; i < 9; i++) {
      final u = (i * 0.131 + t * 0.035 * (1 + (i % 3) * 0.35)) % 1;
      final x = x0 + u * largura;
      c.drawCircle(
        Offset(x, _ondaY(x - ox, t) + sb * 0.07),
        cs * (0.025 + 0.014 * (i % 3)),
        _pPonto,
      );
    }
    _pBrilho.strokeWidth = max(1.0, cs * 0.03);
    for (var i = 0; i < 5; i++) {
      final s = sin(t * (1.3 + i * 0.37) + i * 1.9);
      if (s <= 0) continue;
      final a = s * s * s;
      final cx = x0 + largura * (0.1 + i * 0.2 + 0.04 * sin(i * 7.0));
      final cy = oy + sb * 0.2;
      final l = cs * 0.13 * a;
      _pBrilho.color = Color.fromRGBO(255, 255, 255, 0.9 * a);
      c
        ..drawLine(Offset(cx - l, cy), Offset(cx + l, cy), _pBrilho)
        ..drawLine(
          Offset(cx, cy - l * 0.7),
          Offset(cx, cy + l * 0.7),
          _pBrilho,
        );
    }
  }

  /// Bolhinhas que sobem do lodo.
  void desenhaLodoVivo(Canvas c, double t, List<List<bool>> lodo) {
    _pBolhaLodo.strokeWidth = max(1.0, cs * 0.025);
    for (var r = 0; r < Lagoa.h; r++) {
      for (var k = 0; k < Lagoa.w; k++) {
        if (!lodo[r][k]) continue;
        for (var j = 0; j < 2; j++) {
          final u = (t * 0.45 + j * 0.5 + (r * 7 + k * 3) * 0.13) % 1;
          _pBolhaLodo.color = Color.fromRGBO(216, 247, 168, (1 - u) * 0.75);
          c.drawCircle(
            Offset(
              ox + (k + 0.3 + 0.38 * j) * cs + sin(t * 3 + j + k) * cs * 0.03,
              oy + sb + (r + 0.78 - 0.55 * u) * cs,
            ),
            cs * 0.035 * (0.6 + u * 0.7),
            _pBolhaLodo,
          );
        }
      }
    }
  }

  ui.Picture _gravaFundo(List<List<bool>> lodo) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    // Sombra projetada: camadas translúcidas, sem blur.
    for (var i = 1; i <= 4; i++) {
      c.drawRRect(
        rrMoldura.shift(Offset(0, cs * 0.05 * i)).inflate(cs * 0.015 * i),
        Paint()..color = Cores.contorno.withValues(alpha: 0.09),
      );
    }
    // Borda externa escura e aro ciano com brilho no topo.
    c.drawRRect(rrMoldura, Paint()..color = Cores.contorno);
    final aro = rrMoldura.deflate(borda * 0.3);
    c.drawRRect(
      aro,
      Paint()
        ..shader = ui.Gradient.linear(
          aro.outerRect.topCenter,
          aro.outerRect.bottomCenter,
          const [Color(0xFFC4F7FF), Color(0xFF63CFF2), Color(0xFF2A8ECB)],
          const [0, 0.3, 1],
        ),
    );
    // Vidro: azul profundo translúcido (o cenário transparece ~25%).
    c.drawRRect(
      rrInterior,
      Paint()
        ..shader = ui.Gradient.linear(
          interior.topCenter,
          interior.bottomCenter,
          const [Color(0xC21C6FB0), Color(0xBF0E4A8A), Color(0xC70A2E66)],
          const [0, 0.4, 1],
        ),
    );
    c
      ..save()
      ..clipRRect(rrInterior);
    // Luz da superfície descendo.
    c.drawRect(
      Rect.fromLTWH(ox, oy, largura, sb + cs * 1.4),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, oy),
          Offset(0, oy + sb + cs * 1.4),
          const [Color(0xB39BF1FF), Color(0x4053D3EE), Color(0x0053D3EE)],
          const [0, 0.32, 1],
        ),
    );
    // Feixes de sol inclinados, bem fracos.
    final raio = Paint()..color = const Color(0x0DFFFFFF);
    for (var i = 0; i < 3; i++) {
      final x = ox + largura * (0.12 + i * 0.34);
      c.drawPath(
        Path()
          ..moveTo(x, oy)
          ..lineTo(x + cs * 0.9, oy)
          ..lineTo(x + cs * 2.6, interior.bottom)
          ..lineTo(x + cs * 1.3, interior.bottom)
          ..close(),
        raio,
      );
    }
    final ladrilho = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, oy + sb),
        Offset(0, interior.bottom),
        const [Color(0x30FFFFFF), Color(0x17FFFFFF)],
      );
    final topo = Paint()..color = const Color(0x12FFFFFF);
    final r0 = Radius.circular(cs * 0.2), r1 = Radius.circular(cs * 0.16);
    for (var r = 0; r < Lagoa.h; r++) {
      for (var k = 0; k < Lagoa.w; k++) {
        final x = ox + k * cs, y = oy + sb + r * cs;
        c
          ..drawRRect(
            RRect.fromLTRBR(x + 1, y + 1, x + cs - 1, y + cs - 1, r0),
            ladrilho,
          )
          ..drawRRect(
            RRect.fromLTRBR(x + 3, y + 2.5, x + cs - 3, y + cs * 0.42, r1),
            topo,
          );
        if (lodo[r][k]) _lodo(c, x, y, r * 31 + k * 7 + 3);
      }
    }
    c.restore();
    return rec.endRecording();
  }

  /// Mancha orgânica de lodo verde-musgo, com brilho e pintas.
  void _lodo(Canvas c, double x, double y, int semente) {
    final rnd = Random(semente);
    final cx = x + cs / 2, cy = y + cs / 2;
    const n = 9;
    final pts = [
      for (var i = 0; i < n; i++)
        () {
          final ang = i / n * 2 * pi + rnd.nextDouble() * 0.3;
          final rr = cs * (0.36 + rnd.nextDouble() * 0.1);
          return Offset(cx + cos(ang) * rr, cy + sin(ang) * rr);
        }(),
    ];
    Offset meio(Offset a, Offset b) =>
        Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
    final p = Path();
    final m0 = meio(pts[n - 1], pts[0]);
    p.moveTo(m0.dx, m0.dy);
    for (var i = 0; i < n; i++) {
      final m = meio(pts[i], pts[(i + 1) % n]);
      p.quadraticBezierTo(pts[i].dx, pts[i].dy, m.dx, m.dy);
    }
    p.close();
    c
      ..drawPath(
        p.shift(Offset(0, cs * 0.045)),
        Paint()..color = const Color(0x66102A08),
      )
      ..drawPath(
        p,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(cx - cs * 0.1, cy - cs * 0.12),
            cs * 0.55,
            const [Color(0xFFA3D25A), Color(0xFF5E8E34), Color(0xFF34561E)],
            const [0, 0.55, 1],
          ),
      )
      ..drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.0, cs * 0.03)
          ..color = const Color(0xCC22400F),
      );
    final pinta = Paint()..color = const Color(0x55284516);
    final clara = Paint()..color = const Color(0x55C8EE86);
    for (var j = 0; j < 3; j++) {
      c.drawCircle(
        Offset(
          cx + (rnd.nextDouble() - 0.5) * cs * 0.42,
          cy + (rnd.nextDouble() - 0.3) * cs * 0.36,
        ),
        cs * (0.04 + rnd.nextDouble() * 0.05),
        j == 2 ? clara : pinta,
      );
    }
    c.drawOval(
      Rect.fromCenter(
        center: Offset(cx - cs * 0.12, cy - cs * 0.17),
        width: cs * 0.26,
        height: cs * 0.11,
      ),
      Paint()..color = const Color(0x70FFFFFF),
    );
  }

  ui.Picture _gravaFrente() {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    // Reflexo de vidro no canto de cima.
    c
      ..save()
      ..clipRRect(rrInterior)
      ..drawPath(
        Path()
          ..moveTo(ox, oy + sb * 1.6)
          ..lineTo(ox + cs * 1.6, oy)
          ..lineTo(ox + cs * 2.3, oy)
          ..lineTo(ox, oy + sb * 2.7)
          ..close(),
        Paint()..color = const Color(0x12FFFFFF),
      )
      ..restore();
    // Fio claro na borda do vidro.
    c.drawRRect(
      rrInterior,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.5, cs * 0.04)
        ..color = const Color(0xCCBFF4FF),
    );
    // Brilho no topo do aro.
    c
      ..save()
      ..clipRect(
        Rect.fromLTRB(
          rrMoldura.left,
          rrMoldura.top,
          rrMoldura.right,
          rrMoldura.top + borda + cs * 0.35,
        ),
      )
      ..drawRRect(
        rrMoldura.deflate(borda * 0.42),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.5, borda * 0.22)
          ..color = const Color(0xB3FFFFFF),
      )
      ..restore();
    c.drawRRect(
      rrMoldura,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Cores.contorno,
    );
    return rec.endRecording();
  }

  ui.Image? _criaVinheta() {
    final w = interior.width.ceil(), h = interior.height.ceil();
    if (w <= 0 || h <= 0) return null;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final rr = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Radius.circular(cs * 0.3),
    );
    c
      ..clipRRect(rr)
      ..drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cs * 0.9
          ..color = const Color(0xFFFFFFFF)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, cs * 0.4),
      );
    _fonteVinheta = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    return rec.endRecording().toImageSync(w, h);
  }

  void dispose() {
    _fundo?.dispose();
    _frente?.dispose();
    _vinheta?.dispose();
    _fundo = _frente = null;
    _vinheta = null;
  }
}
