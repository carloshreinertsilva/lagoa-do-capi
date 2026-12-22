import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:capimatch/game/capi_gestos.dart';
import 'package:capimatch/game/capi_gestos_dados.dart';
import 'package:capimatch/game/capi_reacoes.dart';
import 'package:capimatch/screens/jogo/capi_reativo.dart';
import 'package:capimatch/screens/jogo/folhas_gestos.dart';
import 'package:capimatch/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void _passa(CapiReacoes c, double s, [void Function()? aCada]) {
  for (var i = 0; i < (s * 60).round(); i++) {
    c.avanca(1 / 60);
    aCada?.call();
  }
}

Future<void> _deVerdade(WidgetTester t, bool Function() ate) async {
  for (var i = 0; i < 200 && !ate(); i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await t.pump(const Duration(milliseconds: 16));
  }
  expect(ate(), isTrue);
}

void main() {
  group('folhas', () {
    testWidgets('a tabela bate com os arquivos, dentro do orçamento', (
      t,
    ) async {
      var disco = 0;
      for (final g in GestoCapi.values) {
        final f = folhasDosGestos[g]!;
        final dados = File(g.arquivo).readAsBytesSync();
        disco += dados.length;
        await t.runAsync(() async {
          final codec = await ui.instantiateImageCodec(dados);
          final im = (await codec.getNextFrame()).image;
          expect((im.width, im.height), (f.largura, f.altura), reason: g.name);
          im.dispose();
          codec.dispose();
        });
        expect(max(f.largura, f.altura), lessThanOrEqualTo(2048));
        expect(f.quadros / f.segundos, inInclusiveRange(12, 16));
        final folha = Rect.fromLTWH(0, 0, f.largura + 0.0, f.altura + 0.0);
        for (var q = 0; q < f.quadros; q++) {
          expect(folha.expandToInclude(f.fonte(q)), folha);
          expect(f.fonte(q).height, lessThanOrEqualTo(390));
          // Os pés ficam no chão da pintura (o salto é do jogo).
          expect(f.lugar(q).bottom, closeTo(720, 24), reason: '${g.name} $q');
        }
      }
      expect(disco, lessThan(2.5 * 1024 * 1024));
    });

    testWidgets('abre até o limite, troca e solta tudo', (t) async {
      final um = folhasDosGestos[GestoCapi.pulo]!.bytes;
      final dois = um + folhasDosGestos[GestoCapi.festa]!.bytes;
      final f = FolhasGestos(limite: dois)
        ..prepara([GestoCapi.pulo, GestoCapi.festa, GestoCapi.aceno]);
      await _deVerdade(t, () => f.pronta(GestoCapi.festa));
      expect(f.pronta(GestoCapi.pulo), isTrue);
      expect(f.pronta(GestoCapi.aceno), isFalse);
      f.prepara([GestoCapi.aceno, GestoCapi.pulo]);
      await _deVerdade(t, () => f.pronta(GestoCapi.aceno));
      expect(f.pronta(GestoCapi.pulo), isTrue);
      expect(f.bytes, lessThanOrEqualTo(dois));
      final im = f[GestoCapi.pulo]!;
      f.prepara([GestoCapi.espanto]);
      f.dispose();
      expect(im.debugDisposed, isTrue);
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      expect(f.bytes, 0, reason: 'a que estava abrindo também foi solta');
    });
  });

  group('reações com gesto', () {
    late CapiReacoes c;
    setUp(() => c = CapiReacoes(sorteio: Random(7))..gestoPronto = (_) => true);
    tearDown(() => c.dispose());

    test('cada reação passa a folha inteira e volta à pintura', () {
      for (final r in ReacaoCapi.values.where(
        (r) => r.gesto != null && !r.fim,
      )) {
        c
          ..recomeca()
          ..reage(r);
        final vistos = <int>[];
        _passa(c, r.segundos - 0.02, () {
          expect(c.pose.gesto, r.gesto);
          vistos.add(c.pose.quadro);
        });
        final n = folhasDosGestos[r.gesto]!.quadros;
        expect(vistos.toSet().length, n, reason: r.name);
        for (var i = 1; i < vistos.length; i++) {
          expect(vistos[i] - vistos[i - 1], inInclusiveRange(0, 1));
        }
        _passa(c, 0.05);
        expect(c.pose.gesto, isNull);
        expect(c.saindo!.$1.gesto, r.gesto);
        _passa(c, 0.2);
        expect(c.saindo, isNull);
        expect(c.pose.dy, closeTo(0, 1e-9));
      }
    });

    test('folha que não chegou: a reação de sempre, até o fim', () {
      var pronto = false;
      c
        ..gestoPronto = ((_) => pronto)
        ..combo(3);
      pronto = true;
      _passa(c, 0.8, () => expect(c.pose.gesto, isNull));
      expect(c.pose.imagem, ImagemCapi.comemora);
    });

    test('derrota: os ombros caem e fica a pintura triste', () {
      c.terminou(venceu: false);
      _passa(c, 0.5);
      expect(c.pose.gesto, GestoCapi.derrota);
      _passa(c, 2);
      expect(c.atual, ReacaoCapi.derrota);
      expect(c.pose.gesto, isNull);
      expect(c.pose.imagem, ImagemCapi.triste);
    });

    test('vitória dança em ciclo, mesmo se a folha atrasar', () {
      var pronto = false;
      c
        ..gestoPronto = ((_) => pronto)
        ..terminou(venceu: true);
      _passa(c, 0.4);
      expect(c.pose.gesto, isNull);
      pronto = true;
      final vistos = <int>[];
      _passa(c, 5, () => vistos.add(c.pose.quadro));
      expect(c.pose.gesto, GestoCapi.vitoria);
      expect(vistos.where((q) => q == 3).length, greaterThan(12));
    });

    test('sem animação não há gesto', () {
      c
        ..animado = false
        ..combo(4);
      expect(c.pose.gesto, isNull);
      expect(c.saindo, isNull);
      expect(c.provaveis, isEmpty);
    });

    test('adivinha o próximo gesto', () {
      expect(c.provaveis.first, GestoCapi.aplaudir);
      c.combo(2);
      expect(c.provaveis.take(2), [GestoCapi.aplaudir, GestoCapi.pulo]);
      c.combo(3);
      expect(c.provaveis.take(3), contains(GestoCapi.festa));
      c
        ..recomeca()
        ..metaInicial(9)
        ..fimDaJogada(restantes: 2, falta: 5);
      expect(c.provaveis.take(2), [GestoCapi.derrota, GestoCapi.nervoso]);
      c.fimDaJogada(restantes: 8, falta: 1);
      expect(c.provaveis.first, GestoCapi.vitoria);
    });
  });

  testWidgets('o canto nunca fica em branco e abre no máximo 30 MB', (t) async {
    Kit.animacoesLigadas = true;
    addTearDown(() => Kit.animacoesLigadas = false);
    final c = CapiReacoes(sorteio: Random(3));
    final chave = GlobalKey();
    await t.pumpWidget(
      Center(
        child: RepaintBoundary(
          key: chave,
          child: SizedBox(
            width: 114,
            height: 120,
            child: CapiReativo(reacoes: c),
          ),
        ),
      ),
    );
    await _deVerdade(t, () => c.gestoPronto!(GestoCapi.aplaudir));
    int abertas() => GestoCapi.values
        .where(c.gestoPronto!)
        .fold(0, (a, g) => a + folhasDosGestos[g]!.bytes);
    final vistos = <GestoCapi?>{};
    Future<int> cheios() async => (await t.runAsync(() async {
      final im =
          await (chave.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
      final b = (await im.toByteData())!;
      im.dispose();
      var n = 0;
      for (var i = 3; i < b.lengthInBytes; i += 4) {
        if (b.getUint8(i) > 200) n++;
      }
      return n;
    }))!;
    final parado = await cheios();
    expect(parado, greaterThan(3000));
    c.combo(2);
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 50));
      // O tempo de verdade em que a folha do pulo abre, durante as palmas.
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      vistos.add(c.pose.gesto);
      expect(abertas(), lessThanOrEqualTo(30 * 1024 * 1024));
      if (i == 10) {
        expect(c.pose.gesto, GestoCapi.aplaudir);
        c.combo(3);
      }
      expect(await cheios(), greaterThan(parado * 0.7), reason: 'quadro $i');
    }
    expect(vistos, {GestoCapi.aplaudir, GestoCapi.pulo, null});
    await t.pumpWidget(const SizedBox());
    expect(c.gestoPronto, isNull);
    c.dispose();
  });
}
