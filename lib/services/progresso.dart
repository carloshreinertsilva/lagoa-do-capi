import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/missoes.dart';

/// Progresso salvo no aparelho: última fase liberada, estrelas, missões e
/// novidades já mostradas.
class Progresso extends ChangeNotifier {
  Progresso(this._p);

  static Future<Progresso> carrega() async =>
      Progresso(await SharedPreferences.getInstance());

  final SharedPreferences _p;

  int get liberada => _p.getInt('liberada') ?? 1;
  int estrelas(int fase) => _p.getInt('estrelas_$fase') ?? 0;

  int get totalEstrelas {
    var t = _p.getInt('estrelas_bonus') ?? 0;
    for (var i = 1; i < liberada + 1; i++) {
      t += estrelas(i);
    }
    return t;
  }

  Future<void> venceu(int fase, int qtd) async {
    if (qtd > estrelas(fase)) await _p.setInt('estrelas_$fase', qtd);
    if (fase >= liberada) await _p.setInt('liberada', fase + 1);
    notifyListeners();
  }

  /// As missões aparecem depois das primeiras fases.
  bool get missoesLiberadas => liberada >= 4;

  EstadoMissoes? _missoes;

  EstadoMissoes _carregaMissoes() {
    final j = _p.getString('missoes');
    return j == null
        ? EstadoMissoes()
        : EstadoMissoes.deJson(jsonDecode(j) as Map<String, dynamic>);
  }

  /// As missões de hoje, trocadas quando o dia vira.
  EstadoMissoes missoes({DateTime? agora}) {
    final e = _missoes ??= _carregaMissoes();
    e.garanteDia(indiceDia(agora ?? DateTime.now()), liberada);
    return e;
  }

  /// Conta um evento nas missões. Null enquanto elas não estão liberadas.
  ResumoMissoes? registra(EventoJogada evento, {DateTime? agora}) {
    if (!missoesLiberadas) return null;
    final e = missoes(agora: agora);
    final r = e.aplica(evento, e.dia);
    if (r.estrelas > 0) {
      _p.setInt(
        'estrelas_bonus',
        (_p.getInt('estrelas_bonus') ?? 0) + r.estrelas,
      );
    }
    _p.setString('missoes', jsonEncode(e.paraJson()));
    if (r.novas > 0) notifyListeners();
    return r;
  }

  /// Filhotes resgatados em todas as partidas.
  int get filhotesTotal => _p.getInt('filhotes_total') ?? 0;

  bool jaViu(String novidade) => _p.getBool('viu_$novidade') ?? false;
  Future<void> marcaVisto(String novidade) => _p.setBool('viu_$novidade', true);

  /// Saldo de uma ferramenta pelo nome, para a loja e o passe.
  int ferramentaPorNome(String nome) => _p.getInt('ferramenta_$nome') ?? 0;

  Future<void> somaFerramentaPorNome(String nome, int n) async {
    await _p.setInt('ferramenta_$nome', ferramentaPorNome(nome) + n);
    notifyListeners();
  }
}
