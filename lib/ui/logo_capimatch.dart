import 'package:flutter/material.dart';

import 'palette.dart';

/// O logo do jogo. Enquanto `assets/marca/logo.webp` não existir, desenha o
/// nome em texto estilizado.
class LogoCapiMatch extends StatelessWidget {
  const LogoCapiMatch({super.key, required this.altura});
  final double altura;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'CapiMatch!',
    image: true,
    excludeSemantics: true,
    child: SizedBox(
      height: altura,
      child: Image.asset(
        'assets/marca/logo.webp',
        height: altura,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => FittedBox(child: _texto(altura * 0.8)),
      ),
    ),
  );

  Widget _texto(double tam) => Stack(
    children: [
      Text(
        'CapiMatch!',
        style: TextStyle(
          fontFamily: 'Lilita',
          fontSize: tam,
          height: 1.1,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = tam * 0.14
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xFF3B2A86),
        ),
      ),
      Text('CapiMatch!', style: titulo(tam, const Color(0xFFFFE08A))),
    ],
  );
}
