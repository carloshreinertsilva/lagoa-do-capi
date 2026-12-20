import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/idioma.dart';

/// A versão instalada, como "1.0.0 (12)". Null se o aparelho não informar.
Future<String?> versaoInstalada() async {
  try {
    final i = await PackageInfo.fromPlatform();
    return i.buildNumber.isEmpty
        ? i.version
        : '${i.version} (${i.buildNumber})';
  } catch (e) {
    debugPrint('Versão do app: $e');
    return null;
  }
}

/// Abre as preferências do aparelho. Se falharem ou demorarem, o jogo segue
/// com preferências em memória: dá para jogar, só não fica salvo.
Future<SharedPreferences> obtemPreferencias({
  Duration limite = const Duration(seconds: 2),
}) async {
  try {
    return await SharedPreferences.getInstance().timeout(limite);
  } catch (e) {
    debugPrint('Preferências indisponíveis: $e');
    return PreferenciasEmMemoria();
  }
}

/// Som, música e idioma, salvos no aparelho.
class Ajustes extends ChangeNotifier {
  Ajustes(this._p) {
    somAtivo = som;
    musicaAtiva = musica;
    final i = _p.getString(_chaveIdioma);
    if (i != null && idiomas.contains(i)) idiomaAtual = i;
  }

  static const idiomas = ['pt', 'en', 'es'];
  static const _chaveIdioma = 'idioma';

  /// Cópia de [som] para quem toca efeitos sem ter o objeto em mãos.
  static bool somAtivo = true;

  /// Cópia de [musica], com a mesma finalidade.
  static bool musicaAtiva = true;

  final SharedPreferences _p;

  bool get som => _p.getBool('som') ?? true;
  bool get musica => _p.getBool('musica') ?? true;
  String get idioma => idiomaAtual;

  Future<void> defineSom(bool ligado) async {
    somAtivo = ligado;
    notifyListeners();
    await _p.setBool('som', ligado);
  }

  Future<void> defineMusica(bool ligada) async {
    musicaAtiva = ligada;
    notifyListeners();
    await _p.setBool('musica', ligada);
  }

  /// Lembrete diário (ligado por padrão).
  bool get lembrete => _p.getBool('lembrete') ?? true;

  Future<void> defineLembrete(bool ligado) async {
    await _p.setBool('lembrete', ligado);
    notifyListeners();
  }

  /// Estatísticas de uso (ligadas por padrão; o jogador pode desligar).
  bool get estatisticas => _p.getBool('estatisticas') ?? true;

  Future<void> defineEstatisticas(bool ligadas) async {
    await _p.setBool('estatisticas', ligadas);
    notifyListeners();
  }

  Future<void> defineIdioma(String novo) async {
    if (!idiomas.contains(novo)) return;
    idiomaAtual = novo;
    notifyListeners();
    await _p.setString(_chaveIdioma, novo);
  }

  /// Apaga tudo o que o jogo guardou no aparelho e volta aos padrões.
  Future<void> apagaTudo() async {
    await _p.clear();
    idiomaAtual = idiomaDoAparelho();
    somAtivo = true;
    musicaAtiva = true;
    notifyListeners();
  }
}

/// Reserva para quando o armazenamento do aparelho não responde.
class PreferenciasEmMemoria implements SharedPreferences {
  final _dados = <String, Object>{};

  Future<bool> _guarda(String chave, Object valor) async {
    _dados[chave] = valor;
    return true;
  }

  @override
  Set<String> getKeys() => _dados.keys.toSet();
  @override
  Object? get(String key) => _dados[key];
  @override
  bool? getBool(String key) => _dados[key] as bool?;
  @override
  int? getInt(String key) => _dados[key] as int?;
  @override
  double? getDouble(String key) => _dados[key] as double?;
  @override
  String? getString(String key) => _dados[key] as String?;
  @override
  List<String>? getStringList(String key) =>
      (_dados[key] as List<Object?>?)?.cast<String>().toList();
  @override
  bool containsKey(String key) => _dados.containsKey(key);
  @override
  Future<bool> setBool(String key, bool value) => _guarda(key, value);
  @override
  Future<bool> setInt(String key, int value) => _guarda(key, value);
  @override
  Future<bool> setDouble(String key, double value) => _guarda(key, value);
  @override
  Future<bool> setString(String key, String value) => _guarda(key, value);
  @override
  Future<bool> setStringList(String key, List<String> value) =>
      _guarda(key, value);
  @override
  Future<bool> remove(String key) async {
    _dados.remove(key);
    return true;
  }

  @override
  Future<bool> clear() async {
    _dados.clear();
    return true;
  }

  @override
  Future<bool> commit() async => true;
  @override
  Future<void> reload() async {}
}
