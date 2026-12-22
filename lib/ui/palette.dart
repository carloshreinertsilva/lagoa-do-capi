import 'package:flutter/material.dart';

import '../l10n/idioma.dart';

/// Paleta "lagoa tropical de dia": água turquesa, painéis azul-oceano,
/// ouro para destaques e texto claro com contorno azul-escuro.
abstract final class Cores {
  static const fundoTopo = Color(0xFF27B8E6);
  static const fundoMeio = Color(0xFF1380C9);
  static const fundoBase = Color(0xFF0A4A93);
  static const painel = Color(0xFF0E3F7E);
  static const painel2 = Color(0xFF1A5FAE);
  static const borda = Color(0xFF6FD8FF);
  static const texto = Color(0xFFFFFFFF);
  static const suave = Color(0xFFCDEBFF);
  static const ouro = Color(0xFFFFC93C);
  static const agua = Color(0xFF2FB7CF);

  /// Contorno de texto e sombras.
  static const contorno = Color(0xFF0B2A5C);
  static const verde = Color(0xFF5ED63A);
  static const verdeEscuro = Color(0xFF2E9A1E);
  static const ouroEscuro = Color(0xFFD98A0A);
  static const azulBotao = Color(0xFF38B6FF);
  static const azulBotaoEscuro = Color(0xFF1677C9);
  static const vermelho = Color(0xFFFF5A5F);
  static const vermelhoEscuro = Color(0xFFC92F3A);
  static const creme = Color(0xFFFFF6DC);
  static const marrom = Color(0xFF5A3210);
}

const fundoJogo = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Cores.fundoTopo, Cores.fundoMeio, Cores.fundoBase],
  ),
);

/// Texto claro ganha uma sombra curta azul-escura: assim continua legível
/// mesmo sobre o turquesa claro do topo do [fundoJogo].
List<Shadow>? _sombraSe(Color cor, double desloca, double borrao) =>
    cor.computeLuminance() > 0.4
    ? [
        Shadow(
          color: Cores.contorno.withValues(alpha: 0.75),
          offset: Offset(0, desloca),
          blurRadius: borrao,
        ),
      ]
    : null;

TextStyle titulo(double tam, [Color cor = Cores.texto]) => TextStyle(
  fontFamily: 'Lilita',
  fontSize: tam,
  color: cor,
  height: 1.1,
  shadows: _sombraSe(cor, tam * 0.07, tam * 0.08),
);

TextStyle corpo(double tam, [Color cor = Cores.texto]) => TextStyle(
  fontFamily: 'Fredoka',
  fontSize: tam,
  color: cor,
  fontWeight: FontWeight.w500,
  height: 1.3,
  shadows: _sombraSe(cor, 1, 2),
);

/// 12.400 em português e espanhol, 12,400 em inglês.
String milhar(int v) {
  final sep = idiomaAtual == 'en' ? ',' : '.';
  final s = v.toString(), out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(sep);
    out.write(s[i]);
  }
  return out.toString();
}
