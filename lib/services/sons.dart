import 'ajustes.dart';
import 'sound/sound_player.dart';

/// Efeitos sonoros. Nunca derruba o jogo: som que falha só fica mudo.
abstract final class Sons {
  static SoundPlayer? _player;

  static Future<void> carrega() async {
    try {
      final p = SoundPlayer();
      await p.loadAll([
        for (var i = 1; i <= 5; i++) 'clear$i.wav',
        'click.wav',
        'lose.wav',
        'win.wav',
        'place.wav',
        for (var i = 2; i <= 4; i++) 'praise$i.wav',
        // Cena do tabuleiro: troca, especiais, resgate e comemoração.
        'swap.wav',
        'invalido.wav',
        'especial.wav',
        'raio.wav',
        'explosao.wav',
        'redemoinho.wav',
        'estrela.wav',
        'salvo.wav',
      ]);
      _player = p;
    } catch (_) {
      _player = null;
    }
  }

  static void toca(String arquivo, {double volume = 1}) {
    if (Ajustes.somAtivo) _player?.play(arquivo, volume: volume);
  }
}
