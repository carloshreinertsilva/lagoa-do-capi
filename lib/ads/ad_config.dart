import 'package:flutter/foundation.dart';

/// IDs dos blocos de anúncio do AdMob, por plataforma. Para ir aos anúncios
/// de verdade, preencha os quatro `real*` abaixo; nada mais muda no Dart. Os
/// IDs de app do AdMob ficam em `android/app/build.gradle.kts` (`admobAppId`)
/// e em `ios/Runner/Info.plist` (`GADApplicationIdentifier`).
///
/// Enquanto um `real*` da plataforma estiver vazio, e sempre em depuração ou
/// com `--dart-define=ADMOB_TEST=true`, valem os blocos de teste do Google:
/// aparecem como "Test Ad" e não contam como tráfego inválido.
abstract final class AdConfig {
  static const forcaTeste = bool.fromEnvironment('ADMOB_TEST');

  static const testeVideoAndroid = 'ca-app-pub-3940256099942544/5224354917';
  static const testeIntersticialAndroid =
      'ca-app-pub-3940256099942544/1033173712';
  static const testeVideoIos = 'ca-app-pub-3940256099942544/1712485313';
  static const testeIntersticialIos = 'ca-app-pub-3940256099942544/4411468910';

  static const realVideoAndroid = '';
  static const realIntersticialAndroid = '';
  static const realVideoIos = '';
  static const realIntersticialIos = '';

  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  static String get _realVideo => _ios ? realVideoIos : realVideoAndroid;
  static String get _realIntersticial =>
      _ios ? realIntersticialIos : realIntersticialAndroid;

  static bool get usaTeste =>
      kDebugMode ||
      forcaTeste ||
      _realVideo.isEmpty ||
      _realIntersticial.isEmpty;

  static String get video =>
      usaTeste ? (_ios ? testeVideoIos : testeVideoAndroid) : _realVideo;

  static String get intersticial => usaTeste
      ? (_ios ? testeIntersticialIos : testeIntersticialAndroid)
      : _realIntersticial;
}
