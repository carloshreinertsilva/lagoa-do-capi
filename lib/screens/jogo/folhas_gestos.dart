import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../game/capi_gestos.dart';
import '../../game/capi_gestos_dados.dart';

/// As folhas dos gestos abertas agora. Abre uma por vez, fora do quadro, na
/// ordem do que é mais provável, e fecha as que não cabem em [limite].
class FolhasGestos {
  FolhasGestos({this.limite = 30 * 1024 * 1024, AssetBundle? pacote})
    : _pacote = pacote ?? rootBundle;

  /// Teto da memória das folhas abertas, em bytes.
  final int limite;
  final AssetBundle _pacote;
  final _abertas = <GestoCapi, ui.Image>{};
  final _falhou = <GestoCapi>{};
  List<GestoCapi> _quer = const [];
  bool _abrindo = false, _fim = false;

  ui.Image? operator [](GestoCapi g) => _abertas[g];
  bool pronta(GestoCapi g) => _abertas.containsKey(g);

  int get bytes => _abertas.keys.fold(0, (a, g) => a + _bytes(g));

  static int _bytes(GestoCapi g) => folhasDosGestos[g]!.bytes;

  /// Deixa abertas as primeiras de [provaveis] que couberem no limite.
  void prepara(List<GestoCapi> provaveis) {
    if (_fim) return;
    var total = 0;
    final cabem = <GestoCapi>[];
    for (final g in provaveis) {
      if (_falhou.contains(g) || total + _bytes(g) > limite) continue;
      total += _bytes(g);
      cabem.add(g);
    }
    if (listEquals(cabem, _quer)) return;
    _quer = cabem;
    // As outras fecham só quando o lugar delas faz falta.
    if (!_abrindo) unawaited(_abre());
  }

  Future<void> _abre() async {
    _abrindo = true;
    while (!_fim) {
      final g = _quer.where((g) => !pronta(g)).firstOrNull;
      if (g == null) break;
      _abertas.removeWhere((a, im) {
        if (_quer.contains(a) || bytes + _bytes(g) <= limite) return false;
        im.dispose();
        return true;
      });
      try {
        final dados = await _pacote.load(g.arquivo);
        final codec = await ui.instantiateImageCodec(
          dados.buffer.asUint8List(dados.offsetInBytes, dados.lengthInBytes),
        );
        final im = (await codec.getNextFrame()).image;
        codec.dispose();
        if (_fim || !_quer.contains(g)) {
          im.dispose();
        } else {
          _abertas[g] = im;
        }
      } catch (e) {
        // Sem a folha, o jogo segue com as pinturas.
        _falhou.add(g);
        _quer = [..._quer]..remove(g);
        debugPrint('Gesto ${g.name}: $e');
      }
    }
    _abrindo = false;
  }

  void dispose() {
    _fim = true;
    for (final im in _abertas.values) {
      im.dispose();
    }
    _abertas.clear();
  }
}
