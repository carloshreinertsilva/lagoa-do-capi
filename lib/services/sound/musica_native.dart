import 'package:flame_audio/flame_audio.dart';

/// Celular: um único player em laço, no modo de mídia (o de baixa latência
/// é para efeitos curtos). Mistura com a música do próprio jogador, como os
/// efeitos em `sound_native.dart`.
class TocadorMusicaPlataforma {
  static final _contexto = AudioContextConfig(
    focus: AudioContextConfigFocus.mixWithOthers,
  ).build();

  AudioPlayer? _player;

  Future<void> prepara(String arquivo, double volume) async {
    final p = AudioPlayer()..audioCache = FlameAudio.audioCache;
    try {
      await p.setAudioContext(_contexto);
      await p.setReleaseMode(ReleaseMode.loop);
      await p.setVolume(volume);
      await p.setSource(AssetSource(arquivo));
    } catch (_) {
      await p.dispose();
      rethrow;
    }
    _player = p;
  }

  Future<void> toca() async {
    final p = _player;
    if (p == null || p.state == PlayerState.playing) return;
    await p.resume();
  }

  Future<void> pausa() async {
    final p = _player;
    if (p == null || p.state != PlayerState.playing) return;
    await p.pause();
  }
}
