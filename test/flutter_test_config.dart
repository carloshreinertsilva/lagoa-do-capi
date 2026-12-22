import 'dart:async';

import 'package:capimatch/ui/kit.dart';

/// Configuração global dos testes (o `flutter test` carrega sozinho).
/// Desliga as animações contínuas do kit (respiro dos botões, cenário,
/// flutuar), senão o `pumpAndSettle` nunca termina.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Kit.animacoesLigadas = false;
  await testMain();
}
