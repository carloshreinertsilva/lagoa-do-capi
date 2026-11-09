import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/mapa_screen.dart';
import 'services/progresso.dart';
import 'services/sons.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final progresso = await Progresso.carrega();
  unawaited(Sons.carrega());
  runApp(CapiMatchApp(progresso: progresso));
}

class CapiMatchApp extends StatelessWidget {
  const CapiMatchApp({super.key, required this.progresso});
  final Progresso progresso;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CapiMatch!',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'Fredoka',
    ),
    home: MapaScreen(progresso: progresso),
  );
}
