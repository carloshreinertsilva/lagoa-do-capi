import 'dart:io';

import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/ui/palette.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:capimatch/game/elogios.dart';
import 'package:capimatch/l10n/textos.dart';
import 'package:capimatch/lembretes/lembrete.dart';
import 'package:capimatch/promo/mais_jogos.dart';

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
    // Lembretes e chamadas dos outros jogos, traduzidos com tr(variável).
    usados.addAll(Lembrete.mensagens);
    usados.addAll(jogosDoCapi.map((j) => j.frase));
    usados.addAll(Elogios.palavras.values.expand((l) => l));
    expect(usados.length, greaterThan(25));
    // Lista tudo o que falta de uma vez.
    final faltam = [
      for (final t in usados)
        if ((Textos.mapa[t]?['en'] ?? '').isEmpty ||
            (Textos.mapa[t]?['es'] ?? '').isEmpty)
          t,
    ];
    expect(faltam, isEmpty, reason: 'sem tradução:\n${faltam.join('\n')}');
  });

  test('milhar segue o idioma', () {
    final antes = idiomaAtual;
    addTearDown(() => idiomaAtual = antes);
    idiomaAtual = 'pt';
    expect(milhar(12400), '12.400');
    idiomaAtual = 'en';
    expect(milhar(1012400), '1,012,400');
    expect(milhar(752), '752');
  });
}
