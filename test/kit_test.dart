import 'package:capimatch/ui/kit.dart';
import 'package:capimatch/ui/vitrine_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a vitrine do kit monta sem erros', (t) async {
    await t.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const MaterialApp(home: VitrineKit()));
    await t.pumpAndSettle();
    expect(find.text('Vitrine do kit'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('com animações ligadas, cenário e confete desenham', (t) async {
    Kit.animacoesLigadas = true;
    addTearDown(() => Kit.animacoesLigadas = false);
    await t.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const MaterialApp(home: VitrineKit()));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    for (
      var i = 0;
      i < 6 && find.text('Soltar confete').evaluate().isEmpty;
      i++
    ) {
      await t.drag(find.byType(ListView), const Offset(0, -500));
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.text('Soltar confete'));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('BotaoCapi chama o toque, tem rótulo e desabilita', (t) async {
    var toques = 0;
    final semantica = t.ensureSemantics();
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              BotaoCapi(texto: 'Jogar', aoTocar: () => toques++),
              const BotaoCapi(texto: 'Parado', aoTocar: null),
            ],
          ),
        ),
      ),
    );
    await t.tap(find.text('Jogar'));
    await t.pumpAndSettle();
    expect(toques, 1);
    expect(find.bySemanticsLabel('Jogar'), findsOneWidget);
    await t.tap(find.text('Parado'), warnIfMissed: false);
    expect(toques, 1);
    semantica.dispose();
  });
}
