import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'analise.dart';

/// Envia os eventos ao Firebase Analytics. Só existe se o Firebase iniciou;
/// sem `google-services.json` (Android) ou `GoogleService-Info.plist` (iOS),
/// [tenta] devolve null em silêncio e o jogo segue com [SemAnalise]. Veja
/// `docs/firebase.md`.
class AnaliseFirebase extends Analise {
  AnaliseFirebase._(this._fa);

  final FirebaseAnalytics _fa;

  static Future<Analise?> tenta({required bool ligada}) async {
    if (kIsWeb) return null;
    try {
      await Firebase.initializeApp(options: _opcoesIos())
          .timeout(const Duration(seconds: 4));
      final fa = FirebaseAnalytics.instance;
      unawaited(fa.setAnalyticsCollectionEnabled(ligada).catchError((_) {}));
      // Nada de personalização de anúncios (como no AdMob).
      unawaited(
        fa
            .setConsent(adPersonalizationSignalsConsentGranted: false)
            .catchError((_) {}),
      );
      return AnaliseFirebase._(fa);
    } catch (e) {
      debugPrint('Firebase indisponível: $e');
      return null;
    }
  }

  /// No iPhone, o `GoogleService-Info.plist` não entra no projeto do Xcode: o
  /// envio ao TestFlight passa os valores por `--dart-define` (secrets
  /// `FIREBASE_IOS_*`). Sem eles, vale o plist, se houver.
  static FirebaseOptions? _opcoesIos() {
    if (defaultTargetPlatform != TargetPlatform.iOS) return null;
    const apiKey = String.fromEnvironment('FIREBASE_IOS_API_KEY');
    const appId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
    if (apiKey.isEmpty || appId.isEmpty) return null;
    return const FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: String.fromEnvironment('FIREBASE_SENDER_ID'),
      projectId: 'capimatch-b7dc2',
      storageBucket: 'capimatch-b7dc2.firebasestorage.app',
      iosBundleId: 'com.capimatch.app',
    );
  }

  @override
  void registra(String nome, [Map<String, Object> dados = const {}]) {
    final p = <String, Object>{
      for (final e in dados.entries)
        e.key: switch (e.value) {
          final num n => n,
          final bool b => b ? 1 : 0,
          final v => '$v'.length > 100 ? '$v'.substring(0, 100) : '$v',
        },
    };
    _envia(_fa.logEvent(name: nome, parameters: p));
    // A compra também vai como `purchase`, que entra na receita do console.
    if (nome == Eventos.compra) {
      _envia(
        _fa.logPurchase(
          currency: 'BRL',
          value: (p['value'] as num?)?.toDouble(),
          items: [AnalyticsEventItem(itemId: '${p['produto']}')],
        ),
      );
    }
  }

  static void _envia(Future<void> f) =>
      unawaited(f.catchError((Object e) => debugPrint('Analytics: $e')));

  @override
  void defineLigada(bool ligada) => unawaited(
    _fa.setAnalyticsCollectionEnabled(ligada).catchError((Object _) {}),
  );
}
