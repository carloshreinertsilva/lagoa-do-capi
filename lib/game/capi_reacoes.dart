import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';

import 'capi_gestos.dart';
import 'capi_gestos_dados.dart';

/// As pinturas do Capi que as reações usam (`assets/capi/<nome>.webp`).
enum ImagemCapi { feliz, comemora, triste }

/// Tudo o que o Capi faz no canto da tela. A de [prioridade] maior (ou
/// igual) interrompe a outra; [segundos] zero = fica até recomeçar.
/// [parada] é a imagem com as animações desligadas; [gesto] é a folha animada,
/// usada quando já está carregada (senão vale [imagem] com o corpo mexendo).
enum ReacaoCapi {
  bocejo(0, 1.3),
  espreguica(0, 1.3, imagem: ImagemCapi.comemora, gesto: GestoCapi.espreguica),
  torcendo(1, 1.3, gesto: GestoCapi.torcendo),
  nervoso(1, 1.2, gesto: GestoCapi.nervoso),
  sorriso(2, 0.7),
  aceno(2, 0.9, imagem: ImagemCapi.comemora, gesto: GestoCapi.aceno),
  confuso(2, 0.9, gesto: GestoCapi.confuso),
  balanco(3, 1.0, parada: ImagemCapi.comemora, gesto: GestoCapi.aplaudir),
  espanto(4, 0.8, parada: ImagemCapi.comemora, gesto: GestoCapi.espanto),
  pulo(
    5,
    0.9,
    imagem: ImagemCapi.comemora,
    parada: ImagemCapi.comemora,
    gesto: GestoCapi.pulo,
  ),
  festa(
    6,
    1.3,
    imagem: ImagemCapi.comemora,
    parada: ImagemCapi.comemora,
    gesto: GestoCapi.festa,
  ),
  vitoria(
    9,
    0,
    imagem: ImagemCapi.comemora,
    parada: ImagemCapi.comemora,
    gesto: GestoCapi.vitoria,
  ),
  derrota(
    9,
    0,
    imagem: ImagemCapi.triste,
    parada: ImagemCapi.triste,
    gesto: GestoCapi.derrota,
  );

  const ReacaoCapi(
    this.prioridade,
    this.segundos, {
    this.imagem = ImagemCapi.feliz,
    this.parada = ImagemCapi.feliz,
    this.gesto,
  });
  final int prioridade;
  final double segundos;
  final ImagemCapi imagem, parada;
  final GestoCapi? gesto;

  bool get fim => segundos == 0;
}

/// O clima entre uma reação e outra: de tempos em tempos ele torce ou fica
/// nervoso. Nunca triste, e nunca aponta para a loja.
enum HumorCapi { calmo, torcendo, nervoso }

/// O corpo e os olhos num instante. Distâncias em frações da altura do Capi;
/// [olharX] e [olharY] de -1 a 1 (direita e baixo positivos).
class PoseCapi {
  const PoseCapi({
    this.imagem = ImagemCapi.feliz,
    this.dx = 0,
    this.dy = 0,
    this.giro = 0,
    this.sx = 1,
    this.sy = 1,
    this.palpebra = 0,
    this.sorrisoOlho = 0,
    this.iris = 1,
    this.olharX = 0,
    this.olharY = 0,
    this.gesto,
    this.quadro = 0,
  });

  final ImagemCapi imagem;
  final double dx, dy, giro, sx, sy;

  /// 0 = olho aberto, 1 = fechado. [sorrisoOlho] 1 fecha em arco (^ ^).
  final double palpebra, sorrisoOlho;

  /// Tamanho da íris: menor = olho arregalado.
  final double iris;
  final double olharX, olharY;

  /// Com um gesto, vale o quadro [quadro] da folha dele no lugar da [imagem].
  final GestoCapi? gesto;
  final int quadro;

