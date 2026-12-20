import 'dart:math';

import 'package:flutter/material.dart';

import 'palette.dart';

/// Noite na lagoa: céu com estrelas e a água no pé da tela.
class FundoLagoa extends StatelessWidget {
  const FundoLagoa({super.key, required this.alturaAgua, required this.child});

  /// Quanto da tela, em pixels a partir de baixo, fica sob a água.
  final double alturaAgua;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: fundoJogo,
    child: CustomPaint(painter: _LagoaPainter(alturaAgua), child: child),
  );
}

class _LagoaPainter extends CustomPainter {
  const _LagoaPainter(this.alturaAgua);
  final double alturaAgua;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = Random(7);
    final estrela = Paint()..color = const Color(0x66FFFFFF);
    final ceu = size.height - alturaAgua;
    for (var i = 0; i < 46; i++) {
      canvas.drawCircle(
        Offset(rng.nextDouble() * size.width, rng.nextDouble() * ceu),
        0.8 + rng.nextDouble() * 1.4,
        estrela,
      );
    }
    final agua = Path()..moveTo(0, ceu);
    const ondas = 3;
    final passo = size.width / (ondas * 2);
    for (var i = 0; i < ondas * 2; i++) {
      agua.relativeQuadraticBezierTo(passo / 2, i.isEven ? -9 : 9, passo, 0);
    }
    agua
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      agua,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Cores.agua.withValues(alpha: 0.42),
            const Color(0xFF173A7A).withValues(alpha: 0.3),
          ],
        ).createShader(Rect.fromLTWH(0, ceu, size.width, alturaAgua)),
    );
  }

  @override
  bool shouldRepaint(_LagoaPainter old) => old.alturaAgua != alturaAgua;
}
