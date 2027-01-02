import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/services/progresso.dart';

Future<Progresso> _novo([Map<String, Object> v = const {}]) async {
  SharedPreferences.setMockInitialValues(v);
  return Progresso.carrega();
}

void main() {
  test('a barra enche até 3, recomeça depois de cheia e perder zera', () async {
    final p = await _novo();
    expect(p.vitoriasSeguidas, 0);
    final barra = <int>[];
    for (var i = 1; i <= 7; i++) {
      await p.venceu(i, 2);
      barra.add(p.vitoriasSeguidas);
    }
    expect(barra, [1, 2, 3, 1, 2, 3, 1]);
    await p.perdeu(8);
    expect(p.vitoriasSeguidas, 0);
  });

  test('a barra sobrevive a reabrir o jogo', () async {
    final p = await _novo();
    await p.venceu(1, 3);
    expect((await Progresso.carrega()).vitoriasSeguidas, 1);
  });

  test('derrotas contam por fase e somem ao vencer', () async {
    final p = await _novo();
    await p.perdeu(7);
    await p.perdeu(7);
    await p.perdeu(8);
    expect(p.derrotasSeguidas(7), 2);
    expect(p.derrotasSeguidas(8), 1);
    await p.venceu(7, 1);
    expect(p.derrotasSeguidas(7), 0);
    expect(p.derrotasSeguidas(8), 1);
  });

  test('ferramentas têm saldo e não ficam negativas', () async {
    final p = await _novo();
    expect(await p.usaFerramenta(Ferramenta.pa), isFalse);
    await p.somaFerramenta(Ferramenta.pa, 2);
    await p.somaFerramenta(Ferramenta.martelo);
    expect(await p.usaFerramenta(Ferramenta.pa), isTrue);
    expect(p.ferramenta(Ferramenta.pa), 1);
    expect(p.ferramenta(Ferramenta.martelo), 1);
    expect(p.ferramenta(Ferramenta.redemoinho), 0);
  });

  test('o contador de filhotes acumula e ignora zero', () async {
    final p = await _novo();
    await p.somaFilhotes(3);
    await p.somaFilhotes(0);
    await p.somaFilhotes(2);
    expect(p.filhotesTotal, 5);
  });
}
