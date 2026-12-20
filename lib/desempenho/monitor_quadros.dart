import 'dart:async';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../analise/analise.dart';
import '../game/efeitos.dart';
import '../ui/kit.dart';
import 'qualidade.dart';

/// Mede os quadros do aparelho com [SchedulerBinding.addTimingsCallback] e
/// ajusta a [Qualidade] sozinho. Um quadro é lento acima de [limite] (33 ms,
/// a regra do manual: mínimo 30 por segundo).
///
/// Não aloca nada por quadro: só soma contadores. O registro vai pela
/// [Analise] uma vez a cada [janelasPorRegistro] janelas.
class MonitorQuadros {
  MonitorQuadros({
    required this.analise,
    required SharedPreferences prefs,
    this.quadrosPorJanela = 240,
    this.janelasPorRegistro = 10,
    this.limite = const Duration(milliseconds: 33),
  }) : _p = prefs,
       controlador = ControladorQualidade(
         nivel: Qualidade.porNome(prefs.getString(_chave)),
       );

  static const _chave = 'qualidade_grafica';

  final Analise analise;
  final SharedPreferences _p;
  final ControladorQualidade controlador;
  final int quadrosPorJanela, janelasPorRegistro;
  final Duration limite;

  int _quadros = 0, _lentos = 0, _janelas = 0;
  int _quadrosTotal = 0, _lentosTotal = 0;
  String _aparelho = '?';
  bool _ligado = false;

  Qualidade get nivel => controlador.nivel;

  /// Aplica o nível salvo e começa a medir.
  void inicia() {
    if (_ligado) return;
    _ligado = true;
    aplica(controlador.nivel);
    analise.qualidadeGrafica(controlador.nivel.name, motivo: 'inicio');
    unawaited(_descobreAparelho());
    SchedulerBinding.instance.addTimingsCallback(_recebe);
  }

  void para() {
    if (!_ligado) return;
    _ligado = false;
    SchedulerBinding.instance.removeTimingsCallback(_recebe);
  }

  /// Liga o nível nos efeitos do jogo e no kit.
  static void aplica(Qualidade q) {
    NivelEfeitos.particulas = q.particulas;
    NivelEfeitos.brilhos = q.brilhos;
    Kit.sombrasLigadas = q.sombras;
    Kit.animacoesLigadas = q.animacoes;
  }

  void _recebe(List<FrameTiming> quadros) {
    for (final q in quadros) {
      final lento = q.buildDuration > limite || q.rasterDuration > limite;
      _quadros++;
      if (lento) _lentos++;
    }
    if (_quadros >= quadrosPorJanela) _fechaJanela();
  }

  void _fechaJanela() {
    // Fora da versão publicada, cada janela vai para o log (medição em
    // aparelho com `flutter run --profile`).
    if (!kReleaseMode) {
      debugPrint(
        'quadros: $_lentos lentos de $_quadros '
        '(${(100 * _lentos / _quadros).toStringAsFixed(1)}%), '
        'qualidade ${controlador.nivel.name}',
      );
    }
    final novo = controlador.registra(quadros: _quadros, lentos: _lentos);
    _quadrosTotal += _quadros;
    _lentosTotal += _lentos;
    _quadros = 0;
    _lentos = 0;
    if (novo != null) {
      aplica(novo);
      unawaited(_p.setString(_chave, novo.name));
      analise.qualidadeGrafica(novo.name, motivo: 'automatico');
    }
    if (++_janelas >= janelasPorRegistro) {
      _janelas = 0;
      analise.quadrosLentos(
        porcentagem: 100 * _lentosTotal / _quadrosTotal,
        aparelho: _aparelho,
      );
      _quadrosTotal = 0;
      _lentosTotal = 0;
    }
  }

  Future<void> _descobreAparelho() async {
    try {
      final info = DeviceInfoPlugin();
      if (kIsWeb) {
        _aparelho = 'web';
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        final a = await info.androidInfo;
        _aparelho = '${a.manufacturer} ${a.model}';
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        _aparelho = (await info.iosInfo).utsname.machine;
      }
    } catch (_) {}
  }
}