  /// Daqui até [b]; a imagem e o quadro já são os de [b].
  PoseCapi ate(PoseCapi b, double k) {
    double m(double x, double y) => lerpDouble(x, y, k)!;
    return PoseCapi(
      imagem: b.imagem,
      dx: m(dx, b.dx),
      dy: m(dy, b.dy),
      giro: m(giro, b.giro),
      sx: m(sx, b.sx),
      sy: m(sy, b.sy),
      palpebra: m(palpebra, b.palpebra),
      sorrisoOlho: m(sorrisoOlho, b.sorrisoOlho),
      iris: m(iris, b.iris),
      olharX: m(olharX, b.olharX),
      olharY: m(olharY, b.olharY),
      gesto: b.gesto,
      quadro: b.quadro,
    );
  }
}

/// Decide o que o Capi faz: recebe o que aconteceu no jogo e o tempo que
/// passou, e devolve a [pose]. Não usa relógio nem Timer (quem desenha chama
/// [avanca]) e sorteia com um [Random] só dele, longe do motor.
class CapiReacoes extends ChangeNotifier {
  CapiReacoes({Random? sorteio}) : _rnd = sorteio ?? Random() {
    _zera();
  }

  /// Jogadas seguidas sem chegar mais perto da meta até ele torcer.
  static const semAvancoParaTorcer = 4;

  /// Com estas jogadas ou menos e a meta incompleta, fica nervoso.
  static const jogadasNervoso = 5;

  final Random _rnd;

  /// Desligado, só a imagem muda (opção de reduzir animações).
  bool animado = true;

  /// Diz se a folha de um gesto já pode ser desenhada. Nulo = nenhuma.
  bool Function(GestoCapi)? gestoPronto;

  ReacaoCapi? get atual => _atual;
  HumorCapi get humor => _humor;
  bool get dedoNaTela => _dedo;

  ReacaoCapi? _atual;
  HumorCapi _humor = HumorCapi.calmo;
  final _ultimaVariacao = <ReacaoCapi, int>{};
  bool _simplesAcenou = false;
  int _variacao = 0, _semAvanco = 0;
  int? _faltava;
  double _t = 0, _tempo = 0;

  /// A reação de agora usa a folha? Decidido quando ela começa, para não
  /// trocar de desenho no meio.
  bool _comGesto = false;

  // Para adivinhar os próximos gestos.
  int _ultimoCombo = 0, _restantes = 99;
  double _comboAte = 0;

  // Olhar: para onde vai, onde está e até quando cada alvo vale.
  bool _dedo = false;
  double _dedoX = 0, _dedoY = 0, _dedoAte = 0;
  double _jogadaX = 0, _jogadaY = 0, _jogadaAte = 0;
  (double, double)? _dica;
  double _dicaAte = 0;
  double _olharX = 0, _olharY = 0;

  double _piscaEm = 3, _pisca = -1;
  bool _piscaDuas = false;
  double _humorEm = 0, _ocioEm = 5, _parado = 0;
  bool _dicaDaVez = false;

  PoseCapi _de = const PoseCapi();
  double _mistura = 1, _durMistura = _misturaCurta;
  static const _misturaCurta = 0.12;

  double _sorte(double a, double b) => a + _rnd.nextDouble() * (b - a);

  void _zera() {
    _atual = null;
    _comGesto = false;
    _ultimoCombo = 0;
    _restantes = 99;
    _comboAte = 0;
    _humor = HumorCapi.calmo;
    _semAvanco = 0;
    _faltava = null;
    _dedo = false;
    _dedoAte = _jogadaAte = _dicaAte = 0;
    _dica = null;
    _pisca = -1;
    _piscaDuas = false;
    _mistura = 1;
    _tempo = _t = 0;
    _piscaEm = _sorte(1.8, 4);
    _descansa();
  }

  /// Volta ao começo (partida nova ou jogadas extras). Os olhos voltam ao
  /// centro com suavidade.
  void recomeca() {
    _zera();
    notifyListeners();
  }

