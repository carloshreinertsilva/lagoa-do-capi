import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/idioma.dart';
import 'progresso.dart';

/// Como um chapéu é ganho. [passe] e [pacote] são exclusivos: só a entrega da
/// loja libera, nenhum marco de jogo.
enum TipoMarco { fase, estrelas, filhotes, passe, pacote }

/// Um chapéu e o caminho até ele. Não há sorteio: o prêmio e o caminho ficam
/// sempre à vista.
class Chapeu {
  const Chapeu(
    this.id,
    this.nomePt,
    this.tipo,
    this.alvo, {
    required this.largura,
    required this.dy,
    required this.aspecto,
    this.dx = 0,
  });

  final String id;
  final String nomePt;
  final TipoMarco tipo;
  final int alvo;

  /// Largura em distâncias entre os olhos do Capi.
  final double largura;

  /// Posição da base do chapéu, em distâncias entre os olhos, a partir do
  /// ponto médio deles.
  final double dx;
  final double dy;

  /// Largura dividida pela altura da imagem.
  final double aspecto;

  String get nome => tr(nomePt);
  String get asset => 'assets/capi/itens/$id.webp';

  String get marco => switch (tipo) {
    TipoMarco.fase => tr('Vença a fase {n}', {'n': alvo}),
    TipoMarco.estrelas => tr('Junte {n} estrelas', {'n': alvo}),
    TipoMarco.filhotes => tr('Resgate {n} filhotes', {'n': alvo}),
    TipoMarco.passe => tr('Passe do Capi'),
    TipoMarco.pacote => tr('Pacote Inicial'),
  };
}

/// O que o jogador ganhou: bichos na pilha e chapéus.
class Colecao extends ChangeNotifier {
  Colecao(this.progresso, this._p);

  final Progresso progresso;
  final SharedPreferences _p;

  static const _chaveChapeu = 'chapeu_usado';
  static const filhotesPorBicho = 3;

  static const bichos = [
    'tucano',
    'tatu',
    'jabuti',
    'sapinho',
    'arara',
    'lontra',
    'boto',
    'onca',
  ];

  static const chapeus = [
    Chapeu(
      'straw',
      'Chapéu de Palha',
      TipoMarco.fase,
      5,
      largura: 2.15,
      dy: -0.14,
      aspecto: 512 / 289,
    ),
    Chapeu(
      'helmet',
      'Capacete de Obra',
      TipoMarco.estrelas,
      15,
      largura: 1.78,
      dy: -0.17,
      aspecto: 512 / 381,
    ),
    Chapeu(
      'touca',
      'Touca de Inverno',
      TipoMarco.filhotes,
      9,
      largura: 1.62,
      dy: -0.10,
      aspecto: 487 / 512,
    ),
    Chapeu(
      'party',
      'Chapéu de Festa',
      TipoMarco.fase,
      15,
      largura: 0.78,
      dx: 0.22,
      dy: -0.46,
      aspecto: 387 / 512,
    ),
    Chapeu(
      'junino',
      'Chapéu Caipira',
      TipoMarco.estrelas,
      60,
      largura: 2.2,
      dy: -0.14,
      aspecto: 512 / 347,
    ),
    Chapeu(
      'chef',
      'Chapéu de Chef',
      TipoMarco.filhotes,
      30,
      largura: 1.42,
      dy: -0.30,
      aspecto: 512 / 457,
    ),
    Chapeu(
      'pirate',
      'Tricórnio Pirata',
      TipoMarco.passe,
      0,
      largura: 1.95,
      dy: -0.20,
      aspecto: 512 / 269,
    ),
    Chapeu(
      'wizard',
      'Chapéu de Mago',
      TipoMarco.passe,
      0,
      largura: 1.95,
      dy: -0.20,
      aspecto: 512 / 406,
    ),
    Chapeu(
      'vip',
      'Cartola',
      TipoMarco.passe,
      0,
      largura: 1.35,
      dy: -0.36,
      aspecto: 512 / 409,
    ),
    Chapeu(
      'fundador',
      'Capacete Dourado',
      TipoMarco.pacote,
      0,
      largura: 1.78,
      dy: -0.17,
      aspecto: 512 / 429,
    ),
  ];

  static String nomeBicho(String id) => switch (id) {
    'tucano' => tr('Tucano'),
    'tatu' => tr('Tatu'),
    'jabuti' => tr('Jabuti'),
    'sapinho' => tr('Sapinho'),
    'arara' => tr('Arara'),
    'lontra' => tr('Lontra'),
    'boto' => tr('Boto'),
    'onca' => tr('Onça'),
    _ => id,
  };

  int get bichosGanhos =>
      min(bichos.length, progresso.filhotesTotal ~/ filhotesPorBicho);

  /// O próximo bicho a entrar na pilha, ou null quando estão todos nela.
  String? get proximoBicho =>
      bichosGanhos < bichos.length ? bichos[bichosGanhos] : null;

  int get filhotesParaProximo =>
      filhotesPorBicho - progresso.filhotesTotal % filhotesPorBicho;

  /// Quantos filhotes no total liberam o bicho de índice [i].
  static int filhotesDoBicho(int i) => (i + 1) * filhotesPorBicho;

  bool liberado(Chapeu c) => switch (c.tipo) {
    TipoMarco.fase => progresso.liberada > c.alvo,
    TipoMarco.estrelas => progresso.totalEstrelas >= c.alvo,
    TipoMarco.filhotes => progresso.filhotesTotal >= c.alvo,
    // Liberados pela entrega, em ColecaoLoja.
    TipoMarco.passe || TipoMarco.pacote => false,
  };

  /// O chapéu em uso. Null quando o Capi está sem chapéu.
  Chapeu? get chapeuUsado {
    final id = _p.getString(_chaveChapeu);
    for (final c in chapeus) {
      if (c.id == id) return liberado(c) ? c : null;
    }
    return null;
  }

  Future<void> usa(Chapeu? c) async {
    if (c != null && !liberado(c)) return;
    if (c == null) {
      await _p.remove(_chaveChapeu);
    } else {
      await _p.setString(_chaveChapeu, c.id);
    }
    notifyListeners();
  }
}
