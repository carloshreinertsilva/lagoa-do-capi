import 'dart:ui' as ui;

import 'textos.dart';
import 'textos_telas.dart';

/// Todo texto que o jogador vê passa por [tr], com a chave em português.
String idiomaAtual = idiomaDoAparelho();

/// O idioma do sistema, ou português quando o jogo não fala o do aparelho.
String idiomaDoAparelho() {
  final c = ui.PlatformDispatcher.instance.locale.languageCode;
  return c == 'en' || c == 'es' ? c : 'pt';
}

String tr(String pt, [Map<String, Object> dados = const {}]) {
  var s = pt;
  if (idiomaAtual != 'pt') {
    s = Textos.mapa[pt]?[idiomaAtual] ?? textosTelas[pt]?[idiomaAtual] ?? pt;
  }
  dados.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}