  /// O jogador fez algo: o bocejo espera de novo.
  void _descansa() {
    _parado = 0;
    _ocioEm = _sorte(4.5, 6);
  }

  // -------------------------------------------------------------------------
  // O que acontece no jogo
  // -------------------------------------------------------------------------

  /// O dedo está na lagoa, nesta direção.
  void dedo(double x, double y) {
    _dedo = true;
    _dedoX = x.clamp(-1.0, 1.0);
    _dedoY = y.clamp(-1.0, 1.0);
    _dica = null;
    _dicaAte = 0;
    _descansa();
    // Com o jogador agindo, bocejo e nervosismo saem da frente.
    if ((_atual?.prioridade ?? 9) <= 1) _troca(null);
  }

  /// Soltou: o olhar fica mais um instante e volta ao centro.
  void soltou() {
    if (!_dedo) return;
    _dedo = false;
    _dedoAte = _tempo + 0.45;
  }

  /// Algo estourou nesta direção: olha para lá, mesmo com o dedo na tela.
  void estouro(double x, double y) {
    _jogadaX = x.clamp(-1.0, 1.0);
    _jogadaY = y.clamp(-1.0, 1.0);
    _jogadaAte = _tempo + 0.8;
    _descansa();
  }

  /// A dica apareceu nesta direção; volta a olhar para ela de vez em quando.
  void dica(double x, double y) {
    _dica = (x.clamp(-1.0, 1.0), y.clamp(-1.0, 1.0));
    _dicaAte = _tempo + 2.4;
    _dicaDaVez = false;
  }

  /// Juntou só um trio, sem combo nem especial.
  void trioSimples() {
    final acena = !_simplesAcenou && _rnd.nextInt(3) == 0;
    _simplesAcenou = acena;
    reage(acena ? ReacaoCapi.aceno : ReacaoCapi.sorriso);
  }

  void combo(int nivel) {
    if (nivel < 2) return;
    _ultimoCombo = nivel;
    _comboAte = _tempo + 3;
    reage(switch (nivel) {
      2 => ReacaoCapi.balanco,
      3 => ReacaoCapi.pulo,
      _ => ReacaoCapi.festa,
    });
  }

  /// Peça especial criada ou usada, ou filhote salvo.
  void surpresa() => reage(ReacaoCapi.espanto);

  /// A troca não junta nada.
  void trocaInvalida() => reage(ReacaoCapi.confuso);

  /// Uma jogada terminou. [falta] é quanto falta para a meta (0 = cumprida);
  /// nulo quando a partida não tem meta.
  void fimDaJogada({required int restantes, required int? falta}) {
    _restantes = restantes;
    if (falta == null || falta <= 0) {
      _semAvanco = 0;
      _faltava = falta;
      _muda(HumorCapi.calmo);
      return;
    }
    final antes = _faltava;
    _semAvanco = antes == null || falta < antes ? 0 : _semAvanco + 1;
    _faltava = falta;
    _muda(
      restantes <= jogadasNervoso
          ? HumorCapi.nervoso
          : _semAvanco >= semAvancoParaTorcer
          ? HumorCapi.torcendo
          : HumorCapi.calmo,
    );
  }

  /// O ponto de partida da meta, para contar as jogadas sem avanço.
  void metaInicial(int? falta) => _faltava = falta;

  void _muda(HumorCapi h) {
    _humor = h;
    _humorEm = 0.35;
  }

  void terminou({required bool venceu}) =>
      reage(venceu ? ReacaoCapi.vitoria : ReacaoCapi.derrota);

  /// Começa [r], se nada mais importante estiver acontecendo.
  void reage(ReacaoCapi r) {
    final a = _atual;
    if (a != null && (a.prioridade > r.prioridade || (a.fim && a == r))) {
      return;
    }
    if (r.prioridade > 1) _descansa();
    // Nunca a mesma variação duas vezes seguidas.
    final ultima = _ultimaVariacao[r];
    _variacao = ultima == null ? _rnd.nextInt(2) : 1 - ultima;
    _ultimaVariacao[r] = _variacao;
    _troca(r);
  }

