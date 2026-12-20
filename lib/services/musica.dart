import 'dart:async';

import 'package:flutter/widgets.dart';

import 'ajustes.dart';
import 'sound/musica_native.dart'
    if (dart.library.js_interop) 'sound/musica_web.dart';

/// Música de fundo em laço. Toca só com [Ajustes.musicaAtiva], pausa quando
/// o app vai para segundo plano e volta junto com ele. Nunca derruba o
/// jogo: qualquer falha deixa a música muda.
///
/// Só a carga do app ([inicia]) cria o player; nos testes ninguém chama,
/// e [atualiza], [pausa] e [retoma] sem player não fazem nada.
abstract final class Musica {
  static const arquivo = 'musica.mp3';
  static const volume = 0.35;

  static TocadorMusicaPlataforma? _tocador;
  static AppLifecycleListener? _ciclo;
  static bool _iniciando = false;
  static bool _emSegundoPlano = false;

  /// Prepara a música e começa a tocar se estiver ligada. Chamar de novo
  /// só reaplica o ajuste.
  static Future<void> inicia() async {
    if (_tocador != null || _iniciando) {
      atualiza();
      return;
    }
    _iniciando = true;
    try {
      _ciclo ??= AppLifecycleListener(onHide: pausa, onShow: retoma);
      final t = TocadorMusicaPlataforma();
      await t.prepara(arquivo, volume);
      _tocador = t;
      atualiza();
    } catch (e) {
      debugPrint('Música indisponível: $e');
      _tocador = null;
    } finally {
      _iniciando = false;
    }
  }

  /// Liga ou desliga conforme o ajuste (chame depois de mudar a música).
  static void atualiza() {
    if (Ajustes.musicaAtiva && !_emSegundoPlano) {
      _faz((t) => t.toca());
    } else {
      _faz((t) => t.pausa());
    }
  }

  /// App foi para segundo plano.
  static void pausa() {
    _emSegundoPlano = true;
    _faz((t) => t.pausa());
  }

  /// App voltou para a frente.
  static void retoma() {
    _emSegundoPlano = false;
    atualiza();
  }

  static void _faz(Future<void> Function(TocadorMusicaPlataforma) acao) {
    final t = _tocador;
    if (t == null) return;
    try {
      unawaited(acao(t).catchError((Object e) => debugPrint('Música: $e')));
    } catch (e) {
      debugPrint('Música: $e');
    }
  }
}
