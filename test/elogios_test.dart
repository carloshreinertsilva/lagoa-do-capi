import 'dart:math';

import 'package:capimatch/game/elogios.dart';
import 'package:capimatch/l10n/textos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cada nível usa todas as palavras antes de repetir', () {
    for (var semente = 0; semente < 50; semente++) {
      final e = Elogios(Random(semente));
      for (final MapEntry(key: n, value: lista) in Elogios.palavras.entries) {
        for (var volta = 0; volta < 3; volta++) {
          final saiu = {for (var i = 0; i < lista.length; i++) e.proxima(n)};
          expect(saiu, lista.toSet());
        }
      }
    }
  });

  test('nunca a mesma palavra duas vezes seguidas, nem em combo enorme', () {
    for (var semente = 0; semente < 50; semente++) {
      final e = Elogios(Random(semente));
      var antes = '';
      for (var i = 0; i < 100; i++) {
        final agora = e.proxima(6 + i % 9);
        expect(agora, isNot(antes));
        antes = agora;
      }
    }
  });

  test('nenhuma palavra se repete entre os níveis, em nenhum idioma', () {
    final todas = [for (final l in Elogios.palavras.values) ...l];
    expect(todas.toSet().length, todas.length);
    for (final id in ['en', 'es']) {
      final t = [for (final p in todas) Textos.mapa[p]![id]!];
      expect(t.toSet().length, t.length, reason: id);
    }
  });
}