  void _troca(ReacaoCapi? r) {
    _parteDaqui(_misturaCurta);
    _atual = r;
    _comGesto = _temFolha(r);
    _t = 0;
    notifyListeners();
  }

  bool _temFolha(ReacaoCapi? r) {
    final g = r?.gesto;
    return animado && g != null && (gestoPronto?.call(g) ?? false);
  }

  /// O que está na tela vira o ponto de partida da próxima pose.
  void _parteDaqui(double segundos) {
    _de = pose;
    _mistura = 0;
    _durMistura = segundos;
  }

  /// O desenho que está saindo e quanto dele ainda aparece (1 a 0). Só
  /// quando há gesto num dos lados; entre pinturas a troca é seca.
  (PoseCapi, double)? get saindo =>
      !animado || _mistura >= 1 || (_de.gesto == null && !_comGesto)
      ? null
      : (_de, 1 - _mistura);

  /// Os gestos que podem ser precisos logo, do mais ao menos urgente. Quem
  /// desenha deixa abertas as folhas do começo da lista.
  List<GestoCapi> get provaveis {
    if (!animado) return const [];
    final falta = _faltava;
    return {
      ?_atual?.gesto,
      if (_mistura < 1) ?_de.gesto,
      if (_atual?.fim != true) ...[
        if (_tempo < _comboAte)
          _ultimoCombo == 2 ? GestoCapi.pulo : GestoCapi.festa,
        if (falta != null && falta <= 2) GestoCapi.vitoria,
        if (_restantes <= 2)
          falta != null && falta > 0 ? GestoCapi.derrota : GestoCapi.vitoria,
        // Uma jogada antes de o nervosismo começar.
        if (_restantes <= jogadasNervoso + 1 && falta != null && falta > 0)
          GestoCapi.nervoso
        else if (_semAvanco >= semAvancoParaTorcer - 2)
          GestoCapi.torcendo,
        GestoCapi.aplaudir,
        GestoCapi.espanto,
        if (_parado > 1.5) GestoCapi.espreguica,
        GestoCapi.confuso,
        GestoCapi.aceno,
        GestoCapi.pulo,
      ],
    }.toList();
  }

  // -------------------------------------------------------------------------
  // Tempo
  // -------------------------------------------------------------------------

  void avanca(double dt) {
    if (dt <= 0) return;
    _tempo += dt;
    _t += dt;
    if (_mistura < 1) _mistura = min(1, _mistura + dt / _durMistura);
    final a = _atual;
    if (a != null && !a.fim && _t >= a.segundos) _troca(null);
    if (a == ReacaoCapi.derrota && _comGesto) {
      // Os ombros caíram: a pintura triste, com as lágrimas, fica no lugar.
      if (_t >= folhasDosGestos[GestoCapi.derrota]!.segundos) {
        _parteDaqui(0.3);
        _comGesto = false;
      }
    } else if (a == ReacaoCapi.vitoria && !_comGesto && _temFolha(a)) {
      // A folha chegou depois: a dança começa agora.
      _parteDaqui(_misturaCurta);
      _comGesto = true;
      _t = 0;
    }
    if (animado) {
      _quieto(dt);
      _segueOlhar(dt);
      _piscar(dt);
    }
    notifyListeners();
  }

  /// Sem reação em andamento: humor, bocejo e olhadas para a dica.
  void _quieto(double dt) {
    if (_atual != null || _dedo) return;
    if (_humor != HumorCapi.calmo) {
      _humorEm -= dt;
      if (_humorEm <= 0) {
        _humorEm = _sorte(3, 5.5);
        reage(
          _humor == HumorCapi.nervoso
              ? ReacaoCapi.nervoso
              : ReacaoCapi.torcendo,
        );
        return;
      }
    }
    if (_tempo < _dicaAte) return;
    _parado += dt;
    if (_parado < _ocioEm) return;
    _parado = 0;
    _ocioEm = _sorte(6, 11);
    if (_dica != null && _dicaDaVez) {
      _dicaDaVez = false;
      _dicaAte = _tempo + 1.6;
      return;
    }
    _dicaDaVez = true;
    if (_humor == HumorCapi.nervoso) return;
    reage(_rnd.nextBool() ? ReacaoCapi.bocejo : ReacaoCapi.espreguica);
  }

