import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/lagoa.dart';
import '../core/missoes.dart';

/// Progresso salvo no aparelho: última fase liberada, estrelas, missões,
/// vitórias seguidas, ferramentas, filhotes e novidades já mostradas.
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

  /// Vitórias seguidas guardadas na barra (0 a 3). Vencer com a barra cheia
  /// gasta o bônus: ela recomeça em 1, para o jogo não ficar fácil demais para
  /// quem ganha sempre.
  int get vitoriasSeguidas => _p.getInt('vitorias_seguidas') ?? 0;

  /// Derrotas seguidas nesta fase; decidem a semente do banco.
  int derrotasSeguidas(int fase) => _p.getInt('derrotas_$fase') ?? 0;

  Future<void> venceu(int fase, int qtd) async {
    final barra = vitoriasSeguidas >= 3 ? 1 : vitoriasSeguidas + 1;
    await _p.setInt('vitorias_seguidas', barra);
    await _p.remove('derrotas_$fase');
    if (qtd > estrelas(fase)) await _p.setInt('estrelas_$fase', qtd);
    if (fase >= liberada) await _p.setInt('liberada', fase + 1);
    notifyListeners();
  }

  /// Perder zera a barra e conta para a ajuda invisível da fase.
  Future<void> perdeu(int fase) async {
    await _p.setInt('vitorias_seguidas', 0);
    await _p.setInt('derrotas_$fase', derrotasSeguidas(fase) + 1);
    notifyListeners();
  }

  /// Saldo de cada ferramenta.
  int ferramenta(Ferramenta f) => _p.getInt('ferramenta_${f.name}') ?? 0;

  Future<void> somaFerramenta(Ferramenta f, [int n = 1]) async {
    await _p.setInt('ferramenta_${f.name}', ferramenta(f) + n);
    notifyListeners();
  }

  /// Gasta uma ferramenta; false se o saldo acabou.
  Future<bool> usaFerramenta(Ferramenta f) async {
    final saldo = ferramenta(f);
    if (saldo <= 0) return false;
    await _p.setInt('ferramenta_${f.name}', saldo - 1);
    notifyListeners();
    return true;
  }

  /// Filhotes resgatados na campanha, em todas as fases.
  int get filhotesTotal => _p.getInt('filhotes_total') ?? 0;

  Future<void> somaFilhotes(int n) async {
    if (n <= 0) return;
    await _p.setInt('filhotes_total', filhotesTotal + n);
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

  /// Pontos do Desafio do [dia], ou null se ele ainda não foi tentado.
  int? pontosDesafio(int dia) =>
      _p.getInt('desafio_dia') == dia ? _p.getInt('desafio_pontos') ?? 0 : null;

  /// O melhor Desafio do dia de todos os tempos.
  int get recordeDesafio => _p.getInt('desafio_recorde') ?? 0;

  /// Marca a tentativa do [dia] e guarda o melhor resultado dele.
  Future<void> registraDesafio(int dia, int pontos) async {
    final atual = pontosDesafio(dia) ?? 0;
    final melhor = pontos > atual ? pontos : atual;
    await _p.setInt('desafio_dia', dia);
    await _p.setInt('desafio_pontos', melhor);
    if (melhor > recordeDesafio) await _p.setInt('desafio_recorde', melhor);
  }

  bool jaViu(String novidade) => _p.getBool('viu_$novidade') ?? false;
  Future<void> marcaVisto(String novidade) => _p.setBool('viu_$novidade', true);

  /// Saldo de uma ferramenta pelo nome, para a loja e o passe.
  int ferramentaPorNome(String nome) => _p.getInt('ferramenta_$nome') ?? 0;

  Future<void> somaFerramentaPorNome(String nome, int n) async {
    await _p.setInt('ferramenta_$nome', ferramentaPorNome(nome) + n);
    notifyListeners();
  }
}
