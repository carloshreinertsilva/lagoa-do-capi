import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../ui/palette.dart';

/// Desenho vetorial dos bloqueios: tronco (inteiro e rachado) e aguapé.
/// Cada um é gravado uma vez por tamanho de casa em `ui.Picture`, centrado
/// na origem; no quadro só se translada, gira e escala.
class PinturaBloqueios {
  double _cs = 0;
  ui.Picture? _tronco2, _tronco1, _rachado, _aguape;

  /// Regrava os desenhos para casas de lado [cs].
  void ajusta(double cs) {
    if (cs == _cs || cs <= 0) return;
    _cs = cs;
    dispose();
    _tronco2 = _grava((c) => pintaTronco(c, cs, grosso: true));
    _tronco1 = _grava((c) => pintaTronco(c, cs));
    _rachado = _grava((c) => pintaTronco(c, cs, rachado: true));
    _aguape = _grava((c) => pintaAguape(c, cs));
  }

  ui.Picture _grava(void Function(Canvas) f) {
    final rec = ui.PictureRecorder();
    f(Canvas(rec));
    return rec.endRecording();
  }

  /// Tronco com [camadas] centrado em ([x], [y]): 2 = grosso, amarrado com
  /// cipó; 1 = tronco simples, ou rachado se já perdeu uma camada.
  void tronco(
    Canvas c,
    double x,
    double y,
    int camadas, {
    bool rachado = false,
    double esc = 1,
  }) => _desenha(
    c,
    camadas >= 2 ? _tronco2 : (rachado ? _rachado : _tronco1),
    x,
    y,
    esc,
    0,
  );

  /// Aguapé balançando de leve na água ([t] em segundos).
  void aguape(Canvas c, double x, double y, double t, {double esc = 1}) =>
      _desenha(c, _aguape, x, y, esc, sin(t * 1.3 + x * 0.01) * 0.06);

  void _desenha(
    Canvas c,
    ui.Picture? p,
    double x,
    double y,
    double esc,
    double giro,
  ) {
    if (p == null || esc <= 0) return;
    c
      ..save()
      ..translate(x, y)
      ..rotate(giro)
      ..scale(esc)
      ..drawPicture(p)
      ..restore();
  }

  void dispose() {
    _tronco2?.dispose();
    _tronco1?.dispose();
    _rachado?.dispose();
    _aguape?.dispose();
    _tronco2 = _tronco1 = _rachado = _aguape = null;
  }