  void _segueOlhar(double dt) {
    final (x, y, rapido) = _alvo();
    final k = 1 - exp(-dt * (rapido ? 16 : 6));
    _olharX += (x - _olharX) * k;
    _olharY += (y - _olharY) * k;
    // Chegou: zero de verdade, para o desenho dispensar as camadas do olho.
    if (x == 0 && _olharX.abs() < 0.004) _olharX = 0;
    if (y == 0 && _olharY.abs() < 0.004) _olharY = 0;
  }

  (double, double, bool) _alvo() {
    final p = _atual == null || _atual!.fim ? 0.0 : _t / _atual!.segundos;
    switch (_atual) {
      case ReacaoCapi.nervoso when p < 0.7:
        // O contador de jogadas fica no alto, à esquerda.
        return (-0.15, -1, true);
      case ReacaoCapi.torcendo when p < 0.8:
        return (_variacao == 0 ? 0.7 : -0.5, -0.8, false);
      case ReacaoCapi.confuso when p < 0.8:
        final lado = p < 0.4 ? 1.0 : -1.0;
        return (_variacao == 0 ? lado : -lado, -0.15, true);
      case ReacaoCapi.bocejo ||
          ReacaoCapi.espreguica ||
          ReacaoCapi.vitoria ||
          ReacaoCapi.derrota:
        return (0, 0, false);
      default:
    }
    if (_tempo < _jogadaAte) return (_jogadaX, _jogadaY, true);
    if (_dedo || _tempo < _dedoAte) return (_dedoX, _dedoY, true);
    if (_dica case (final x, final y) when _tempo < _dicaAte) {
      return (x, y, false);
    }
    return (0, 0, false);
  }

  static const _durPisca = 0.17;

  void _piscar(double dt) {
    if (_pisca >= 0) {
      _pisca += dt / _durPisca;
      if (_pisca < 1) return;
      _pisca = -1;
      _piscaEm = _piscaDuas ? 0.09 : _sorte(2, 6.5);
      _piscaDuas = false;
      return;
    }
    _piscaEm -= dt;
    if (_piscaEm > 0) return;
    _pisca = 0;
    _piscaDuas = _rnd.nextInt(6) == 0;
  }

  // -------------------------------------------------------------------------
  // Pose
  // -------------------------------------------------------------------------

  PoseCapi get pose {
    final a = _atual;
    if (!animado) {
      return PoseCapi(imagem: a?.parada ?? ImagemCapi.feliz);
    }
    var p = _comGesto ? _comFolha(a!) : _gesto(a);
    if (_mistura < 1) p = _de.ate(p, _mistura);
    return PoseCapi(
      imagem: p.imagem,
      dx: p.dx,
      dy: p.dy,
      giro: p.giro,
      sx: p.sx,
      sy: p.sy,
      palpebra: _pisca < 0 ? p.palpebra : max(p.palpebra, sin(_pisca * pi)),
      sorrisoOlho: p.sorrisoOlho,
      iris: p.iris,
      olharX: _olharX,
      olharY: _olharY,
      gesto: p.gesto,
      quadro: p.quadro,
    );
  }

