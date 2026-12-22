// Folha de contato das reações do Capi, tirada da tela de jogo de verdade.
//   flutter test tool/capi_folha.dart
// Salva .capturas/folha.png, .capturas/tela_390.png e .capturas/tela_320.png.
import 'dart:io';
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:ui' as ui;

import 'package:capimatch/game/capi_reacoes.dart';
import 'package:capimatch/game/lagoa_game.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/screens/jogo/capi_reativo.dart';
import 'package:capimatch/screens/jogo_screen.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _pr = 3.0;

Future<void> _espera(WidgetTester t, int ms) async {
  for (var i = 0; i < ms; i += 16) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  testWidgets('folha', (t) async {
    idiomaAtual = 'pt';
    for (final (nome, arq) in [
      ('Lilita', 'LilitaOne-Regular'),
      ('Fredoka', 'Fredoka-Variable'),
    ]) {
      final f = FontLoader(nome)
        ..addFont(rootBundle.load('assets/fonts/$arq.ttf'));
      await t.runAsync(f.load);
    }
    addTearDown(t.view.reset);
    Directory('.capturas').createSync();

    final cenas = <(String, void Function(CapiReacoes), int)>[
      ('repouso', (_) {}, 16),
      ('olha esquerda', (c) => c.dedo(-1, 0), 400),
      ('olha direita', (c) => c.dedo(1, 0), 400),
      ('olha cima', (c) => c.dedo(0, -1), 400),
      ('olha lagoa', (c) => c.dedo(0.7, -0.7), 400),
      ('sorriso', (c) => c.reage(ReacaoCapi.sorriso), 350),
      ('aceno', (c) => c.reage(ReacaoCapi.aceno), 330),
      ('confuso', (c) => c.trocaInvalida(), 350),
      ('espanto', (c) => c.surpresa(), 130),
      ('combo x2', (c) => c.combo(2), 380),
      ('combo x3', (c) => c.combo(3), 430),
      ('combo x4+', (c) => c.combo(4), 930),
      ('torcendo', (c) => c.reage(ReacaoCapi.torcendo), 600),
      ('nervoso', (c) => c.reage(ReacaoCapi.nervoso), 480),
      ('bocejo', (c) => c.reage(ReacaoCapi.bocejo), 650),
      ('espreguiça', (c) => c.reage(ReacaoCapi.espreguica), 650),
      ('vitória', (c) => c.terminou(venceu: true), 300),
      ('derrota', (c) => c.terminou(venceu: false), 700),
    ];
    final linhas = <(String, List<ui.Image>)>[];

    for (final tela in const [Size(390, 844), Size(320, 568)]) {
      t.view.physicalSize = tela;
      t.view.devicePixelRatio = 1;
      SharedPreferences.setMockInitialValues({
        'viu_ferramentas': true,
        'viu_barra': true,
        'viu_lodo': true,
      });
      final p = await Progresso.carrega();
      final chave = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: chave,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: JogoScreen(key: ValueKey(tela), numero: 12, progresso: p),
          ),
        ),
      );
      final jogo = t
          .widget<GameWidget<LagoaGame>>(find.byType(GameWidget<LagoaGame>))
          .game!;
      for (var i = 0; i < 150; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(jogo.isLoaded, isTrue);
      await _espera(t, 1000);
      final capi = t.widget<CapiReativo>(find.byType(CapiReativo)).reacoes;

      Future<ui.Image> foto(Rect? r) async {
        final b =
            chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        // ignore: invalid_use_of_protected_member
        final camada = b.layer! as OffsetLayer;
        return (await t.runAsync(
          () => camada.toImage(r ?? (Offset.zero & tela), pixelRatio: _pr),
        ))!;
      }

      Future<void> salva(String nome, ui.Image im) async {
        final d = await t.runAsync(
          () => im.toByteData(format: ui.ImageByteFormat.png),
        );
        File('.capturas/$nome.png').writeAsBytesSync(d!.buffer.asUint8List());
      }

      final r = t.getRect(find.byType(CapiReativo));
      final quadro = Rect.fromLTRB(0, r.top - 34, r.right + 22, tela.height);
      final fotos = <ui.Image>[];
      for (final (nome, faz, ms) in cenas) {
        capi.recomeca();
        // Sem o dedo, o olhar volta ao centro antes da próxima.
        for (var i = 0; i < 90; i++) {
          await t.pump(const Duration(milliseconds: 16));
          if (i > 60 && capi.pose.palpebra == 0) break;
        }
        capi.recomeca();
        faz(capi);
        await _espera(t, ms);
        fotos.add(await foto(quadro));
        if (nome == 'olha lagoa') {
          await salva('tela_${tela.width.round()}', await foto(null));
        }
      }
      // A piscada, quadro a quadro, até o olho quase fechar.
      capi.recomeca();
      for (var i = 0; i < 400 && capi.pose.palpebra < 0.45; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      fotos.add(await foto(quadro));
      while (capi.pose.palpebra > 0 && capi.pose.palpebra < 0.93) {
        await t.pump(const Duration(milliseconds: 8));
      }
      fotos.add(await foto(quadro));
      linhas.add(('${tela.width.round()} px', fotos));
    }

    // Monta a folha: um bloco por largura de tela.
    final nomes = [
      for (final (n, _, _) in cenas) n,
      'piscar (meio)',
      'piscar (fechado)',
    ];
    const col = 7, larg = 300.0, rot = 34.0;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    var y = 0.0;
    final tinta = Paint()..filterQuality = FilterQuality.medium;
    c.drawColor(const Color(0xFF0B2A5C), BlendMode.src);
    for (final (titulo, fotos) in linhas) {
      final k = larg / fotos.first.width;
      final alt = fotos.first.height * k;
      for (final (i, f) in fotos.indexed) {
        final x = (i % col) * (larg + 6);
        final yy = y + (i ~/ col) * (alt + rot);
        TextPainter(
            text: TextSpan(
              text: '$titulo  ${nomes[i]}',
              style: const TextStyle(fontFamily: 'Fredoka', fontSize: 22),
            ),
            textDirection: TextDirection.ltr,
          )
          ..layout()
          ..paint(c, Offset(x + 6, yy + 3));
        c.drawImageRect(
          f,
          Rect.fromLTWH(0, 0, f.width.toDouble(), f.height.toDouble()),
          Rect.fromLTWH(x, yy + rot, larg, alt),
          tinta,
        );
      }
      y += (fotos.length / col).ceil() * (alt + rot) + 10;
    }
    final im = (await t.runAsync(
      () => rec.endRecording().toImage((col * (larg + 6)).round(), y.round()),
    ))!;
    final d = (await t.runAsync(
      () => im.toByteData(format: ui.ImageByteFormat.png),
    ))!;
    File('.capturas/folha.png').writeAsBytesSync(d.buffer.asUint8List());
    await t.pumpWidget(const SizedBox());
    await t.pump();
  });
}
