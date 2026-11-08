import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Progresso salvo no aparelho: última fase liberada, estrelas e novidades
/// já mostradas.
class Progresso extends ChangeNotifier {
  Progresso(this._p);

  static Future<Progresso> carrega() async =>
      Progresso(await SharedPreferences.getInstance());

  final SharedPreferences _p;

  int get liberada => _p.getInt('liberada') ?? 1;
  int estrelas(int fase) => _p.getInt('estrelas_$fase') ?? 0;

  int get totalEstrelas {
    var t = 0;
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

  bool jaViu(String novidade) => _p.getBool('viu_$novidade') ?? false;
  Future<void> marcaVisto(String novidade) => _p.setBool('viu_$novidade', true);
}
