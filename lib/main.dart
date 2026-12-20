import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/abertura_screen.dart';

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

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CapiMatch!',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'Fredoka',
    ),
    home: const AberturaScreen(),
  );
}
