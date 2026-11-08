import 'package:flutter/material.dart';

abstract final class Cores {
  static const fundoTopo = Color(0xFF1C2155);
  static const fundoBase = Color(0xFF2A1650);
  static const painel = Color(0xFF121637);
  static const painel2 = Color(0xFF1D2352);
  static const borda = Color(0xFF2E3577);
  static const texto = Color(0xFFF4F1FF);
  static const suave = Color(0xFFA9A6D6);
  static const ouro = Color(0xFFFFC94D);
  static const agua = Color(0xFF2FB7CF);
}

const fundoJogo = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Cores.fundoTopo, Cores.fundoBase],
  ),
);

TextStyle titulo(double tam, [Color cor = Cores.texto]) =>
    TextStyle(fontFamily: 'Lilita', fontSize: tam, color: cor, height: 1.1);

TextStyle corpo(double tam, [Color cor = Cores.texto]) => TextStyle(
  fontFamily: 'Fredoka',
  fontSize: tam,
  color: cor,
  fontWeight: FontWeight.w500,
  height: 1.3,
);

String milhar(int v) {
  final s = v.toString(), out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write('.');
    out.write(s[i]);
  }
  return out.toString();
}
