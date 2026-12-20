import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/progresso.dart';

/// As ferramentas vendidas. Os nomes são os de `Ferramenta` em
/// `lib/core/lagoa.dart`: o saldo fica na mesma chave do jogo.
enum FerramentaLoja { martelo, pa, redemoinho }

/// O que o jogador comprou e gastou, salvo no aparelho: saldo de estrelas,
/// compras já entregues, chapéus, usos de +5 jogadas e estado do passe.
///
/// As estrelas ganhas jogando continuam em [Progresso.totalEstrelas], sem
/// nunca diminuir, porque os marcos dos chapéus dependem delas. O saldo soma
/// as ganhas e as de fora (compradas ou do passe) e desconta o que foi gasto.
class Carteira extends ChangeNotifier {
  Carteira(this.progresso, this._p);

  final Progresso progresso;
  final SharedPreferences _p;

  /// A mesma chave de `Colecao`: comprar um chapéu já o coloca no Capi.
  static const _chaveChapeuUsado = 'chapeu_usado';

  // Saldo de estrelas.

  int get estrelasExtras => _p.getInt('estrelas_extras') ?? 0;
  int get estrelasGastas => _p.getInt('estrelas_gastas') ?? 0;

  int get saldo {
    final s = progresso.totalEstrelas + estrelasExtras - estrelasGastas;
    return s < 0 ? 0 : s;
  }

  /// Estrelas compradas ou ganhas no passe. Não contam para marcos de chapéu
  /// nem para pontos do passe.
  Future<void> somaEstrelas(int n) async {
    await _p.setInt('estrelas_extras', estrelasExtras + n);
    notifyListeners();
  }

  /// Desconta [n] estrelas; false se o saldo não dá.
  Future<bool> gastaEstrelas(int n) async {
    if (saldo < n) return false;
    await _p.setInt('estrelas_gastas', estrelasGastas + n);
    notifyListeners();
    return true;
  }

  // Compras.

  List<String> get _entregues =>
      _p.getStringList('compras_entregues') ?? const [];

  bool compraEntregue(String id) => _entregues.contains(id);

  Future<void> marcaCompraEntregue(String id) async {
    if (compraEntregue(id)) return;
    await _p.setStringList('compras_entregues', [..._entregues, id]);
  }

  List<String> get _produtos =>
      _p.getStringList('produtos_comprados') ?? const [];

  bool possui(String produto) => _produtos.contains(produto);

  Future<void> marcaPossui(String produto) async {
    if (possui(produto)) return;
    await _p.setStringList('produtos_comprados', [..._produtos, produto]);
    notifyListeners();
  }

  bool get semAnuncios => _p.getBool('sem_anuncios') ?? false;

  Future<void> removeAnuncios() async {
    await _p.setBool('sem_anuncios', true);
    notifyListeners();
  }

  // Chapéus ganhos fora dos marcos.

  List<String> get chapeus => _p.getStringList('chapeus_loja') ?? const [];

  bool temChapeu(String id) => chapeus.contains(id);

  /// Guarda o chapéu. Com [vestir], ele vai para o Capi na hora; um chapéu
  /// que o jogador já tinha não troca o que ele está usando.
  Future<void> ganhaChapeu(String id, {bool vestir = false}) async {
    if (temChapeu(id)) return;
    await _p.setStringList('chapeus_loja', [...chapeus, id]);
    if (vestir) await _p.setString(_chaveChapeuUsado, id);
    notifyListeners();
  }

  // Usos de +5 jogadas e ferramentas.

  int get continuacoes => _p.getInt('continuacoes') ?? 0;

  Future<void> somaContinuacoes(int n) async {
    await _p.setInt('continuacoes', continuacoes + n);
    notifyListeners();
  }

  /// Gasta um uso; false se não há nenhum.
  Future<bool> usaContinuacao() async {
    if (continuacoes <= 0) return false;
    await _p.setInt('continuacoes', continuacoes - 1);
    notifyListeners();
    return true;
  }

  int ferramenta(FerramentaLoja f) => progresso.ferramentaPorNome(f.name);

  Future<void> somaFerramenta(FerramentaLoja f, int n) async {
    await progresso.somaFerramentaPorNome(f.name, n);
    notifyListeners();
  }

  // Datas.

  DateTime? _data(String chave) {
    final ms = _p.getInt(chave);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  DateTime? get primeiraAbertura => _data('primeira_abertura');

  Future<void> registraPrimeiraAbertura([DateTime? agora]) async {
    if (primeiraAbertura != null) return;
    await _p.setInt(
      'primeira_abertura',
      (agora ?? DateTime.now()).millisecondsSinceEpoch,
    );
  }

  DateTime? get ultimoTelaCheia => _data('ultimo_tela_cheia');

  Future<void> marcaTelaCheia(DateTime quando) =>
      _p.setInt('ultimo_tela_cheia', quando.millisecondsSinceEpoch);

  // Passe do Capi.

  /// Estrelas ganhas jogando desde que a temporada foi vista pela primeira
  /// vez. A primeira leitura guarda o ponto de partida.
  int pontosDoPasse(int temporada) {
    final chave = 'passe_base_$temporada';
    final base = _p.getInt(chave);
    final total = progresso.totalEstrelas;
    if (base == null) {
      _p.setInt(chave, total);
      return 0;
    }
    return total - base;
  }

  bool passePremium(int temporada) =>
      _p.getBool('passe_premium_$temporada') ?? false;

  Future<void> ativaPassePremium(int temporada) async {
    await _p.setBool('passe_premium_$temporada', true);
    notifyListeners();
  }

  String _chavePegou(int temporada, int nivel, bool premium) =>
      'passe_pegou_${temporada}_${premium ? 'p' : 'g'}_$nivel';

  bool passePegou(int temporada, int nivel, {required bool premium}) =>
      _p.getBool(_chavePegou(temporada, nivel, premium)) ?? false;

  Future<void> marcaPassePegou(
    int temporada,
    int nivel, {
    required bool premium,
  }) async {
    await _p.setBool(_chavePegou(temporada, nivel, premium), true);
    notifyListeners();
  }
}