  /// O corpo já se mexe na folha: aqui ficam só o salto, o esticar e amassar
  /// e a tremidinha, que pedem mais que os 14 quadros por segundo dela.
  PoseCapi _comFolha(ReacaoCapi a) {
    final g = a.gesto!;
    final f = folhasDosGestos[g]!;
    final volta = _t / (a.fim ? f.segundos : a.segundos);
    final p = volta.clamp(0.0, 1.0);
    final q = a == ReacaoCapi.vitoria ? volta % 1 : p;
    final quadro = min(f.quadros - 1, (q * f.quadros).floor());
    PoseCapi corpo({
      double dx = 0,
      double dy = 0,
      double sx = 1,
      double sy = 1,
    }) => PoseCapi(
      imagem: a.imagem,
      gesto: g,
      quadro: quadro,
      dx: dx,
      dy: dy,
      sx: sx,
      sy: sy,
    );
    switch (a) {
      case ReacaoCapi.pulo:
        final (alto, amassa) = _salto(p, 0.2, 0.8);
        return corpo(
          dy: -0.2 * alto,
          sx: 1 - 0.03 * alto + 0.06 * amassa,
          sy: 1 + 0.03 * alto - 0.07 * amassa,
        );
      case ReacaoCapi.festa:
        // Dança com os pés no chão e termina num salto.
        final (alto, amassa) = _salto(p, 0.66, 0.9);
        return corpo(
          dy: -0.13 * alto,
          sx: 1 + 0.05 * amassa,
          sy: 1 - 0.06 * amassa,
        );
      case ReacaoCapi.vitoria:
        // Dois saltinhos por volta, um para cada lado.
        final alto = sin(volta * 2 * pi).abs();
        return corpo(
          dy: -0.07 * alto,
          sx: 1 - 0.02 * alto,
          sy: 1 + 0.02 * alto,
        );
      case ReacaoCapi.espanto:
        final m = p < 0.2 ? p / 0.2 : exp(-5 * (p - 0.2)) * cos((p - 0.2) * 9);
        return corpo(sx: 1 - 0.05 * m, sy: 1 + 0.07 * m);
      case ReacaoCapi.nervoso:
        return corpo(dx: 0.006 * sin(_t * 55) * _plato(p));
      case ReacaoCapi.espreguica:
        final s = _plato(p, 0.4, 0.35);
        return corpo(sx: 1 - 0.02 * s, sy: 1 + 0.04 * s);
      default:
        return corpo();
    }
  }

  /// Sobe em [entra], fica em 1 e desce em [sai] (frações da duração).
  static double _plato(double p, [double entra = 0.2, double sai = 0.25]) {
    final k = min(p / entra, (1 - p) / sai).clamp(0.0, 1.0);
    return k * k * (3 - 2 * k);
  }

  /// Um salto entre [de] e [ate]: a altura (0 a 1) e a amassada na saída e
  /// na chegada.
  static (double, double) _salto(double p, double de, double ate) {
    final k = (p - de) / (ate - de);
    double perto(double x) => max(0, 1 - x.abs() / 0.22);
    return (k <= 0 || k >= 1 ? 0 : sin(k * pi), max(perto(k), perto(k - 1)));
  }

