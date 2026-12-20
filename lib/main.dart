import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/abertura_screen.dart';
import 'ui/palette.dart';
import 'ui/vitrine_kit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp])
        .catchError((Object _) {}),
  );
  runApp(const CapiMatchApp());
}

class CapiMatchApp extends StatelessWidget {
  const CapiMatchApp({super.key});

  /// Rota inicial `/vitrine` (web: `#/vitrine`) abre a vitrine do kit
  /// visual, só para conferência. Nenhum botão do jogo leva até ela.
  static bool get _vitrine =>
      WidgetsBinding.instance.platformDispatcher.defaultRouteName == '/vitrine';

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CapiMatch!',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Cores.agua,
        brightness: Brightness.dark,
        surface: Cores.painel,
      ),
      scaffoldBackgroundColor: Cores.fundoBase,
      fontFamily: 'Fredoka',
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Cores.painel,
        modalBackgroundColor: Cores.painel,
      ),
      dialogTheme: const DialogThemeData(backgroundColor: Cores.painel),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    ),
    home: _vitrine ? const VitrineKit() : const AberturaScreen(),
  );
}
