import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:capimatch/l10n/textos.dart';
import 'package:capimatch/l10n/textos_jogo.dart';

void main() {
  test('todo texto tem inglês e espanhol', () {
    final usados = <String>{};
    final re = RegExp(r"tr\(\s*'((?:[^'\\]|\\.)+)'");
    // Textos guardados em listas, traduzidos em outro ponto.
    final lista = RegExp(r"^\s*'([^'$]{12,})',$", multiLine: true);
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.contains('l10n')) continue;
      final s = f.readAsStringSync();
      usados.addAll(re.allMatches(s).map((m) => m[1]!));
      if (f.path.contains('jogo_screen')) {
        usados.addAll(lista.allMatches(s).map((m) => m[1]!));
      }
    }
    usados.addAll(['acerolas', 'cajus', 'jabuticabas', 'limões', 'cocos']);
    expect(usados.length, greaterThan(25));
    for (final t in usados) {
      final m = Textos.mapa[t] ?? textosJogo[t];
      expect(m, isNotNull, reason: 'sem tradução: $t');
      expect(m!['en'], isNotEmpty, reason: 'sem inglês: $t');
      expect(m['es'], isNotEmpty, reason: 'sem espanhol: $t');
    }
  });

  test('as traduções do jogo não repetem chaves do mapa principal', () {
    expect(textosJogo.keys.where(Textos.mapa.containsKey), isEmpty);
  });
}