  PoseCapi _gesto(ReacaoCapi? a) {
    final p = a == null || a.fim ? 0.0 : (_t / a.segundos).clamp(0.0, 1.0);
    final v = _variacao == 0 ? 1.0 : -1.0;
    final e = _plato(p);
    switch (a) {
      case null:
        return const PoseCapi();
      case ReacaoCapi.sorriso:
        final s = sin(p * pi);
        return PoseCapi(
          dy: -0.035 * s,
          giro: v * 0.04 * s,
          sx: 1 + 0.02 * s,
          sy: 1 + 0.02 * s,
          palpebra: _plato(p, 0.18, 0.2),
          sorrisoOlho: 1,
        );
      case ReacaoCapi.aceno:
        return PoseCapi(
          imagem: a.imagem,
          giro: 0.08 * sin(p * 4 * pi) * e * v,
          dy: -0.02 * e,
        );
      case ReacaoCapi.confuso:
        return PoseCapi(
          giro: v * 0.14 * e,
          dx: 0.02 * sin(p * 10 * pi) * (1 - p) * (1 - p),
        );
      case ReacaoCapi.balanco:
        return PoseCapi(
          giro: v * 0.12 * sin(p * 4 * pi) * e,
          dy: -0.05 * sin(p * 4 * pi).abs() * e,
          palpebra: _variacao == 0 ? _plato(p, 0.12, 0.15) : 0,
          sorrisoOlho: 1,
        );
      case ReacaoCapi.espanto:
        // Estica rápido e assenta com mola.
        final m = p < 0.15 ? p / 0.15 : exp(-3.2 * (p - 0.15));
        final mola = m * (p < 0.15 ? 1 : cos((p - 0.15) * 9));
        return PoseCapi(
          dy: -0.05 * max(0, mola),
          giro: v * 0.03 * mola,
          sx: 1 - 0.09 * mola,
          sy: 1 + 0.14 * mola,
          iris: 1 - 0.2 * _plato(p, 0.12, 0.3),
        );
      case ReacaoCapi.pulo:
        final (alto, amassa) = _salto(p, 0.16, 0.8);
        return PoseCapi(
          imagem: a.imagem,
          dy: -0.2 * alto,
          giro: v * 0.09 * alto,
          sx: 1 + 0.07 * amassa,
          sy: 1 - 0.08 * amassa,
        );
      case ReacaoCapi.festa:
        final (a1, m1) = _salto(p, 0.1, 0.48);
        final (a2, m2) = _salto(p, 0.52, 0.92);
        final m = max(m1, m2);
        return PoseCapi(
          imagem: a.imagem,
          dy: -0.2 * a1 - 0.24 * a2,
          giro: v * (0.11 * a1 - 0.11 * a2),
          sx: 1 + 0.08 * m,
          sy: 1 - 0.09 * m,
          palpebra: _plato(((p - 0.45) / 0.5).clamp(0, 1), 0.2, 0.2),
          sorrisoOlho: 1,
        );
      case ReacaoCapi.torcendo:
        // Pensa inclinado, ou torce com pulinhos.
        return _variacao == 0
            ? PoseCapi(giro: 0.08 * e)
            : PoseCapi(giro: -0.04 * e, dy: -0.03 * sin(p * 4 * pi).abs() * e);
      case ReacaoCapi.nervoso:
        return PoseCapi(
          dx: 0.008 * sin(_t * 55) * e,
          giro: 0.012 * sin(_t * 47) * e,
          sx: 1 - 0.03 * e,
          sy: 1 - 0.03 * e,
          iris: 1 - 0.14 * e,
        );
      case ReacaoCapi.bocejo:
        final s = _plato(p, 0.4, 0.3);
        return PoseCapi(
          giro: -v * 0.05 * s,
          sx: 1 - 0.03 * s,
          sy: 1 + 0.06 * s,
          palpebra: _plato(p, 0.3, 0.3),
        );
      case ReacaoCapi.espreguica:
        final s = _plato(p, 0.35, 0.3);
        return PoseCapi(
          imagem: a.imagem,
          giro: v * 0.07 * sin(p * 2 * pi),
          sx: 1 - 0.05 * s,
          sy: 1 + 0.08 * s,
          palpebra: _plato(p, 0.2, 0.25),
          sorrisoOlho: 1,
        );
      case ReacaoCapi.vitoria:
        // Três pulos e depois um balanço feliz, sem parar.
        final k = _t / 0.6;
        final pulando = k < 3;
        final alto = pulando ? sin((k % 1) * pi) : 0.0;
        return PoseCapi(
          imagem: a.imagem,
          dy: -0.17 * alto,
          giro: pulando
              ? 0.08 * alto * (k.floor().isEven ? v : -v)
              : 0.05 * sin((_t - 1.8) * 3.2),
          sorrisoOlho: 1,
        );
      case ReacaoCapi.derrota:
        final k = min(1.0, _t / 0.5);
        return PoseCapi(imagem: a.imagem, sx: 1 + 0.015 * k, sy: 1 - 0.025 * k);
    }
  }
}
