import 'dart:math';

import 'package:capimatch/game/capi_reacoes.dart';
import 'package:flutter_test/flutter_test.dart';

/// Passa [s] segundos em quadros de 1/60 e devolve as reações que apareceram.
Set<ReacaoCapi> _passa(CapiReacoes c, double s, [void Function()? aCada]) {
  final vistas = <ReacaoCapi>{};
  for (var i = 0; i < (s * 60).round(); i++) {
    c.avanca(1 / 60);
    if (c.atual case final a?) vistas.add(a);
    aCada?.call();
  }
  return vistas;
}

void main() {
  late CapiReacoes c;
  setUp(() => c = CapiReacoes(sorteio: Random(7)));
  tearDown(() => c.dispose());

  group('evento e reação', () {
    test('combos crescem: balanço, pulo, festa', () {
      for (final (n, r) in [
        (2, ReacaoCapi.balanco),
        (3, ReacaoCapi.pulo),
        (4, ReacaoCapi.festa),
        (9, ReacaoCapi.festa),
      ]) {
        c
          ..recomeca()
          ..combo(n);
        expect(c.atual, r);
      }
      c
        ..recomeca()
        ..combo(1);
      expect(c.atual, isNull);
    });

    test('trio simples sorri ou acena, nunca duas vezes o aceno', () {
      final vistas = <ReacaoCapi?>[];
      for (var i = 0; i < 60; i++) {
        c.trioSimples();
        vistas.add(c.atual);
        _passa(c, 1);
      }
      expect(vistas.toSet(), {ReacaoCapi.sorriso, ReacaoCapi.aceno});
      for (var i = 1; i < vistas.length; i++) {
        expect(
          vistas[i] == ReacaoCapi.aceno && vistas[i - 1] == ReacaoCapi.aceno,
          isFalse,
        );
      }
    });

    test('nada além da derrota usa a imagem triste', () {
      for (final r in ReacaoCapi.values) {
        final triste =
            r.imagem == ImagemCapi.triste || r.parada == ImagemCapi.triste;
        expect(triste, r == ReacaoCapi.derrota, reason: r.name);
      }
    });

    test('toda reação de jogada dura de 0,4 a 1,3 s e volta ao repouso', () {
      for (final r in ReacaoCapi.values.where((r) => !r.fim)) {
        expect(r.segundos, inInclusiveRange(0.4, 1.3), reason: r.name);
        c
          ..recomeca()
          ..reage(r);
        _passa(c, r.segundos + 0.3);
        expect(c.atual, isNull, reason: r.name);
        expect(c.pose.imagem, ImagemCapi.feliz);
        expect(c.pose.giro, closeTo(0, 1e-6), reason: r.name);
      }
    });
  });

  group('prioridade', () {
    test('o mais importante interrompe; o menos importante espera', () {
      c.trioSimples();
      c.combo(2);
      expect(c.atual, ReacaoCapi.balanco);
      c.surpresa();
      expect(c.atual, ReacaoCapi.espanto);
      c.combo(2);
      expect(c.atual, ReacaoCapi.espanto);
      c.combo(4);
      expect(c.atual, ReacaoCapi.festa);
      c.trocaInvalida();
      expect(c.atual, ReacaoCapi.festa);
      c.terminou(venceu: true);
      c.combo(5);
      expect(c.atual, ReacaoCapi.vitoria);
    });

    test('a interrupção não dá salto na pose', () {
      c.combo(3);
      _passa(c, 0.45);
      final antes = c.pose;
      c.combo(4);
      expect(c.pose.dy, closeTo(antes.dy, 1e-9));
      expect(c.pose.giro, closeTo(antes.giro, 1e-9));
    });

    test('o fim fica até recomeçar', () {
      c.terminou(venceu: false);
      _passa(c, 30);
      expect(c.atual, ReacaoCapi.derrota);
      expect(c.pose.imagem, ImagemCapi.triste);
      c.recomeca();
      expect(c.atual, isNull);
      expect(c.pose.imagem, ImagemCapi.feliz);
    });

    test('a mesma reação alterna a variação', () {
      double giro() {
        c
          ..recomeca()
          ..trocaInvalida();
        _passa(c, 0.4);
        return c.pose.giro;
      }

      final a = giro(), b = giro(), d = giro();
      expect(a.sign, -b.sign);
      expect(a.sign, d.sign);
    });
  });

  group('olhar', () {
    test('segue o dedo, passa pelo estouro e volta ao centro', () {
      c.dedo(1, -0.5);
      _passa(c, 0.4);
      expect(c.pose.olharX, closeTo(1, 0.02));
      expect(c.pose.olharY, closeTo(-0.5, 0.02));
      c.estouro(-1, -1);
      _passa(c, 0.4);
      expect(c.pose.olharX, closeTo(-1, 0.05));
      c.soltou();
      _passa(c, 2);
      expect(c.pose.olharX, 0);
      expect(c.pose.olharY, 0);
    });

    test('anda com suavidade e nunca passa de 1', () {
      c.dedo(5, -5);
      var antes = 0.0;
      _passa(c, 1, () {
        final x = c.pose.olharX;
        expect(x - antes, lessThan(0.3));
        expect(x, lessThanOrEqualTo(1));
        antes = x;
      });
      expect(c.pose.olharY, greaterThanOrEqualTo(-1));
    });

    test('olha para a dica quando ela aparece', () {
      c.dica(0.8, -0.6);
      _passa(c, 1.2);
      expect(c.pose.olharX, closeTo(0.8, 0.05));
    });
  });

  group('humor', () {
    void joga(int falta, {int restantes = 15}) =>
        c.fimDaJogada(restantes: restantes, falta: falta);

    test('quatro jogadas sem avanço: torce; avançou: acalma', () {
      c.metaInicial(10);
      for (var i = 0; i < 3; i++) {
        joga(10);
        expect(c.humor, HumorCapi.calmo);
      }
      joga(10);
      expect(c.humor, HumorCapi.torcendo);
      expect(_passa(c, 1), contains(ReacaoCapi.torcendo));
      joga(9);
      expect(c.humor, HumorCapi.calmo);
    });

    test('nas últimas 5 jogadas treme e olha para o contador', () {
      c.metaInicial(10);
      joga(8, restantes: 6);
      expect(c.humor, HumorCapi.calmo);
      joga(7, restantes: 5);
      expect(c.humor, HumorCapi.nervoso);
      var alto = 0.0;
      final vistas = _passa(c, 1.2, () => alto = min(alto, c.pose.olharY));
      expect(vistas, contains(ReacaoCapi.nervoso));
      expect(alto, lessThan(-0.9));
    });

    test('meta cumprida ou partida sem meta: sem nervosismo', () {
      c.fimDaJogada(restantes: 2, falta: 0);
      expect(c.humor, HumorCapi.calmo);
      c.fimDaJogada(restantes: 1, falta: null);
      expect(c.humor, HumorCapi.calmo);
    });

    test('o dedo na tela tira o nervosismo e o bocejo da frente', () {
      c.reage(ReacaoCapi.nervoso);
      c.dedo(0, -1);
      expect(c.atual, isNull);
      joga(5, restantes: 3);
      expect(_passa(c, 8), isEmpty);
    });
  });

  group('parado', () {
    test('pisca em intervalos irregulares', () {
      final inicios = <double>[];
      var t = 0.0, fechado = false;
      // Com o dedo na tela não há bocejo: só as piscadas fecham o olho.
      c.dedo(0, 0);
      _passa(c, 90, () {
        t += 1 / 60;
        final agora = c.pose.palpebra > 0.5;
        if (agora && !fechado) inicios.add(t);
        fechado = agora;
      });
      expect(inicios.length, inInclusiveRange(12, 45));
      final vaos = {
        for (var i = 1; i < inicios.length; i++)
          (inicios[i] - inicios[i - 1]).toStringAsFixed(1),
      };
      expect(vaos.length, greaterThan(6));
    });

    test('depois de uns segundos boceja ou se espreguiça', () {
      expect(_passa(c, 4), isEmpty);
      final vistas = _passa(c, 60);
      expect(vistas, {ReacaoCapi.bocejo, ReacaoCapi.espreguica});
    });
  });

  test('sem animação só troca a imagem, sem piscar nem mexer', () {
    c
      ..animado = false
      ..combo(4)
      ..dedo(1, 1);
    expect(c.pose.imagem, ImagemCapi.comemora);
    expect(c.pose.dy, 0);
    expect(c.pose.olharX, 0);
    c.avanca(ReacaoCapi.festa.segundos);
    expect(c.pose.imagem, ImagemCapi.feliz);
    _passa(c, 30, () => expect(c.pose.palpebra, 0));
    expect(c.atual, isNull);
  });
}