  /// Toco de tronco visto de frente: casca marrom e o topo cortado com anéis.
  /// [grosso] = 2 camadas: amarrado com duas voltas de cipó. [rachado] = perdeu
  /// uma camada: rachadura funda e uma lasca faltando.
  static void pintaTronco(
    Canvas c,
    double cs, {
    bool rachado = false,
    bool grosso = false,
  }) {
    final w = cs * 0.8, h = cs * 0.74;
    final corpo = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, cs * 0.06), width: w, height: h),
      Radius.circular(cs * 0.16),
    );
    final contorno = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.2, cs * 0.04)
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF3A1E08);
    // Sombra na água.
    c.drawOval(
      Rect.fromCenter(
        center: Offset(0, cs * 0.4),
        width: w * 1.05,
        height: cs * 0.16,
      ),
      Paint()..color = Cores.contorno.withValues(alpha: 0.35),
    );
    // Casca.
    c.drawRRect(
      corpo,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(-w / 2, 0),
          Offset(w / 2, 0),
          const [Color(0xFF6B3A14), Color(0xFFA0602A), Color(0xFF5A300F)],
          const [0, 0.45, 1],
        ),
    );
    // Veios da casca.
    final veio = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = max(1.0, cs * 0.025)
      ..color = const Color(0x993A1E08);
    for (final dx in const [-0.24, -0.06, 0.13, 0.27]) {
      c.drawPath(
        Path()
          ..moveTo(cs * dx, cs * 0.0)
          ..quadraticBezierTo(
            cs * (dx + 0.03),
            cs * 0.2,
            cs * (dx - 0.01),
            cs * 0.38,
          ),
        veio,
      );
    }
    c.drawRRect(corpo, contorno);
    // Topo cortado: elipse clara com anéis.
    final topo = Rect.fromCenter(
      center: Offset(0, -cs * 0.17),
      width: w * 0.98,
      height: cs * 0.36,
    );
    c.drawOval(
      topo,
      Paint()
        ..shader = ui.Gradient.radial(
          topo.center,
          w * 0.5,
          const [Color(0xFFF6D49A), Color(0xFFE0AE66), Color(0xFFC98A45)],
          const [0, 0.6, 1],
        ),
    );
    final anel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.0, cs * 0.022)
      ..color = const Color(0xB38A5224);
    for (final k in const [0.72, 0.48, 0.24]) {
      c.drawOval(
        Rect.fromCenter(
          center: topo.center,
          width: topo.width * k,
          height: topo.height * k,
        ),
        anel,
      );
    }
    c
      ..drawCircle(topo.center, cs * 0.025, Paint()..color = anel.color)
      ..drawOval(topo, contorno);
    // Brilho.
    c.drawOval(
      Rect.fromCenter(
        center: Offset(-w * 0.2, -cs * 0.24),
        width: w * 0.28,
        height: cs * 0.07,
      ),
      Paint()..color = const Color(0x66FFFFFF),
    );
    // Folhinha brotando na casca.
    final folha = Path()
      ..moveTo(w * 0.36, cs * 0.02)
      ..quadraticBezierTo(w * 0.62, -cs * 0.1, w * 0.56, cs * 0.12)
      ..quadraticBezierTo(w * 0.46, cs * 0.12, w * 0.36, cs * 0.02)
      ..close();
    c
      ..drawPath(folha, Paint()..color = Cores.verde)
      ..drawPath(
        folha,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.0, cs * 0.02)
          ..color = Cores.verdeEscuro,
      );
    if (grosso) {
      // Duas voltas de cipó verde-escuro com nó.
      final cipo = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = max(2.0, cs * 0.075)
        ..color = const Color(0xFF2F6B1A);
      final brilho = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = max(1.0, cs * 0.025)
        ..color = const Color(0xFF8FD65A);
      for (final y in [cs * 0.08, cs * 0.26]) {
        final volta = Path()
          ..moveTo(-w / 2 + cs * 0.01, y - cs * 0.03)
          ..quadraticBezierTo(
            0,
            y + cs * 0.05,
            w / 2 - cs * 0.01,
            y - cs * 0.03,
          );
        c
          ..drawPath(volta, cipo)
          ..drawPath(volta.shift(Offset(0, -cs * 0.015)), brilho);
      }
      c.drawCircle(
        Offset(-w * 0.18, cs * 0.12),
        cs * 0.06,
        Paint()..color = const Color(0xFF2F6B1A),
      );
    }
    if (!rachado) return;
    // Rachadura funda do topo até a base, com uma lasca faltando.
    final racha = Path()
      ..moveTo(-cs * 0.04, -cs * 0.33)
      ..lineTo(cs * 0.04, -cs * 0.17)
      ..lineTo(-cs * 0.05, -cs * 0.02)
      ..lineTo(cs * 0.06, cs * 0.14)
      ..lineTo(-cs * 0.01, cs * 0.3)
      ..lineTo(cs * 0.03, cs * 0.42);
    c
      ..drawPath(
        racha,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(2.0, cs * 0.07)
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFF2A1404),
      )
      ..drawPath(
        racha.shift(Offset(cs * 0.025, 0)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.0, cs * 0.02)
          ..color = const Color(0x80F6D49A),
      );
    final falta = Path()
      ..moveTo(-w * 0.5, cs * 0.12)
      ..lineTo(-w * 0.3, cs * 0.2)
      ..lineTo(-w * 0.42, cs * 0.34)
      ..lineTo(-w * 0.5, cs * 0.3)
      ..close();
    c
      ..drawPath(falta, Paint()..color = const Color(0xFF2A1404))
      ..drawCircle(
        Offset(w * 0.18, cs * 0.24),
        cs * 0.03,
        Paint()..color = const Color(0xFF2A1404),
      );
  }

  /// Aguapé: roseta de folhas redondas verdes com uma florzinha lilás.
  static void pintaAguape(Canvas c, double cs) {
    c.drawOval(
      Rect.fromCenter(
        center: Offset(0, cs * 0.3),
        width: cs * 0.84,
        height: cs * 0.22,
      ),
      Paint()..color = Cores.contorno.withValues(alpha: 0.3),
    );
    final traco = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.2, cs * 0.035)
      ..color = const Color(0xFF1E5A12);
    final nervura = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = max(1.0, cs * 0.018)
      ..color = const Color(0x8C1E5A12);
    // Folhas: círculos com o recorte em V virado para o centro.
    const folhas = [
      (-0.2, 0.12, 0.2, 0.0),
      (0.21, 0.13, 0.2, 0.6),
      (0.0, 0.2, 0.19, 1.2),
      (-0.17, -0.12, 0.18, 2.0),
      (0.18, -0.1, 0.18, 2.6),
    ];
    for (final (dx, dy, r, cor) in folhas) {
      final centro = Offset(cs * dx, cs * dy);
      final raio = cs * r;
      final ang = atan2(-dy, -dx);
      final folha = Path()
        ..moveTo(centro.dx, centro.dy)
        ..arcTo(
          Rect.fromCircle(center: centro, radius: raio),
          ang + 0.32,
          2 * pi - 0.64,
          false,
        )
        ..close();
      c
        ..drawPath(
          folha,
          Paint()
            ..shader = ui.Gradient.radial(
              centro.translate(-raio * 0.3, -raio * 0.35),
              raio * 1.3,
              [
                Color.lerp(
                  const Color(0xFF9BE86A),
                  const Color(0xFF7AD34A),
                  cor / 3,
                )!,
                const Color(0xFF3E9A28),
                const Color(0xFF2A7019),
              ],
              const [0, 0.65, 1],
            ),
        )
        ..drawPath(folha, traco);
      for (final g in const [-0.7, 0.0, 0.7]) {
        final a = ang + pi + g;
        c.drawLine(
          centro,
          centro + Offset(cos(a), sin(a)) * raio * 0.75,
          nervura,
        );
      }
    }
    // Flor: pétalas lilás em volta de um miolo amarelo.
    final flor = Offset(cs * 0.02, -cs * 0.02);
    final petala = Paint()..color = const Color(0xFFC38BFF);
    final petalaBorda = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.0, cs * 0.02)
      ..color = const Color(0xFF6A3BA8);
    for (var i = 0; i < 6; i++) {
      final a = i / 6 * 2 * pi - pi / 2;
      final ret = Rect.fromCenter(
        center: flor + Offset(cos(a), sin(a)) * cs * 0.1,
        width: cs * 0.13,
        height: cs * 0.13,
      );
      c
        ..drawOval(ret, petala)
        ..drawOval(ret, petalaBorda);
    }
    c
      ..drawCircle(flor, cs * 0.065, Paint()..color = const Color(0xFFFFD84D))
      ..drawCircle(
        flor.translate(-cs * 0.02, -cs * 0.02),
        cs * 0.022,
        Paint()..color = const Color(0xCCFFFFFF),
      )
      ..drawCircle(
        Offset(-cs * 0.22, cs * 0.02),
        cs * 0.03,
        Paint()..color = const Color(0x8CFFFFFF),
      );
  }
}
