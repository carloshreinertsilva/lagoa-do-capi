import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:capimatch/core/missoes.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/screens/missoes_sheet.dart';
import 'package:capimatch/ui/kit.dart';

void main() {
  for (final largura in [320.0, 375.0]) {
    for (final idioma in ['pt', 'en', 'es']) {
      testWidgets('painel cabe em $largura px ($idioma)', (t) async {
        idiomaAtual = idioma;
        addTearDown(() => idiomaAtual = 'pt');
        t.view.physicalSize = Size(largura, 720);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final e = EstadoMissoes(sequencia: 12, ultimoDia: 400)
          ..garanteDia(400, 12);
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(body: MissoesSheet(estado: e, hoje: 400)),
          ),
        );
        expect(t.takeException(), isNull);
        // Um prêmio com estrela para cada marco da sequência (3, 7, 14, 30).
        expect(find.byType(EstrelaCapi), findsNWidgets(4));
      });
    }
  }
}
