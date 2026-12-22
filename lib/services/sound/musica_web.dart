import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

/// Navegador: um elemento `<audio>` em laço. O navegador só deixa o áudio
/// começar depois de um gesto do jogador; se o `play()` for recusado, a
/// música tenta de novo no primeiro toque ou tecla.
class TocadorMusicaPlataforma {
  /// Eventos que contam como gesto do jogador (no toque, o `pointerdown`
  /// não conta; o `pointerup` e o `touchend` sim).
  static const _gestos = [
    'pointerdown',
    'pointerup',
    'touchend',
    'click',
    'keydown',
  ];

  web.HTMLAudioElement? _audio;
  JSFunction? _ouvinte;
  bool _querTocar = false;

  Future<void> prepara(String arquivo, double volume) async {
    final url = ui_web.assetManager.getAssetUrl('assets/audio/$arquivo');
    _audio = web.HTMLAudioElement()
      ..src = url
      ..loop = true
      ..preload = 'auto'
      ..volume = volume;
  }

  Future<void> toca() async {
    _querTocar = true;
    _tenta();
  }

  Future<void> pausa() async {
    _querTocar = false;
    _soltaGestos();
    final a = _audio;
    if (a != null && !a.paused) a.pause();
  }

  void _tenta() {
    final a = _audio;
    if (a == null || !_querTocar || !a.paused) return;
    try {
      a.play().toDart.then((_) {
        _soltaGestos();
        // Desligada enquanto o play() ainda respondia.
        if (!_querTocar) a.pause();
      }, onError: (Object _) => _esperaGesto());
    } catch (_) {
      _esperaGesto();
    }
  }

  void _esperaGesto() {
    if (_ouvinte != null || !_querTocar) return;
    final f = ((web.Event _) => _tenta()).toJS;
    _ouvinte = f;
    // Na fase de captura, antes de o Flutter tratar o evento.
    for (final g in _gestos) {
      web.window.addEventListener(g, f, true.toJS);
    }
  }

  void _soltaGestos() {
    final f = _ouvinte;
    if (f == null) return;
    _ouvinte = null;
    for (final g in _gestos) {
      web.window.removeEventListener(g, f, true.toJS);
    }
  }
}
