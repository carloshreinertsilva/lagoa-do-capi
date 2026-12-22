import 'dart:async' show Completer;
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../core/fases.dart';
import '../core/lagoa.dart';
import '../core/rng.dart';
import '../core/robo.dart';
import '../l10n/idioma.dart';
import '../services/sons.dart';
import '../ui/kit.dart';
import '../ui/palette.dart';
import 'efeitos.dart';
import 'elogios.dart';
import 'pintura_bloqueios.dart';
import 'pintura_tabuleiro.dart';

const _frutas = ['acerola', 'caju', 'jabuticaba', 'limao', 'coco'];

/// Cor do suco de cada fruta: acerola, caju, jabuticaba, limão, coco.
const _corFruta = [
  Color(0xFFFF2D45),
  Color(0xFFFF9A1F),
  Color(0xFFA040FF),
  Color(0xFF6BE03A),
  Color(0xFFFFF0D2),
];

int _rgb(Color c) => c.toARGB32() & 0xFFFFFF;

/// Tempo da achatada ao bater no teto ou na vizinha.
const _durPouso = 0.26;

/// Imagem com o retângulo de origem já pronto.
class _Img {
  _Img(this.im)
    : fonte = Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble());
  final ui.Image im;
  final Rect fonte;
}

/// Uma peça na tela. A posição é em casas (r, c); o resto é a "atuação".
class _Spr {
  _Spr(this.r, this.c, this.p) : fase = (p.id * 2.399) % (2 * pi);
  double r, c;
  double esc = 1, alfa = 1;

  /// Esticar/achatar, deslocamento (em casas) e giro extras.
  double ex = 1, ey = 1, dx = 0, dy = 0, rot = 0;

  /// Contadores regressivos de efeitos (segundos).
  double pouso = 0, treme = 0, flash = 0;

  /// 0..1: quanto está selecionada.
  double sel = 0;

  /// Pulo da comemoração: negativo = ainda esperando a vez.
  double pulo = 0;
  bool pulando = false;

  /// Desenhada sem recorte e por cima das outras.
  bool frente = false;

  /// Filhote resgatado: a bolha já estourou.
  bool semBolha = false;

  /// Acende (flash) daqui a [flashEm] segundos: alvo de raio ou feixe.
  double flashEm = 0;

  /// Brilho dourado da festa de bônus (contador regressivo).
  double ouro = 0;

  /// Empurrão da onda da pá: direção em casas, espera e duração restante.
  double empX = 0, empY = 0, empEspera = 0, emp = 0;
  final double fase;
  final Peca p;

  // Pose calculada no quadro (evita recalcular entre as passadas).
  double px = 0, py = 0, lado = 0, sx = 1, sy = 1, ang = 0;
}

/// Duração do empurrão elástico da onda da pá.
const _durEmp = 0.42;

/// Duração do "pop" da moldura na entrada da fase.
const _durPop = 0.22;

enum _Curva { suave, volta, troca, sobe, estoura, entra, pop }

class _Tw {
  _Tw(
    this.s, {
    this.r,
    this.c,
    this.esc,
    this.alfa,
    required this.dur,
    this.atraso = 0,
    this.curva = _Curva.suave,
    this.arco = 0,
  });
  final _Spr s;
  final double? r, c, esc, alfa;
  final double dur, arco;
  double atraso;
  final _Curva curva;
  double r0 = 0, c0 = 0, e0 = 1, a0 = 1, t = 0;
  bool iniciou = false, pousou = false;
  final fim = Completer<void>();
}

class _Espera {
  _Espera(this.ate);
  final double ate;
  final fim = Completer<void>();
}

/// O que voa do tabuleiro até o placar quando conta para uma meta.
enum TipoVoo { fruta, filhote, lodo, tronco, aguape, pontos }

/// Algo que saiu do tabuleiro e conta para o placar. [local] é o ponto de
/// partida em pixels dentro da área do jogo (o widget do jogo), para a tela
/// animar o voo até a ficha da meta.
class Voo {
  const Voo(this.tipo, this.local, {this.fruta, this.valor = 1});
  final TipoVoo tipo;
  final Offset local;

  /// Tipo da fruta (índice de 0 a 4) quando [tipo] é fruta.
  final int? fruta;

  /// Quantidade (frutas, casas de lodo, troncos, aguapés) ou pontos.
  final int valor;
}

/// A cena do jogo. O HUD e os cartões são widgets Flutter por cima.
class LagoaGame extends FlameGame {
  LagoaGame({required this.fase, required this.aoMudar, required this.aoFim});

  final Fase fase;
  final void Function() aoMudar;
  final void Function(bool venceu) aoFim;

  /// Chamado em jogadas bonitas: o Capi comemora.
  void Function()? aoComemorar;

  /// Cada jogada concluída, para as missões do dia.
  void Function(Resultado)? aoJogar;

  /// Ferramenta usada com sucesso numa casa; quem chama desconta o saldo.
  void Function(Ferramenta)? aoUsarFerramenta;

  /// Opcional: cada combo (nível ≥ 2), com o nível, no instante do elogio.
  void Function(int nivel, String elogio)? aoCombo;

  /// Opcional: algo saiu do tabuleiro e conta para uma meta (fruta coletada,
  /// filhote salvo, lodo limpo) ou rendeu pontos de uma jogada.
  void Function(Voo)? aoVoo;

  /// Opcional: impacto forte na cena (0 a 1), para a tela reagir (clarão,
  /// soco de zoom no cenário, vibração).
  void Function(double forca)? aoImpacto;

  /// Opcionais, para o Capi reagir. Os pontos são em pixels dentro da área do
  /// jogo: o meio de cada estouro e a jogada que a dica mostra.
  void Function(Offset local)? aoEstourar, aoDica;

  /// Opcional: peça especial criada ou usada, ferramenta ou filhote salvo.
  void Function()? aoSurpreender;

  /// Opcional: a troca não juntou nada e voltou.
  void Function()? aoTrocaInvalida;

  /// Jogadas que o placar mostra. Igual a [restantes], menos durante a festa
  /// de bônus da vitória, quando desce de uma em uma até zero.
  int get restantesNaTela =>
      isLoaded ? (_cena._naTela ?? restantes) : restantes;

  /// Ferramenta escolhida, à espera do toque numa fruta.
  Ferramenta? armada;

  /// Tutorial: mostra a dica e a mãozinha sem esperar o jogador parar.
  bool dicaImediata = false;

  /// Mostra uma jogada possível a quem fica uns segundos parado.
  bool dicaParado = true;

  bool get ocupado => isLoaded && _cena.ocupado;

  late Lagoa lagoa;
  int usadas = 0;
  late final _Cena _cena;

  int get restantes => fase.jogadas - usadas;

  @override
  Color backgroundColor() => const Color(0x00000000);

  @override
  Future<void> onLoad() async {
    images.prefix = 'assets/';
    final m = <String, _Img>{};
    for (final n in [
      ..._frutas,
      'bolha',
      'esp_linhah',
      'esp_linhav',
      'esp_pa',
      'esp_redemoinho',
    ]) {
      m[n] = _Img(await images.load('frutas/$n.webp'));
    }
    m['filhote'] = _Img(await images.load('capi/filhote.webp'));
    lagoa = Lagoa.nova(fase.config);
    final dpr = ui.PlatformDispatcher.instance.implicitView?.devicePixelRatio;
    Rotulo.densidade = (dpr ?? 2).clamp(1.5, 3.0);
    _cena = _Cena(m, AtlasEfeitos.cria(), lagoa.lodo);
    await add(_cena);
    _cena
      ..sincroniza()
      ..entrada();
  }

  /// Jogadas extras depois da derrota: a cena volta ao normal.
  void continuar(int extra) {
    usadas -= extra;
    _cena.restaura();
    aoMudar();
  }

  /// Para os testes: faz a troca como se o jogador tivesse arrastado.
  @visibleForTesting
  Future<void> trocaDeTeste(Pos a, Pos b) => _cena._joga(a, b);

  /// Para os testes: usa a ferramenta como se o jogador tocasse na casa.
  @visibleForTesting
  Future<void> ferramentaDeTeste(Ferramenta f, Pos p) =>
      _cena._usaFerramenta(f, p);
}

/// Lasca de madeira ou folha de aguapé voando de um bloqueio atingido.
class _Lasca {
  _Lasca(this.x, this.y, this.vx, this.vy, this.vrot, this.tam, this.folha)
    : rot = vx * 0.01;
  double x, y, vx, vy, rot, t = 0;
  final double vrot, tam;
  final bool folha;
  static const dur = 0.7;
}

class _Cena extends PositionComponent
    with HasGameReference<LagoaGame>, DragCallbacks, TapCallbacks {
  _Cena(this.img, this.atlas, List<List<bool>> lodo)
    : _lodoVisto = [for (final x in lodo) List.of(x)],
      _atras = Lote(atlas, 320),
      _frente = Lote(atlas, 460),
      _imgFruta = [for (final n in _frutas) img[n]!];

  final Map<String, _Img> img;
  final List<_Img> _imgFruta;
  final AtlasEfeitos atlas;
  static const _w = Lagoa.w, _h = Lagoa.h;

  final _pin = PinturaTabuleiro();
  final _bloq = PinturaBloqueios();

  /// Bloqueios que a cena mostra: camadas do tronco (1 ou 2), [_ag] para
  /// aguapé e 0 para casa livre. Seguem o motor passo a passo.
  final _blocoVisto = List.generate(_h, (_) => List<int>.filled(_w, 0));
  static const _ag = -1;

  /// Tremida (s) de cada bloqueio golpeado e crescimento (0 a 1) do aguapé
  /// que acabou de cobrir uma fruta, por casa (r * w + c).
  final _blocoTreme = <int, double>{};
  final _blocoCresce = <int, double>{};

  /// Troncos grossos que já perderam a primeira camada (desenho rachado).
  final _rachados = <int>{};
  final _lascas = <_Lasca>[];
  final _pLasca = Paint();
  final Lote _atras, _frente;
  final _parts = Particulas(260);
  final _spr = <int, _Spr>{};

  /// Peças fora do tabuleiro lógico (estourando, filhote saindo da água).
  final _soltos = <_Spr>[];
  final _tweens = <_Tw>[];
  final _esperas = <_Espera>[];
  final _textos = <Flutua>[];
  final _feixes = <Feixe>[];
  final _giros = <Giro>[];
  Faixa? _faixa;
  final _rnd = Random();
  final List<List<bool>> _lodoVisto;
  bool ocupado = false, terminou = false;
  Pos? _sel, _inicio;
  final _trocaveis = <int>{};
  Troca? _dica;
  int _dicaA = -1, _dicaB = -1;
  bool _dicaTentada = false;
  double _parado = 0, _tempo = 0, _tremor = 0, _vinheta = 0;
  double _afunda = 0, _afundaAlvo = 0;
  int _corVinheta = 0;
  bool _arrastou = false, _pronto = false;
  final _dicaSorteio = SorteioSeed(1);
  final _sonsQuadro = <String>{};
  final _cadentes = <Cadente>[];

  /// Disparo de ferramenta à espera da primeira limpeza da jogada.
  (Pos, Especial)? _ferramenta;

  /// Hit-stop (peças congeladas) e véu escuro por trás de um disparo forte.
  double _congela = 0, _veu = 0;

  /// Pop da moldura na entrada (-1 = parado) e reflexo do tabuleiro parado.
  double _entradaT = -1, _reflexoT = -1, _reflexoEm = 5, _paradoAntes = 0;
  double _ultImpacto = -10;

  /// Festa de bônus: jogadas que o placar mostra (nulo fora dela), se ela
  /// está rodando e o sinal de "pular" (toque na tela).
  int? _naTela;
  bool _festa = false;
  Completer<void> _pulo = Completer<void>();

  // Tintas reaproveitadas: nada de `Paint()` dentro do render.
  final _pFruta = Paint()..filterQuality = FilterQuality.medium;
  final _pBranco = Paint()
    ..filterQuality = FilterQuality.medium
    ..colorFilter = const ColorFilter.mode(Colors.white, BlendMode.srcIn);
  final _pImg = Paint()..filterQuality = FilterQuality.medium;
  final _pLuz = Paint()
    ..filterQuality = FilterQuality.low
    ..blendMode = BlendMode.plus;
  final _pFeixeCor = Paint()
    ..filterQuality = FilterQuality.low
    ..blendMode = BlendMode.plus
    ..colorFilter = const ColorFilter.mode(
      Color(0xFF4FE3FF),
      BlendMode.modulate,
    );
  final _pFeixeBranco = Paint()
    ..filterQuality = FilterQuality.low
    ..blendMode = BlendMode.plus;
  final _pRaio = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final _pLinha = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _pBrilhoLinha = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final _pReflexo = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 0.05;
  final _pEscuro = Paint();
  final _pVeu = Paint();
  final _pOuro = Paint()
    ..filterQuality = FilterQuality.medium
    ..colorFilter = const ColorFilter.mode(Color(0xFFFFD34D), BlendMode.srcIn);
  final _pArmada = Paint()
    ..style = PaintingStyle.stroke
    ..color = Cores.ouro;
  final _pArmadaLuz = Paint()..style = PaintingStyle.stroke;
  final _pMao = Paint();
  final _pMaoTraco = Paint()
    ..style = PaintingStyle.stroke
    ..color = Cores.contorno;
  final _pVinheta = [
    for (final c in const [
      Color(0xFF6FF0FF),
      Color(0xFFFF6FD8),
      Color(0xFFFFC93C),
    ])
      Paint()
        ..filterQuality = FilterQuality.low
        ..blendMode = BlendMode.plus
        ..colorFilter = ColorFilter.mode(c, BlendMode.modulate),
  ];
  static const _circulo = RRect.fromLTRBXY(
    -0.42,
    -0.42,
    0.42,
    0.42,
    0.42,
    0.42,
  );
  static const _arcoReflexo = Rect.fromLTWH(-0.34, -0.34, 0.68, 0.68);

  Lagoa get l => game.lagoa;
  double get cs => _pin.cs;
  double get sb => _pin.sb;
  double get ox => _pin.ox;
  double get oy => _pin.oy;
  bool get _animado => Kit.animacoesLigadas;

  void sincroniza() {
    final vistos = <int>{};
    for (var r = 0; r < _h; r++) {
      for (var c = 0; c < _w; c++) {
        final p = l.cel[r][c];
        if (p == null) continue;
        vistos.add(p.id);
        final s = _spr[p.id];
        if (s == null || s.p.tipo != p.tipo || s.p.especial != p.especial) {
          _spr[p.id] = _Spr(r.toDouble(), c.toDouble(), p);
        } else {
          s
            ..r = r.toDouble()
            ..c = c.toDouble();
        }
      }
    }
    _spr.removeWhere((id, _) => !vistos.contains(id));
    var mudouLodo = false;
    for (var r = 0; r < _h; r++) {
      for (var c = 0; c < _w; c++) {
        if (_lodoVisto[r][c] != l.lodo[r][c]) {
          _lodoVisto[r][c] = l.lodo[r][c];
          mudouLodo = true;
        }
      }
    }
    if (mudouLodo) _pin.refaz(_lodoVisto);
    for (var r = 0; r < _h; r++) {
      for (var c = 0; c < _w; c++) {
        _blocoVisto[r][c] = l.aguape[r][c] ? _ag : l.tronco[r][c];
      }
    }
  }

  @override
  void onGameResize(Vector2 tam) {
    super.onGameResize(tam);
    size = tam;
    if (tam.x <= 0 || tam.y <= 0) return;
    _pin
      ..ajusta(tam.x, tam.y)
      ..refaz(_lodoVisto);
    _bloq.ajusta(_pin.cs);
    _pLinha.strokeWidth = max(2.0, cs * 0.06);
    _pBrilhoLinha.strokeWidth = max(4.0, cs * 0.15);
    _pRaio.strokeWidth = max(2.0, cs * 0.07);
    _pArmada.strokeWidth = 3;
    _pArmadaLuz.strokeWidth = cs * 0.24;
    _pMaoTraco.strokeWidth = max(2.0, cs * 0.05);
    _pronto = true;
  }

  @override
  void onRemove() {
    _pin.dispose();
    _bloq.dispose();
    _faixa?.dispose();
    _faixa = null;
    for (final t in _textos) {
      t.rotulo.dispose();
    }
    _textos.clear();
    atlas.dispose();
    super.onRemove();
  }

  double _x(double c) => ox + (c + 0.5) * cs;
  double _y(double r) => oy + sb + (r + 0.5) * cs;

  Pos? _celaEm(Vector2 p) {
    final c = ((p.x - ox) / cs).floor(), r = ((p.y - oy - sb) / cs).floor();
    return Lagoa.dentro(r, c) ? Pos(r, c) : null;
  }

  // ---------------------------------------------------------------------
  // Animação
  // ---------------------------------------------------------------------

  Future<void> _anima(
    _Spr s, {
    double? r,
    double? c,
    double? esc,
    double? alfa,
    double dur = 0.2,
    double atraso = 0,
    _Curva curva = _Curva.suave,
    double arco = 0,
  }) {
    final tw = _Tw(
      s,
      r: r,
      c: c,
      esc: esc,
      alfa: alfa,
      dur: dur,
      atraso: atraso,
      curva: curva,
      arco: arco,
    );
    _tweens.add(tw);
    return tw.fim.future;
  }

  /// Espera no relógio do jogo (pausa junto com ele; sem `Timer`).
  Future<void> _espera(int ms) {
    final e = _Espera(_tempo + ms / 1000);
    _esperas.add(e);
    return e.fim.future;
  }

  /// Avança um tween; devolve true quando ele termina.
  bool _avanca(_Tw tw, double dt) {
    if (tw.atraso > 0) {
      tw.atraso -= dt;
      if (tw.atraso > 0) return false;
      dt = -tw.atraso;
      tw.atraso = 0;
    }
    final s = tw.s;
    if (!tw.iniciou) {
      tw
        ..iniciou = true
        ..r0 = s.r
        ..c0 = s.c
        ..e0 = s.esc
        ..a0 = s.alfa;
    }
    tw.t += dt;
    final k = min(1.0, tw.t / tw.dur);
    var e = k;
    switch (tw.curva) {
      case _Curva.suave:
        e = Curves.easeOutCubic.transform(k);
      case _Curva.volta:
        e = Curves.easeOutBack.transform(k);
      case _Curva.troca:
        e = Curves.easeInOutCubic.transform(k);
        final dr = (tw.r ?? tw.r0) - tw.r0, dc = (tw.c ?? tw.c0) - tw.c0;
        final b = sin(pi * k);
        s
          ..dy = -dc * tw.arco * b
          ..dx = dr * tw.arco * b;
        final m = 0.16 * b;
        if (dr.abs() < dc.abs()) {
          s
            ..ex = 1 + m
            ..ey = 1 - m * 0.6;
        } else {
          s
            ..ey = 1 + m
            ..ex = 1 - m * 0.6;
        }
      case _Curva.sobe:
        // Acelera boiando e bate: passa um tiquinho e achata.
        const kp = 0.8;
        if (k < kp) {
          final q = k / kp;
          e = 0.3 * q + 0.7 * q * q;
          final st = 0.1 * q;
          s
            ..ey = 1 + st
            ..ex = 1 - st * 0.5;
        } else {
          if (!tw.pousou) {
            tw.pousou = true;
            s
              ..pouso = _durPouso
              ..ex = 1
              ..ey = 1;
          }
          // Passa do ponto um tanto fixo (em casas), não proporcional à
          // distância, e volta.
          final u = (k - kp) / (1 - kp);
          e = 1;
          final sentido = (tw.r ?? tw.r0) < tw.r0 ? -1.0 : 1.0;
          s.dy = sentido * 0.14 * sin(pi * u) * (1 - u);
        }
      case _Curva.estoura:
        s
          ..esc = k < 0.4
              ? tw.e0 + 0.25 * Curves.easeOut.transform(k / 0.4)
              : (tw.e0 + 0.25) * (1 - Curves.easeIn.transform((k - 0.4) / 0.6))
          ..alfa = k < 0.5 ? 1 : 1 - (k - 0.5) / 0.5;
      case _Curva.entra:
        e = Curves.easeInQuad.transform(k);
      case _Curva.pop:
        // De e0 passa 1/3 além do alvo e volta (0.4 → 1.2 → 1).
        e = k < 0.45
            ? 4 / 3 * Curves.easeOut.transform(k / 0.45)
            : 4 / 3 - 1 / 3 * Curves.easeInOut.transform((k - 0.45) / 0.55);
    }
    if (tw.r != null) s.r = tw.r0 + (tw.r! - tw.r0) * e;
    if (tw.c != null) s.c = tw.c0 + (tw.c! - tw.c0) * e;
    if (tw.esc != null) s.esc = tw.e0 + (tw.esc! - tw.e0) * e;
    if (tw.alfa != null) {
      s.alfa = (tw.a0 + (tw.alfa! - tw.a0) * k).clamp(0.0, 1.0);
    }
    if (k >= 1) {
      if (tw.curva == _Curva.troca || tw.curva == _Curva.sobe) {
        s
          ..dx = 0
          ..dy = 0
          ..ex = 1
          ..ey = 1;
      }
      tw.fim.complete();
      return true;
    }
    return false;
  }

  void _som(String nome, double volume) {
    if (_sonsQuadro.add(nome)) Sons.toca(nome, volume: volume);
  }

  void _treme(double forca) => _tremor = max(_tremor, forca);

  /// Avisa a tela de um golpe forte; no máximo um a cada 120 ms.
  void _impacto(double forca) {
    if (_tempo - _ultImpacto < 0.12) return;
    _ultImpacto = _tempo;
    game.aoImpacto?.call(forca);
  }

  /// Entrega um voo à tela agora ou daqui a [atraso] segundos (no relógio
  /// do jogo, para sair junto com o estouro).
  void _voo(Voo v, double atraso) {
    if (game.aoVoo == null) return;
    if (atraso <= 0.01) {
      game.aoVoo?.call(v);
    } else {
      _espera((atraso * 1000).round()).then((_) => game.aoVoo?.call(v));
    }
  }

  // ---------------------------------------------------------------------
  // Efeitos
  // ---------------------------------------------------------------------

  double _sorte(double a, double b) => a + _rnd.nextDouble() * (b - a);

  /// Fruta estourando: anel de choque, gotas de suco e estrelinhas.
  /// [nivel] (combo) deixa o estouro mais forte; [atraso] adia tudo (a
  /// cabeça do feixe ou o raio ainda não chegou).
  void _estouro(
    double x,
    double y,
    int tipo,
    bool muitos, {
    int nivel = 1,
    double atraso = 0,
  }) {
    final cor = tipo >= 0 && tipo < _corFruta.length
        ? _corFruta[tipo]
        : const Color(0xFFBFF4FF);
    final rgb = _rgb(cor);
    final claro = _rgb(Color.lerp(cor, Colors.white, 0.55)!);
    final forca = min(nivel, 6) - 1;
    _parts.emite(
      Spr.anel,
      x,
      y,
      tam: cs * 0.45,
      tamFim: cs * (1.35 + 0.12 * forca),
      dur: 0.32,
      atraso: 0.05 + atraso,
      cor: claro,
      alfa: 0.9,
      luz: true,
    );
    final gotas = (muitos ? 4 : 6 + _rnd.nextInt(4)) + forca;
    for (var i = 0; i < gotas; i++) {
      final ang = _rnd.nextDouble() * 2 * pi;
      final v = cs * _sorte(1.8, 4.2);
      _parts.emite(
        Spr.gota,
        x + cos(ang) * cs * 0.15,
        y + sin(ang) * cs * 0.15,
        vx: cos(ang) * v,
        vy: sin(ang) * v - cs * 0.4,
        ay: -cs * 1.5,
        arrasto: 3.2,
        dur: _sorte(0.5, 0.8),
        atraso: 0.05 + atraso,
        tam: cs * _sorte(0.13, 0.24),
        tamFim: cs * 0.06,
        cor: rgb,
      );
    }
    final estrelas = muitos ? 1 : 2 + _rnd.nextInt(2);
    for (var i = 0; i < estrelas; i++) {
      final ang = _rnd.nextDouble() * 2 * pi;
      final v = cs * _sorte(0.8, 1.8);
      _parts.emite(
        Spr.estrela,
        x,
        y,
        vx: cos(ang) * v,
        vy: sin(ang) * v - cs * 0.3,
        arrasto: 2,
        dur: _sorte(0.45, 0.6),
        atraso: 0.06 + atraso,
        tam: cs * _sorte(0.3, 0.42),
        tamFim: cs * 0.04,
        vrot: _sorte(-7, 7),
        cor: 0xFFF6C0,
        luz: true,
      );
    }
  }

  void _respingo(double x, double y, int rgb, int n, {double ay = 0}) {
    for (var i = 0; i < n; i++) {
      final ang = _rnd.nextDouble() * 2 * pi;
      final v = cs * _sorte(1.5, 3.2);
      _parts.emite(
        Spr.gota,
        x,
        y,
        vx: cos(ang) * v,
        vy: sin(ang) * v,
        ay: ay,
        arrasto: 2.6,
        dur: _sorte(0.4, 0.6),
        tam: cs * _sorte(0.1, 0.2),
        tamFim: cs * 0.04,
        cor: rgb,
      );
    }
  }

  void _nascimento(double x, double y) {
    _parts
      ..emite(
        Spr.halo,
        x,
        y,
        tam: cs * 1.2,
        tamFim: cs * 2.4,
        dur: 0.32,
        cor: 0xFFFFFF,
        alfa: 0.95,
        luz: true,
      )
      ..emite(
        Spr.anel,
        x,
        y,
        tam: cs * 0.5,
        tamFim: cs * 2.2,
        dur: 0.45,
        cor: 0xFFF2B0,
        luz: true,
      );
    for (var i = 0; i < 6; i++) {
      final ang = i * pi / 3 + _rnd.nextDouble() * 0.4;
      _parts.emite(
        Spr.estrela,
        x,
        y,
        vx: cos(ang) * cs * 2.2,
        vy: sin(ang) * cs * 2.2,
        arrasto: 3,
        dur: 0.5,
        tam: cs * 0.34,
        tamFim: cs * 0.05,
        vrot: 6,
        cor: 0xFFFFFF,
        luz: true,
      );
    }
  }

  void _fogo(double x, double y, int rgb, {String som = 'estrela.wav'}) {
    _parts
      ..emite(
        Spr.halo,
        x,
        y,
        tam: cs * 1.4,
        tamFim: cs * 2.6,
        dur: 0.3,
        cor: rgb,
        alfa: 0.9,
        luz: true,
      )
      ..emite(
        Spr.anel,
        x,
        y,
        tam: cs * 0.4,
        tamFim: cs * 2.8,
        dur: 0.45,
        cor: rgb,
        luz: true,
      );
    for (var i = 0; i < 14; i++) {
      final ang = i * 2 * pi / 14 + _rnd.nextDouble() * 0.2;
      final v = cs * _sorte(2.6, 4.2);
      _parts.emite(
        i.isEven ? Spr.estrela : Spr.gota,
        x,
        y,
        vx: cos(ang) * v,
        vy: sin(ang) * v,
        ay: cs * 2.2,
        arrasto: 1.8,
        dur: _sorte(0.6, 0.85),
        tam: cs * (i.isEven ? 0.34 : 0.18),
        tamFim: cs * 0.05,
        vrot: 5,
        cor: i.isEven ? 0xFFFFFF : rgb,
        luz: i.isEven,
      );
    }
    _som(som, 0.5);
  }

  void _texto(double x, double y, String t, double tam, Color cor) {
    if (_textos.length >= 7) _textos.removeAt(0).rotulo.dispose();
    final xx = x.clamp(_pin.interior.left + tam, _pin.interior.right - tam);
    _textos.add(Flutua(Rotulo.cria(t, tam, cor: cor), xx, y, cs * 0.8));
  }

  void _mostraFaixa(
    String texto, {
    String? sub,
    required double tam,
    List<Color> degrade = const [
      Color(0xFFFFF6B0),
      Cores.ouro,
      Color(0xFFFF8A1F),
    ],
    double dur = 1.25,
    bool raios = true,
  }) {
    _faixa?.dispose();
    final principal = Rotulo.cria(
      texto,
      tam,
      degrade: degrade,
      espessura: 0.22,
    );
    final s = sub == null
        ? null
        : Rotulo.cria(sub, tam * 0.5, cor: const Color(0xFF8FF0FF));
    final i = _pin.interior;
    _faixa = Faixa(
      principal,
      s,
      x: i.center.dx,
      y: i.center.dy - cs * 0.35,
      dur: dur,
      subida: cs * 1.1,
      raios: raios,
      ajuste: min(1.0, i.width * 0.94 / principal.largura),
    );
  }

  /// Vale para o app todo: trocar de fase não recomeça as palavras.
  static final _elogios = Elogios();

  void _elogio(int nivel) {
    if (nivel < 2) return;
    final t = tr(_elogios.proxima(nivel));
    final som = switch (nivel) {
      2 => 'praise2.wav',
      3 || 4 => 'praise3.wav',
      _ => 'praise4.wav',
    };
    _mostraFaixa(
      t,
      sub: tr('Combo x{n}', {'n': nivel}),
      tam: cs * (0.92 + min(nivel, 6) * 0.07),
    );
    if (nivel >= 3) {
      _vinheta = 1;
      _corVinheta = min(nivel, 5) - 3;
      _treme(0.12 + min(nivel, 6) * 0.03);
    }
    _som(som, 0.8);
    if (nivel >= 4) _impacto(0.5);
    game.aoCombo?.call(nivel, t);
    game.aoComemorar?.call();
  }

  /// Disparo de especial: feixe na linha/coluna, onda da pá ou redemoinho.
  /// Anota em [atraso] (índice r·w+c) quando cada casa atingida deve
  /// estourar: quando a cabeça do feixe ou a faísca do raio chega nela.
  void _dispara(
    Pos pos,
    Especial e,
    List<CelaLimpa> celas,
    Map<int, double> atraso,
  ) {
    final x = _x(pos.c.toDouble()), y = _y(pos.r.toDouble());
    final i = _pin.interior;
    void marca(Pos q, double t) {
      final k = q.r * _w + q.c;
      final antes = atraso[k];
      if (antes == null || t < antes) atraso[k] = t;
    }

    switch (e) {
      case Especial.linhaH || Especial.linhaV:
        final h = e == Especial.linhaH;
        final campo = Rect.fromLTRB(i.left, oy + sb, i.right, i.bottom);
        final f = h
            ? Feixe(true, x, y, campo.left, campo.right, cs * 0.9)
            : Feixe(false, y, x, campo.top, campo.bottom, cs * 0.9);
        _feixes.add(f);
        for (final q in celas) {
          if (h ? q.pos.r == pos.r : q.pos.c == pos.c) {
            final d = h ? (q.pos.c - pos.c).abs() : (q.pos.r - pos.r).abs();
            marca(q.pos, f.chegada(d * cs));
          }
        }
        for (var k = 0; k < 12; k++) {
          final u = _rnd.nextDouble();
          final px = h ? campo.left + u * campo.width : x;
          final py = h ? y : campo.top + u * campo.height;
          final sentido = h ? (px - x).sign : (py - y).sign;
          final v = cs * _sorte(2, 5) * (sentido == 0 ? 1 : sentido);
          _parts.emite(
            Spr.estrela,
            px + (h ? 0 : _sorte(-0.2, 0.2) * cs),
            py + (h ? _sorte(-0.2, 0.2) * cs : 0),
            vx: h ? v : 0,
            vy: h ? 0 : v,
            arrasto: 2.4,
            dur: _sorte(0.35, 0.55),
            atraso: f.chegada(h ? (px - x).abs() : (py - y).abs()),
            tam: cs * _sorte(0.25, 0.4),
            tamFim: cs * 0.04,
            vrot: 8,
            cor: 0xE8FBFF,
            luz: true,
          );
        }
        _som('raio.wav', 0.75);
        _treme(0.3);
        _impacto(0.35);
      case Especial.pa:
        _parts
          ..emite(
            Spr.halo,
            x,
            y,
            tam: cs * 2.2,
            tamFim: cs * 4.8,
            dur: 0.3,
            cor: 0xFFF3C4,
            alfa: 0.95,
            luz: true,
          )
          ..emite(
            Spr.anel,
            x,
            y,
            tam: cs * 0.6,
            tamFim: cs * 6.2,
            dur: 0.5,
            cor: 0xFFC14D,
            luz: true,
          )
          ..emite(
            Spr.anel,
            x,
            y,
            tam: cs * 0.4,
            tamFim: cs * 4.2,
            dur: 0.45,
            atraso: 0.07,
            cor: 0xFFFFFF,
            alfa: 0.7,
            luz: true,
          );
        _respingo(x, y, 0xFFD27A, 10);
        _som('explosao.wav', 0.8);
        _treme(0.55);
        _impacto(0.6);
      case Especial.redemoinho:
        final escolhidas = [
          for (final c in celas)
            if (c.pos != pos) c.pos,
        ];
        // Em volta, no sentido do relógio a partir do topo.
        double ang(Pos q) {
          final a = atan2(q.c - pos.c + 0.0, -(q.r - pos.r) + 0.0);
          return a < 0 ? a + 2 * pi : a;
        }

        escolhidas.sort((a, b) => ang(a).compareTo(ang(b)));
        if (escolhidas.length > 30) escolhidas.length = 30;
        final passo = min(0.035, 0.5 / max(1, escolhidas.length));
        final g = Giro(
          x,
          y,
          [
            for (final q in escolhidas)
              Offset(_x(q.c.toDouble()), _y(q.r.toDouble())),
          ],
          cs * 3.2,
          passo: passo,
        );
        _giros.add(g);
        for (var k = 0; k < escolhidas.length; k++) {
          marca(escolhidas[k], g.chegada(k));
        }
        _som('redemoinho.wav', 0.75);
        _treme(0.38);
        _impacto(0.8);
    }
  }

  /// A onda da pá empurra as frutas que sobraram em volta, que voltam
  /// elásticas.
  void _empurra(Pos pos) {
    for (final s in _spr.values) {
      final dr = s.r - pos.r, dc = s.c - pos.c;
      final d = sqrt(dr * dr + dc * dc);
      if (d < 0.5 || d > 3.4) continue;
      final m = 0.09 * (1.2 - d / 4.2);
      s
        ..empX = dc / d * m
        ..empY = dr / d * m
        ..empEspera = d * 0.035
        ..emp = _durEmp;
    }
  }

  /// Casas removidas que formaram o especial criado em [n]: mesma cor,
  /// ligadas à casa onde ele nasce (o motor não diz o grupo exato).
  List<Pos> _grupoDe(
    PecaCriada n,
    Map<int, CelaLimpa> porCasa,
    Set<int> usadas,
  ) {
    final tipo = n.peca.tipo;
    final grupo = <Pos>[];
    final fila = [n.pos];
    while (fila.isNotEmpty && grupo.length < 7) {
      final q = fila.removeLast();
      final k = q.r * _w + q.c;
      final x = porCasa[k];
      if (x == null || x.tipo != tipo || usadas.contains(k)) continue;
      // Especial que estava ali dispara em vez de convergir.
      if (_spr[x.id]?.p.especial != null) continue;
      usadas.add(k);
      grupo.add(q);
      for (final (dr, dc) in const [(0, 1), (0, -1), (1, 0), (-1, 0)]) {
        // Só em linha com a casa de nascimento (o grupo é reto ou em L/T).
        final v = Pos(q.r + dr, q.c + dc);
        if (Lagoa.dentro(v.r, v.c) && (v.r == n.pos.r || v.c == n.pos.c)) {
          fila.add(v);
        }
      }
    }
    return grupo;
  }

  // ---------------------------------------------------------------------
  // Passos da jogada
  // ---------------------------------------------------------------------

  Future<void> _toca(List<Passo> passos) async {
    for (final p in passos) {
      switch (p) {
        case Limpeza():
          await _limpeza(p);
        case Subida():
          await _subida(p);
        case Resgate():
          await _resgate(p);
        case Embaralhada():
          await _embaralhada();
        case Espalha():
          await _espalha(p);
      }
      game.aoMudar();
    }
    sincroniza();
  }

  Future<void> _limpeza(Limpeza p) async {
    final anima = _animado;
    final t0 = _tempo;
    final nivel = p.nivel;
    // A cascata acelera: cada nível de combo estoura um pouco mais rápido.
    final ritmo = anima ? 1 - 0.07 * (min(nivel, 6) - 1) : 1.0;
    final muitos = p.celas.length > 14;

    // Quem dispara: a ferramenta da jogada e os especiais atingidos.
    final disparos = <(Pos, Especial)>[];
    final ferr = _ferramenta;
    _ferramenta = null;
    if (ferr != null) disparos.add(ferr);
    final especiais = <_Spr>[];
    for (final x in p.celas) {
      final s = _spr[x.id];
      final e = s?.p.especial;
      if (s != null && e != null) {
        disparos.add((x.pos, e));
        especiais.add(s);
      }
    }

    if (p.celas.isNotEmpty) {
      final n = p.celas.length;
      final c = p.celas.fold(0, (a, x) => a + x.pos.c) / n;
      final r = p.celas.fold(0, (a, x) => a + x.pos.r) / n;
      game.aoEstourar?.call(Offset(_x(c), _y(r)));
    }
    if (disparos.isNotEmpty || p.criadas.isNotEmpty) {
      game.aoSurpreender?.call();
    }

    // Antecipação: o especial incha e brilha antes de soltar.
    if (anima && especiais.isNotEmpty) {
      for (final s in especiais) {
        s.flash = 0.16;
        _anima(s, esc: 1.32, dur: 0.09);
      }
      await _espera(90);
    }

    // Golpe forte: congela as peças um instante e escurece o vidro.
    final forte =
        disparos.length >= 2 ||
        disparos.any((d) => d.$2 == Especial.pa || d.$2 == Especial.redemoinho);
    if (anima && forte) {
      _congela = 0.06;
      _veu = 1;
    }
    final atraso = <int, double>{};
    for (final (pos, e) in disparos) {
      _dispara(pos, e, p.celas, atraso);
    }

    // Grupos que viram especial convergem para a casa onde ele nasce.
    final destino = <int, Pos>{};
    if (anima && p.criadas.isNotEmpty) {
      final porCasa = {for (final x in p.celas) x.pos.r * _w + x.pos.c: x};
      final usadas = <int>{};
      for (final n in p.criadas) {
        for (final q in _grupoDe(n, porCasa, usadas)) {
          destino[q.r * _w + q.c] = n.pos;
        }
      }
    }

    final alvoColeta = game.fase.coletarTipo;
    var sx = 0.0, sy = 0.0, maxAt = 0.0;
    var nFruta = 0;
    final conta = List<int>.filled(_corFruta.length, 0);
    final frutas = <(Offset, double)>[];
    for (final x in p.celas) {
      final px = _x(x.pos.c.toDouble()), py = _y(x.pos.r.toDouble());
      sx += px;
      sy += py;
      if (x.tipo >= 0 && x.tipo < conta.length) conta[x.tipo]++;
      final k = x.pos.r * _w + x.pos.c;
      final at = anima ? (atraso[k] ?? 0.0) : 0.0;
      maxAt = max(maxAt, at);
      final para = destino[k];
      final s = _spr.remove(x.id);
      if (s != null) {
        s.sel = 0;
        _soltos.add(s);
        if (para != null) {
          _anima(
            s,
            r: para.r.toDouble(),
            c: para.c.toDouble(),
            esc: 0.3,
            alfa: 0.4,
            dur: 0.14,
            curva: _Curva.entra,
          ).then((_) => _soltos.remove(s));
          _rastro(px, py, _x(para.c.toDouble()), _y(para.r.toDouble()));
        } else {
          if (at > 0.03) s.flashEm = max(0.001, at - 0.07);
          _anima(
            s,
            dur: 0.17 * ritmo,
            atraso: at,
            curva: _Curva.estoura,
          ).then((_) => _soltos.remove(s));
        }
      }
      if (para == null) {
        _estouro(px, py, x.tipo, muitos, nivel: anima ? nivel : 1, atraso: at);
      }
      if (alvoColeta != null && x.tipo == alvoColeta) {
        frutas.add((Offset(px, py), para == null ? at : 0.0));
      }
    }
    // Voos para o placar: no máximo 8 frutas (a última leva o resto).
    for (var i = 0; i < frutas.length && i < 8; i++) {
      final ultimo = i == 7;
      final valor = ultimo ? frutas.length - 7 : 1;
      _voo(
        Voo(TipoVoo.fruta, frutas[i].$1, fruta: alvoColeta, valor: valor),
        frutas[i].$2,
      );
      nFruta += valor;
    }
    assert(nFruta == frutas.length);
    if (p.lodoLimpo.isNotEmpty) {
      for (var i = 0; i < p.lodoLimpo.length; i++) {
        final q = p.lodoLimpo[i];
        _lodoVisto[q.r][q.c] = false;
        final px = _x(q.c.toDouble()), py = _y(q.r.toDouble());
        _respingo(px, py, 0x8CCB4A, 8);
        _parts.emite(
          Spr.anel,
          px,
          py,
          tam: cs * 0.5,
          tamFim: cs * 1.5,
          dur: 0.35,
          cor: 0xB6F07A,
          luz: true,
        );
        if (i < 3) {
          final valor = i == 2 ? p.lodoLimpo.length - 2 : 1;
          _voo(Voo(TipoVoo.lodo, Offset(px, py), valor: valor), 0);
        }
      }
      _pin.refaz(_lodoVisto);
    }
    _golpes(p.danos);
    if (p.celas.isNotEmpty) {
      var tipo = 0;
      for (var i = 1; i < conta.length; i++) {
        if (conta[i] > conta[tipo]) tipo = i;
      }
      final cx = sx / p.celas.length, cy = sy / p.celas.length;
      _texto(
        cx,
        cy,
        '+${p.ganho}',
        cs * (0.5 + min(0.38, p.ganho / 500)),
        _corFruta[tipo],
      );
      _voo(Voo(TipoVoo.pontos, Offset(cx, cy), valor: p.ganho), maxAt);
    }
    _som('clear${nivel.clamp(1, 5)}.wav', 0.7);
    if (anima && nivel >= 2) _treme(min(0.3, 0.05 * nivel));
    for (final (pos, e) in disparos) {
      if (e == Especial.pa) _empurra(pos);
    }
    _elogio(nivel);

    // O especial só nasce quando o grupo chega: flash, anel e "pop".
    if (destino.isNotEmpty) await _espera(140);
    for (final n in p.criadas) {
      final convergiu = destino.isNotEmpty;
      final s = _Spr(n.pos.r.toDouble(), n.pos.c.toDouble(), n.peca)
        ..esc = convergiu ? 0.4 : 0
        ..flash = 0.4;
      _spr[n.peca.id] = s;
      if (convergiu) {
        _anima(s, esc: 1, dur: 0.3, curva: _Curva.pop);
      } else {
        _anima(s, esc: 1, dur: 0.34, atraso: 0.05, curva: _Curva.volta);
      }
      _nascimento(_x(s.c), _y(s.r));
      _som('especial.wav', 0.7);
    }

    final base = (disparos.isNotEmpty ? 0.3 : 0.19) * ritmo;
    final precisa = max(base, maxAt + 0.16 * ritmo);
    final falta = t0 + precisa - _tempo;
    if (falta > 0.001) await _espera((falta * 1000).round());
  }

  /// Rastro de brilhos de quem converge para o especial.
  void _rastro(double x0, double y0, double x1, double y1) {
    for (var j = 0; j < 4; j++) {
      final u = (j + 1) / 5;
      final e = u * u;
      _parts.emite(
        Spr.estrela,
        x0 + (x1 - x0) * e,
        y0 + (y1 - y0) * e,
        dur: 0.28,
        atraso: 0.14 * u,
        tam: cs * 0.32,
        tamFim: cs * 0.04,
        vrot: 6,
        cor: 0xFFF6C0,
        luz: true,
      );
    }
  }

  /// Bolhas que ficam para trás de quem sobe.
  void _esteira(double c, double de, double para, int rgb, double atraso) {
    for (var i = 0; i < 2; i++) {
      _parts.emite(
        Spr.bolha,
        _x(c) + _sorte(-0.25, 0.25) * cs,
        _y(para + (de - para) * _rnd.nextDouble()),
        vx: _sorte(-0.15, 0.15) * cs,
        vy: -cs * _sorte(0.8, 1.8),
        dur: 0.5,
        atraso: atraso,
        tam: cs * _sorte(0.08, 0.16),
        cor: rgb,
        alfa: 0.7,
      );
    }
  }

  Future<void> _subida(Subida p) async {
    final fila = <Future<void>>[];
    final topo = List<int>.filled(_w, 99);
    for (final m in p.movimentos) {
      topo[m.c] = min(topo[m.c], m.para);
    }
    for (final e in p.entradas) {
      topo[e.c] = min(topo[e.c], e.para);
    }
    double dur(int dist) => (0.09 + 0.045 * dist) / 0.8;
    var filhoteSubiu = false;
    for (final m in p.movimentos) {
      final s = _spr[m.id];
      if (s == null) continue;
      final atraso = (m.para - topo[m.c]) * 0.018;
      fila.add(
        _anima(
          s,
          r: m.para.toDouble(),
          dur: dur(m.de - m.para),
          atraso: atraso,
          curva: _Curva.sobe,
        ),
      );
      final de = m.de.toDouble(), para = m.para.toDouble();
      if (s.p.eFilhote) {
        filhoteSubiu = true;
        _esteira(s.c, de, para, 0x8FF0FF, atraso);
        _esteira(s.c, de, para, 0x8FF0FF, atraso);
      } else {
        _esteira(s.c, de, para, 0xD7F6FF, atraso);
      }
    }
    if (filhoteSubiu) _som('place.wav', 0.45);
    for (final e in p.entradas) {
      final s = _Spr(e.de.toDouble(), e.c.toDouble(), e.peca);
      _spr[e.peca.id] = s;
      fila.add(
        _anima(
          s,
          r: e.para.toDouble(),
          dur: dur(e.de - e.para),
          atraso: (e.para - topo[e.c]) * 0.018,
          curva: _Curva.sobe,
        ),
      );
    }
    await Future.wait(fila);
  }

  Future<void> _resgate(Resgate p) async {
    final ySup = oy + sb * 0.5;
    for (var i = 0; i < p.ids.length; i++) {
      final id = p.ids[i];
      final x = _x(p.colunas[i].toDouble()), y0 = _y(0);
      final s = _spr.remove(id);
      if (s != null) {
        s
          ..semBolha = true
          ..frente = true;
        _soltos.add(s);
        _anima(s, r: -1.25, esc: 1.15, dur: 0.42)
            .then((_) => _anima(s, alfa: 0, esc: 0.7, dur: 0.24))
            .then((_) => _soltos.remove(s));
      }
      // A bolha estoura...
      _parts.emite(
        Spr.anel,
        x,
        y0,
        tam: cs * 0.6,
        tamFim: cs * 1.6,
        dur: 0.3,
        cor: 0xDFFBFF,
        luz: true,
      );
      _respingo(x, y0, 0xBFF4FF, 8);
      // ...e o filhote sai da água com respingo na superfície.
      for (var k = 0; k < 10; k++) {
        _parts.emite(
          Spr.gota,
          x + _sorte(-0.3, 0.3) * cs,
          ySup,
          vx: _sorte(-1.4, 1.4) * cs,
          vy: -cs * _sorte(2.8, 5),
          ay: cs * 11,
          dur: _sorte(0.5, 0.7),
          atraso: 0.12,
          tam: cs * _sorte(0.1, 0.18),
          tamFim: cs * 0.06,
          cor: 0xE8FDFF,
        );
      }
      _parts.emite(
        Spr.halo,
        x,
        ySup,
        tam: cs * 1.2,
        tamFim: cs * 1.8,
        dur: 0.35,
        atraso: 0.1,
        cor: 0xFFFFFF,
        alfa: 0.7,
        luz: true,
      );
      _texto(
        x,
        oy + sb * 0.2,
        tr('Salvo!'),
        cs * 0.55,
        const Color(0xFF8FF0FF),
      );
      _voo(Voo(TipoVoo.filhote, Offset(x, ySup)), 0);
    }
    if (p.ids.isNotEmpty && p.ganho > 0) {
      final x = _x(p.colunas.reduce((a, b) => a + b) / p.colunas.length);
      _voo(Voo(TipoVoo.pontos, Offset(x, ySup), valor: p.ganho), 0);
    }
    _som('salvo.wav', 0.8);
    game.aoComemorar?.call();
    game.aoSurpreender?.call();
    await _espera(380);
  }

  /// Troncos e aguapés atingidos: tremem, soltam lascas ou folhas e, se
  /// saírem do tabuleiro, voam para a meta.
  void _golpes(List<Dano> danos) {
    if (danos.isEmpty) return;
    var voos = 0;
    for (final d in danos) {
      final k = d.pos.r * _w + d.pos.c;
      final px = _x(d.pos.c.toDouble()), py = _y(d.pos.r.toDouble());
      _blocoVisto[d.pos.r][d.pos.c] = d.aguape ? 0 : d.restam;
      if (!d.aguape && d.restam == 1) _rachados.add(k);
      _blocoTreme[k] = 0.3;
      _quebra(px, py, folha: d.aguape, forte: d.restam == 0);
      if (d.restam > 0) continue;
      _blocoTreme.remove(k);
      final conta = d.aguape
          ? game.fase.limparAguape
          : game.fase.quebrarTroncos;
      if (conta && voos < 4) {
        voos++;
        _voo(
          Voo(d.aguape ? TipoVoo.aguape : TipoVoo.tronco, Offset(px, py)),
          0.05,
        );
      }
    }
    _som(danos.any((d) => d.restam == 0) ? 'explosao.wav' : 'place.wav', 0.5);
  }

  /// Lascas de madeira (ou folhas) voando de um bloqueio golpeado.
  void _quebra(double x, double y, {required bool folha, required bool forte}) {
    if (!_animado) return;
    final n = forte ? 9 : 5;
    for (var i = 0; i < n; i++) {
      final ang = -pi / 2 + _sorte(-1.3, 1.3);
      final v = cs * _sorte(2.0, forte ? 4.2 : 3.0);
      _lascas.add(
        _Lasca(
          x + _sorte(-0.2, 0.2) * cs,
          y + _sorte(-0.2, 0.2) * cs,
          cos(ang) * v,
          sin(ang) * v,
          _sorte(-9, 9),
          cs * _sorte(0.09, 0.16),
          folha,
        ),
      );
    }
    _parts.emite(
      Spr.anel,
      x,
      y,
      tam: cs * 0.5,
      tamFim: cs * (forte ? 1.6 : 1.1),
      dur: 0.3,
      cor: folha ? 0xB6F07A : 0xF6D49A,
      luz: true,
    );
    if (forte) _respingo(x, y, folha ? 0x9BE86A : 0xBFF4FF, 6);
  }

  /// O aguapé cobriu uma fruta: ela afunda e a planta brota no lugar.
  Future<void> _espalha(Espalha p) async {
    final s = _spr.remove(p.id);
    if (s != null) {
      _soltos.add(s);
      _anima(
        s,
        esc: 0.2,
        alfa: 0,
        dur: 0.3,
        curva: _Curva.entra,
      ).then((_) => _soltos.remove(s));
    }
    final k = p.para.r * _w + p.para.c;
    _blocoVisto[p.para.r][p.para.c] = _ag;
    _blocoCresce[k] = _animado ? 0 : 1;
    _blocoTreme[p.de.r * _w + p.de.c] = 0.25;
    final px = _x(p.para.c.toDouble()), py = _y(p.para.r.toDouble());
    _respingo(px, py, 0x9BE86A, 5);
    _som('place.wav', 0.45);
    if (game.fase.limparAguape) {
      _texto(px, py, tr('Cresceu!'), cs * 0.42, Cores.verde);
    }
    await _espera(_animado ? 360 : 60);
  }

  Future<void> _embaralhada() async {
    _mostraFaixa(
      tr('A lagoa se mexeu'),
      tam: cs * 0.62,
      degrade: const [Colors.white, Color(0xFFBFF4FF)],
      dur: 1.1,
      raios: false,
    );
    sincroniza();
    for (final s in _spr.values) {
      s.esc = 0;
      _anima(
        s,
        esc: 1,
        dur: 0.3,
        atraso: (s.r + s.c) * 0.025,
        curva: _Curva.volta,
      );
    }
    await _espera(420);
  }

  // ---------------------------------------------------------------------
  // Jogadas
  // ---------------------------------------------------------------------

  bool get _podeJogar => !ocupado && !terminou && game.restantes > 0;

  void _limpaDica() {
    _dica = null;
    _dicaA = _dicaB = -1;
    _dicaTentada = false;
  }

  void _seleciona(Pos? p) {
    _sel = p;
    _trocaveis.clear();
    if (p == null) return;
    for (final (dr, dc) in const [(0, 1), (0, -1), (1, 0), (-1, 0)]) {
      final v = Pos(p.r + dr, p.c + dc);
      if (Lagoa.dentro(v.r, v.c) && l.podeTrocar(p, v)) {
        final id = l.cel[v.r][v.c]?.id;
        if (id != null) _trocaveis.add(id);
      }
    }
  }

  Future<void> _joga(Pos a, Pos b) async {
    if (!_podeJogar) return;
    ocupado = true;
    _seleciona(null);
    _limpaDica();
    _parado = 0;
    final pa0 = l.cel[a.r][a.c], pb0 = l.cel[b.r][b.c];
    if (pa0 == null || pb0 == null) {
      // Tronco e aguapé não saem do lugar: só balançam.
      for (final q in [a, b]) {
        if (l.bloqueada(q.r, q.c)) _blocoTreme[q.r * _w + q.c] = 0.3;
      }
      _som('invalido.wav', 0.6);
      game.aoTrocaInvalida?.call();
      ocupado = false;
      return;
    }
    final pa = pa0, pb = pb0;
    final sa = _spr[pa.id]!, sb_ = _spr[pb.id]!;
    final dr = (b.r - a.r).toDouble(), dc = (b.c - a.c).toDouble();
    sa.frente = true;
    sb_.frente = true;
    if (!l.podeTrocar(a, b)) {
      await Future.wait([
        _anima(
          sa,
          r: a.r + dr * 0.42,
          c: a.c + dc * 0.42,
          dur: 0.1,
          curva: _Curva.troca,
          arco: 0.08,
        ),
        _anima(
          sb_,
          r: b.r - dr * 0.42,
          c: b.c - dc * 0.42,
          dur: 0.1,
          curva: _Curva.troca,
          arco: 0.08,
        ),
      ]);
      _som('invalido.wav', 0.6);
      game.aoTrocaInvalida?.call();
      await Future.wait([
        _anima(
          sa,
          r: a.r.toDouble(),
          c: a.c.toDouble(),
          dur: 0.18,
          curva: _Curva.volta,
        ),
        _anima(
          sb_,
          r: b.r.toDouble(),
          c: b.c.toDouble(),
          dur: 0.18,
          curva: _Curva.volta,
        ),
      ]);
      sa
        ..treme = 0.3
        ..frente = false;
      sb_
        ..treme = 0.3
        ..frente = false;
      ocupado = false;
      return;
    }
    _som('swap.wav', 0.6);
    await Future.wait([
      _anima(
        sa,
        r: b.r.toDouble(),
        c: b.c.toDouble(),
        dur: 0.17,
        curva: _Curva.troca,
        arco: 0.2,
      ),
      _anima(
        sb_,
        r: a.r.toDouble(),
        c: a.c.toDouble(),
        dur: 0.17,
        curva: _Curva.troca,
        arco: 0.2,
      ),
    ]);
    sa.frente = false;
    sb_.frente = false;
    final res = l.troca(a, b)!;
    game.aoJogar?.call(res);
    game.usadas++;
    game.aoMudar();
    await _toca(res.passos);
    await _fechaJogada();
  }

  Future<void> _usaFerramenta(Ferramenta f, Pos p) async {
    if (!_podeJogar) return;
    final res = l.ferramenta(f, p);
    if (res == null) return;
    ocupado = true;
    _seleciona(null);
    _limpaDica();
    _parado = 0;
    game.armada = null;
    game.aoUsarFerramenta?.call(f);
    game.aoJogar?.call(res);
    game.aoMudar();
    // O disparo sai junto com a primeira limpeza (que sabe as casas).
    _ferramenta = (
      p,
      switch (f) {
        Ferramenta.martelo => Especial.linhaH,
        Ferramenta.pa => Especial.pa,
        Ferramenta.redemoinho => Especial.redemoinho,
      },
    );
    await _toca(res.passos);
    _ferramenta = null;
    await _fechaJogada();
  }

  Future<void> _fechaJogada() async {
    ocupado = false;
    _parado = 0;
    game.aoMudar();
    if (game.fase.venceu(l)) {
      terminou = true;
      await _comemoraVitoria();
      game.aoFim(true);
    } else if (game.restantes <= 0) {
      terminou = true;
      await _lamentaDerrota();
      game.aoFim(false);
    }
  }

  /// Vitória: frutas pulam em onda, "Lagoa limpa!" e fogos. Se sobraram
  /// jogadas, vem a festa de bônus ([_festaBonus]). Só visual: o motor e os
  /// pontos não mudam.
  Future<void> _comemoraVitoria() async {
    if (!_animado) {
      await _espera(250);
      return;
    }
    for (final s in _spr.values) {
      s
        ..pulando = true
        ..pulo = -(s.c * 0.07 + (_h - s.r) * 0.012);
    }
    _mostraFaixa(tr('Lagoa limpa!'), tam: cs * 1.0, dur: 1.15);
    final i = _pin.interior;
    const pontos = [
      (0.2, 0.3),
      (0.8, 0.24),
      (0.5, 0.62),
      (0.16, 0.78),
      (0.84, 0.72),
      (0.5, 0.14),
    ];
    const cores = [0xFF5A78, 0xFFC93C, 0x5BE36B, 0x3FD8FF, 0xC86BFF, 0xFF9A1F];
    final sobra = game.restantes;
    if (sobra > 0) {
      await _festaBonus(sobra);
      return;
    }
    for (var k = 0; k < pontos.length; k++) {
      await _espera(140);
      final (u, v) = pontos[k];
      _fogo(i.left + i.width * u, i.top + i.height * v, cores[k]);
      _impacto(0.3);
    }
    await _espera(260);
  }

  /// Espera da festa: acaba antes se o jogador tocar na tela.
  Future<void> _passoFesta(int ms) => _pulo.isCompleted
      ? Future.value()
      : Future.any([_espera(ms), _pulo.future]);

  /// ~2,2 s: para cada jogada que sobrou (até 10 passos) o placar desce, uma
  /// estrela-cadente cai numa fruta, que doura e estoura em fogos. No fim,
  /// estouro geral em onda. Toque pula para o fim.
  Future<void> _festaBonus(int sobra) async {
    _festa = true;
    _naTela = sobra;
    _pulo = Completer<void>();
    final i = _pin.interior;
    _fogo(i.left + i.width * 0.22, i.top + i.height * 0.3, 0xFF5A78);
    _impacto(0.3);
    await _passoFesta(170);
    _fogo(i.left + i.width * 0.78, i.top + i.height * 0.26, 0x3FD8FF);
    await _passoFesta(200);
    final passos = min(10, sobra);
    var falta = sobra;
    var intervalo = 150.0;
    for (var k = 0; k < passos && !_pulo.isCompleted; k++) {
      falta -= (falta / (passos - k)).ceil();
      _naTela = falta;
      game.aoMudar();
      _lancaEstrela(k);
      await _passoFesta(intervalo.round());
      intervalo = max(80, intervalo * 0.88);
    }
    if (!_pulo.isCompleted) await _passoFesta(300);
    _naTela = 0;
    game.aoMudar();
    final onda = _estouroGeral();
    if (!_pulo.isCompleted) await _passoFesta(((onda + 0.3) * 1000).round());
    _festa = false;
  }

  /// Toque durante a festa: vai direto para o fim.
  void _pulaFesta() {
    if (_festa && !_pulo.isCompleted) _pulo.complete();
  }

  /// Uma estrela-cadente cai do alto do tabuleiro numa fruta sorteada (com o
  /// sorteio da cena, nunca o do motor).
  void _lancaEstrela(int k) {
    final opcoes = [
      for (final s in _spr.values)
        if (!s.p.eFilhote && s.ouro <= 0 && s.alfa > 0.5) s,
    ];
    final i = _pin.interior;
    final alvo = opcoes.isEmpty ? null : opcoes[_rnd.nextInt(opcoes.length)];
    final x1 = alvo == null ? i.left + i.width * _sorte(0.2, 0.8) : _x(alvo.c);
    final y1 = alvo == null ? i.top + i.height * _sorte(0.3, 0.7) : _y(alvo.r);
    final x0 = (x1 + _sorte(-1.6, 1.6) * cs).clamp(i.left, i.right);
    _cadentes.add(Cadente(x0, i.top - cs * 0.6, x1, y1, cs * 0.7));
    alvo?.ouro = 0.6;
    final som = k.isEven ? 'estrela.wav' : 'clear${min(5, 2 + k ~/ 2)}.wav';
    _espera(220).then((_) {
      if (!_festa) return;
      if (alvo != null && _spr.remove(alvo.p.id) != null) {
        alvo
          ..flash = 0.25
          ..frente = true;
        _soltos.add(alvo);
        _anima(
          alvo,
          dur: 0.22,
          atraso: 0.08,
          curva: _Curva.estoura,
        ).then((_) => _soltos.remove(alvo));
      }
      _fogo(x1, y1, 0xFFC93C, som: som);
      _impacto(0.3);
    });
  }

  /// Estoura em onda, do centro para fora, as frutas que sobraram. Devolve
  /// quanto dura a onda (segundos).
  double _estouroGeral() {
    final i = _pin.interior;
    final cr = (_h - 1) / 2, cc = (_w - 1) / 2;
    var maior = 0.0;
    final lista = [
      for (final s in _spr.values)
        if (!s.p.eFilhote) s,
    ];
    for (final s in lista) {
      _spr.remove(s.p.id);
      final d = sqrt((s.r - cr) * (s.r - cr) + (s.c - cc) * (s.c - cc));
      final at = d * 0.045;
      maior = max(maior, at);
      _soltos.add(s);
      _anima(
        s,
        dur: 0.18,
        atraso: at,
        curva: _Curva.estoura,
      ).then((_) => _soltos.remove(s));
      _estouro(_x(s.c), _y(s.r), s.p.tipo, true, atraso: at);
    }
    _fogo(i.center.dx, i.center.dy, 0xFFC93C, som: 'clear5.wav');
    _som('explosao.wav', 0.5);
    _treme(0.35);
    _impacto(0.3);
    return maior;
  }

  /// ~0,7 s: "Sem jogadas!" e as frutas escurecem e afundam de leve.
  Future<void> _lamentaDerrota() async {
    if (!_animado) {
      await _espera(250);
      return;
    }
    _mostraFaixa(
      tr('Sem jogadas!'),
      tam: cs * 0.9,
      degrade: const [Color(0xFFF2F8FF), Color(0xFFA9C8EA)],
      dur: 1.0,
      raios: false,
    );
    _afundaAlvo = 1;
    await _espera(720);
  }

  /// Desfaz o fim de partida (continuar com jogadas extras).
  void restaura() {
    terminou = false;
    _festa = false;
    _naTela = null;
    if (!_pulo.isCompleted) _pulo.complete();
    _congela = 0;
    _veu = 0;
    _afunda = 0;
    _afundaAlvo = 0;
    _faixa?.dispose();
    _faixa = null;
    for (final s in _spr.values) {
      s
        ..pulando = false
        ..ouro = 0
        ..emp = 0
        ..dy = 0
        ..ex = 1
        ..ey = 1;
    }
  }

  /// Abertura da fase: a moldura dá um "pop" e as frutas sobem de baixo do
  /// tabuleiro até a casa, em cascata por coluna. ≤ 0,9 s; toques esperam.
  void entrada() {
    if (!_animado) return;
    ocupado = true;
    _entradaT = 0;
    final fila = <Future<void>>[];
    for (final s in _spr.values) {
      final alvo = s.r;
      s.r = _h + 0.4;
      final dist = s.r - alvo;
      fila.add(
        _anima(
          s,
          r: alvo,
          dur: 0.3 + 0.03 * dist,
          atraso: 0.1 + s.c * 0.035 + alvo * 0.02,
          curva: _Curva.sobe,
        ),
      );
    }
    _som('place.wav', 0.3);
    Future.wait(fila).then((_) {
      ocupado = false;
      _parado = 0;
    });
  }

  // ---------------------------------------------------------------------
  // Toque
  // ---------------------------------------------------------------------

  @override
  void onDragStart(DragStartEvent e) {
    super.onDragStart(e);
    if (_festa) {
      _pulaFesta();
      return;
    }
    final f = game.armada;
    if (f != null) {
      _inicio = null;
      final p = _celaEm(e.localPosition);
      if (p != null) _usaFerramenta(f, p);
      return;
    }
    _inicio = _podeJogar ? _celaEm(e.localPosition) : null;
    _arrastou = false;
    _parado = 0;
    _limpaDica();
  }

  @override
  void onDragUpdate(DragUpdateEvent e) {
    super.onDragUpdate(e);
    final ini = _inicio;
    if (ini == null || _arrastou) return;
    final ax = (ini.c + 0.5) * cs + ox, ay = (ini.r + 0.5) * cs + oy + sb;
    final dx = e.localEndPosition.x - ax, dy = e.localEndPosition.y - ay;
    if (max(dx.abs(), dy.abs()) < cs * 0.4) return;
    _arrastou = true;
    final alvo = dx.abs() > dy.abs()
        ? Pos(ini.r, ini.c + dx.sign.toInt())
        : Pos(ini.r + dy.sign.toInt(), ini.c);
    if (Lagoa.dentro(alvo.r, alvo.c)) _joga(ini, alvo);
  }

  @override
  void onTapUp(TapUpEvent e) {
    super.onTapUp(e);
    if (_festa) {
      _pulaFesta();
      return;
    }
    if (!_podeJogar) return;
    _parado = 0;
    _limpaDica();
    final p = _celaEm(e.localPosition);
    if (p == null) return;
    final f = game.armada;
    if (f != null) {
      _usaFerramenta(f, p);
      return;
    }
    final s = _sel;
    if (s != null && (s.r - p.r).abs() + (s.c - p.c).abs() == 1) {
      _joga(s, p);
    } else if (l.bloqueada(p.r, p.c)) {
      _seleciona(null);
      _blocoTreme[p.r * _w + p.c] = 0.3;
    } else {
      _seleciona(s == p ? null : p);
      if (_sel != null) _som('click.wav', 0.4);
    }
  }

  // ---------------------------------------------------------------------
  // Quadro
  // ---------------------------------------------------------------------

  void _passaSpr(_Spr s, double dt, int idSel) {
    if (s.pouso > 0) s.pouso = max(0, s.pouso - dt);
    if (s.treme > 0) s.treme = max(0, s.treme - dt);
    if (s.flash > 0) s.flash = max(0, s.flash - dt);
    if (s.flashEm > 0) {
      s.flashEm -= dt;
      if (s.flashEm <= 0) {
        s
          ..flashEm = 0
          ..flash = 0.28;
      }
    }
    if (s.ouro > 0) s.ouro = max(0, s.ouro - dt);
    if (s.empEspera > 0) {
      s.empEspera = max(0, s.empEspera - dt);
    } else if (s.emp > 0) {
      s.emp = max(0, s.emp - dt);
    }
    final alvo = s.p.id == idSel ? 1.0 : 0.0;
    s.sel += (alvo - s.sel) * min(1.0, dt * 14);
    if (s.pulando) {
      s.pulo += dt;
      if (s.pulo >= 0) {
        const dur = 0.42;
        final k = s.pulo / dur;
        if (k >= 1) {
          s
            ..pulando = false
            ..dy = 0
            ..ex = 1
            ..ey = 1;
        } else {
          final h = sin(pi * k);
          s
            ..dy = -0.4 * h
            ..ey = 1 + 0.1 * h
            ..ex = 1 - 0.06 * h;
        }
      }
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _tempo += dt;
    _sonsQuadro.clear();

    // Hit-stop: as peças param um instante; partículas e esperas seguem.
    final congelado = _congela > 0;
    if (congelado) _congela = max(0, _congela - dt);
    var j = 0;
    if (!congelado) {
      for (var i = 0; i < _tweens.length; i++) {
        final tw = _tweens[i];
        if (!_avanca(tw, dt)) _tweens[j++] = tw;
      }
      _tweens.length = j;
    }

    j = 0;
    for (var i = 0; i < _esperas.length; i++) {
      final e = _esperas[i];
      if (_tempo >= e.ate) {
        e.fim.complete();
      } else {
        _esperas[j++] = e;
      }
    }
    _esperas.length = j;

    _parts.atualiza(dt);
    _blocoTreme.updateAll((_, v) => v - dt);
    _blocoTreme.removeWhere((_, v) => v <= 0);
    _blocoCresce.updateAll((_, v) => v + dt / 0.35);
    _blocoCresce.removeWhere((_, v) => v >= 1);
    for (final x in _lascas) {
      x
        ..t += dt
        ..vy += cs * 9 * dt
        ..x += x.vx * dt
        ..y += x.vy * dt
        ..rot += x.vrot * dt;
    }
    _lascas.removeWhere((x) => x.t >= _Lasca.dur);
    final sel = _sel;
    final idSel = sel == null ? -1 : (l.cel[sel.r][sel.c]?.id ?? -1);
    if (!congelado) {
      for (final s in _spr.values) {
        _passaSpr(s, dt, idSel);
      }
      for (final s in _soltos) {
        _passaSpr(s, dt, -1);
      }
    }
    if (_veu > 0) _veu = max(0, _veu - dt / 0.3);
    if (_entradaT >= 0) {
      _entradaT += dt;
      if (_entradaT >= _durPop) _entradaT = -1;
    }
    for (final cd in _cadentes) {
      cd.t += dt;
    }
    _cadentes.removeWhere(_cadenteMorta);

    for (final t in _textos) {
      t.t += dt;
    }
    while (_textos.isNotEmpty && _textos.first.morto) {
      _textos.removeAt(0).rotulo.dispose();
    }
    final fx = _faixa;
    if (fx != null) {
      fx.t += dt;
      if (fx.morta) {
        fx.dispose();
        _faixa = null;
      }
    }
    for (final f in _feixes) {
      f.t += dt;
    }
    _feixes.removeWhere(_feixeMorto);
    for (final g in _giros) {
      g.t += dt;
    }
    _giros.removeWhere(_giroMorto);

    if (_tremor > 0) {
      _tremor *= exp(-6.5 * dt);
      if (_tremor < 0.01) _tremor = 0;
    }
    if (_vinheta > 0) _vinheta = max(0, _vinheta - dt / 0.7);
    if (_afunda < _afundaAlvo) _afunda = min(_afundaAlvo, _afunda + dt / 0.7);

    // Bolhinhas do ambiente.
    if (_pronto && _animado && _rnd.nextDouble() < dt * 2.4) {
      final i = _pin.interior;
      final v = cs * _sorte(0.7, 1.5);
      final dist = i.bottom - (oy + sb * 0.6);
      _parts.emite(
        Spr.bolha,
        i.left + _rnd.nextDouble() * i.width,
        i.bottom + 4,
        vx: _sorte(-0.1, 0.1) * cs,
        vy: -v,
        dur: dist / v,
        tam: cs * _sorte(0.07, 0.17),
        cor: 0xFFFFFF,
        alfa: 0.5,
      );
    }

    if (_reflexoT >= 0) {
      _reflexoT += dt / 0.6;
      if (_reflexoT >= 1) _reflexoT = -1;
    }
    if (_podeJogar) {
      _parado += dt;
      // Reflexo de luz a cada 4–6 s sem toque (recomeça a contar no toque).
      if (_parado < _paradoAntes) _reflexoEm = _sorte(4, 6);
      _paradoAntes = _parado;
      if (_animado && _parado >= _reflexoEm) {
        _reflexoT = 0;
        _reflexoEm = _parado + _sorte(4, 6);
      }
      if (_dica == null &&
          !_dicaTentada &&
          (game.dicaImediata || (game.dicaParado && _parado > 7))) {
        _dicaTentada = true;
        final d = melhorJogada(l, _dicaSorteio, 1, fase: game.fase);
        if (d != null) {
          _dica = d;
          _dicaA = l.cel[d.a.r][d.a.c]?.id ?? -1;
          _dicaB = l.cel[d.b.r][d.b.c]?.id ?? -1;
          game.aoDica?.call(
            Offset(_x((d.a.c + d.b.c) / 2), _y((d.a.r + d.b.r) / 2)),
          );
        }
      }
    }
  }

  static bool _feixeMorto(Feixe f) => f.morto;
  static bool _cadenteMorta(Cadente c) => c.morto;
  static bool _giroMorto(Giro g) => g.morto;

  Color _branco(double a) => a >= 1
      ? const Color(0xFFFFFFFF)
      : Color.fromRGBO(255, 255, 255, a.clamp(0.0, 1.0));

  /// Imagem centrada em (x, y) com largura/altura e giro, sem alocar `Rect`.
  void _img(
    Canvas c,
    _Img im,
    double x,
    double y,
    double w,
    double h,
    double rot,
    Paint p,
  ) {
    c
      ..save()
      ..translate(x, y);
    if (rot != 0) c.rotate(rot);
    c
      ..scale(w, h * im.im.height / im.im.width)
      ..drawImageRect(im.im, im.fonte, unitario, p)
      ..restore();
  }

  /// Calcula a pose da peça e põe sombra e brilhos no lote de trás.
  void _pose(_Spr s) {
    final f = s.fase;
    var cx = _x(s.c + s.dx), cy = _y(s.r + s.dy);
    var esc = s.esc, ex = s.ex, ey = s.ey, rot = s.rot;
    final t = _tempo;
    if (_animado) {
      cy += sin(t * 2.2 + f) * cs * 0.015;
      esc *= 1 + 0.02 * sin(t * 2.7 + f * 1.3);
    }
    if (s.pouso > 0) {
      final p = 1 - s.pouso / _durPouso;
      final sq = 0.22 * exp(-3 * p) * cos(p * pi * 2.6);
      ey *= 1 - sq;
      ex *= 1 + sq * 0.75;
      cy -= sq * cs * 0.3;
    }
    if (s.treme > 0) cx += sin(t * 75) * cs * 0.06 * (s.treme / 0.3);
    if (s.emp > 0 && s.empEspera <= 0) {
      // Sai rápido e volta elástico, balançando um pouco.
      final p = 1 - s.emp / _durEmp;
      final k = 2 * sin(p * pi * 2.5) * exp(-4 * p);
      cx += s.empX * k * cs;
      cy += s.empY * k * cs;
    }
    if (s.sel > 0.001) {
      esc *= 1 + 0.12 * s.sel;
      rot += sin(t * 9) * 0.08 * s.sel;
    }
    final id = s.p.id;
    final dica = id == _dicaA || id == _dicaB;
    var bate = 0.0;
    if (dica && !s.frente) {
      final d = _dica!;
      final outro = id == _dicaA ? d.b : d.a;
      final aqui = id == _dicaA ? d.a : d.b;
      final ph = (t % 1.4) / 1.4;
      bate = ph < 0.5 ? sin(ph * 4 * pi).abs() : 0;
      cx += (outro.c - aqui.c) * cs * 0.14 * bate;
      cy += (outro.r - aqui.r) * cs * 0.14 * bate;
      esc *= 1 + 0.05 * bate;
    }
    if (game.armada != null && !s.p.eFilhote) {
      rot += sin(t * 24 + f * 3) * 0.04;
    }
    if (_afunda > 0) cy += _afunda * cs * 0.12;
    final lado = cs * 0.92 * esc;
    s
      ..px = cx
      ..py = cy
      ..lado = lado
      ..sx = ex
      ..sy = ey
      ..ang = rot;
    if (lado <= 0.5 || s.alfa <= 0.02) return;
    final a = s.alfa;
    if (!s.p.eFilhote) {
      _atras.add(
        Spr.sombra,
        cx,
        cy + lado * 0.4,
        lado * 0.82,
        0x001428,
        0.34 * a,
      );
    }
    if (s.sel > 0.01) {
      final pul = 0.5 + 0.5 * sin(t * 8);
      _atras
        ..add(
          Spr.halo,
          cx,
          cy,
          lado * 1.6,
          0xFFF2C0,
          (0.45 + 0.2 * pul) * s.sel,
          luz: true,
        )
        ..add(
          Spr.anel,
          cx,
          cy,
          lado * (1.22 + 0.06 * pul),
          0xFFFFFF,
          0.9 * s.sel,
          luz: true,
        );
    }
    if (_trocaveis.contains(id)) {
      _atras.add(
        Spr.halo,
        cx,
        cy,
        lado * 1.25,
        0xBFF4FF,
        0.22 + 0.12 * sin(t * 5),
        luz: true,
      );
    }
    if (s.ouro > 0) {
      _atras.add(
        Spr.halo,
        cx,
        cy,
        lado * 1.7,
        0xFFC93C,
        min(1.0, s.ouro / 0.2) * a,
        luz: true,
      );
    }
    if (dica) {
      _atras.add(
        Spr.halo,
        cx,
        cy,
        lado * 1.45,
        0xFFF6C8,
        0.3 + 0.4 * bate,
        luz: true,
      );
    }
    final e = s.p.especial;
    if (e != null) {
      final pul = 0.5 + 0.5 * sin(t * 4 + f);
      switch (e) {
        case Especial.linhaH || Especial.linhaV:
          _atras.add(
            Spr.halo,
            cx,
            cy,
            lado * 1.4,
            0x8FF0FF,
            (0.3 + 0.2 * pul) * a,
            luz: true,
          );
        case Especial.pa:
          _atras
            ..add(
              Spr.halo,
              cx,
              cy,
              lado * (1.4 + 0.2 * pul),
              0xFFC14D,
              (0.4 + 0.25 * pul) * a,
              luz: true,
            )
            ..add(
              Spr.anel,
              cx,
              cy,
              lado * (1.1 + 0.25 * ((t * 1.2 + f) % 1)),
              0xFFE08A,
              (1 - (t * 1.2 + f) % 1) * 0.9 * a,
              luz: true,
            );
          for (var k = 0; k < 3; k++) {
            final ang = t * 2.6 + k * 2 * pi / 3 + f;
            _frente.add(
              Spr.estrela,
              cx + cos(ang) * lado * 0.56,
              cy + sin(ang) * lado * 0.5,
              lado * (0.26 + 0.08 * sin(t * 7 + k)),
              0xFFF2B0,
              a,
              rot: t * 5,
              luz: true,
            );
          }
        case Especial.redemoinho:
          _atras.add(
            Spr.halo,
            cx,
            cy,
            lado * 1.5,
            0xD9A6FF,
            (0.35 + 0.2 * pul) * a,
            luz: true,
          );
      }
    }
  }

  void _setas(Canvas c, double cx, double cy, double lado, double alfa) {
    final abre = lado * 0.13;
    for (var i = 0; i < 2; i++) {
      final k = (_tempo * 1.2 + i * 0.5) % 1;
      final y = cy - lado * (0.46 + k * 0.3);
      _pLinha.color = _branco(alfa * (1 - k) * 0.85);
      c
        ..drawLine(Offset(cx - abre, y + abre * 0.7), Offset(cx, y), _pLinha)
        ..drawLine(Offset(cx, y), Offset(cx + abre, y + abre * 0.7), _pLinha);
    }
  }

  /// Chevrons luminosos dos especiais de linha, para fora nos dois lados.
  void _chevrons(Canvas c, _Spr s, bool horizontal, double a) {
    final lado = s.lado, t = _tempo;
    final tam = lado * 0.11;
    for (var i = 0; i < 2; i++) {
      final k = (t * 1.5 + i * 0.5 + s.fase * 0.1) % 1;
      final dist = lado * (0.36 + 0.2 * k);
      final al = a * (1 - k);
      for (final lado_ in const [-1.0, 1.0]) {
        final double px, py, ux, uy;
        if (horizontal) {
          px = s.px + dist * lado_;
          py = s.py;
          ux = lado_;
          uy = 0;
        } else {
          px = s.px;
          py = s.py + dist * lado_;
          ux = 0;
          uy = lado_;
        }
        // Ponta em (px, py), braços para trás na direção oposta a (ux, uy).
        final b1 = Offset(px - ux * tam - uy * tam, py - uy * tam - ux * tam);
        final b2 = Offset(px - ux * tam + uy * tam, py - uy * tam + ux * tam);
        final ponta = Offset(px, py);
        _pBrilhoLinha.color = Color.fromRGBO(255, 226, 122, 0.45 * al);
        _pLinha.color = _branco(0.95 * al);
        c
          ..drawLine(b1, ponta, _pBrilhoLinha)
          ..drawLine(ponta, b2, _pBrilhoLinha)
          ..drawLine(b1, ponta, _pLinha)
          ..drawLine(ponta, b2, _pLinha);
      }
    }
  }

  /// Faixa de brilho que varre a fruta (recortada num círculo).
  void _varre(Canvas c, _Spr s, bool horizontal, double a) {
    final u = (_tempo * 0.55 + s.fase * 0.1) % 1;
    if (u > 0.5) return;
    final pos = -0.6 + 2.4 * u;
    _pLuz.color = _branco(0.8 * a);
    c
      ..save()
      ..translate(s.px, s.py)
      ..scale(s.lado)
      ..clipRRect(_circulo)
      ..translate(horizontal ? pos : 0, horizontal ? 0 : pos)
      ..rotate(horizontal ? pi / 2 + 0.35 : 0.35)
      ..scale(1.4, 0.7)
      ..drawImageRect(
        atlas.imagem,
        AtlasEfeitos.fontes[Spr.faisca.index],
        unitario,
        _pLuz,
      )
      ..restore();
  }

  String _medalha(Especial e) => switch (e) {
    Especial.linhaH => 'esp_linhah',
    Especial.linhaV => 'esp_linhav',
    Especial.pa => 'esp_pa',
    Especial.redemoinho => 'esp_redemoinho',
  };

  void _desenhaPeca(Canvas c, _Spr s) {
    final lado = s.lado;
    if (lado <= 0.5 || s.alfa <= 0.02) return;
    // Entradas vindas de baixo aparecem aos poucos.
    var a = s.alfa;
    if (s.r > _h - 1) a *= ((_h + 0.3 - s.r) / 1.3).clamp(0.0, 1.0);
    if (a <= 0.02) return;
    _pFruta.color = _branco(a);
    if (s.p.eFilhote) {
      final t = _tempo, f = s.fase;
      final balanco = _animado ? sin(t * 1.7 + f) * 0.06 : 0.0;
      final cx = s.px + (_animado ? sin(t * 1.3 + f) * cs * 0.03 : 0);
      _img(
        c,
        img['filhote']!,
        cx,
        s.py + lado * 0.04,
        lado * 0.62 * s.sx,
        lado * 0.62 * s.sy,
        s.ang + balanco,
        _pFruta,
      );
      if (!s.semBolha) {
        _img(
          c,
          img['bolha']!,
          cx,
          s.py,
          lado * s.sx,
          lado * s.sy,
          balanco * 0.5,
          _pFruta,
        );
        _pReflexo.color = _branco(0.75 * a);
        c
          ..save()
          ..translate(cx, s.py)
          ..scale(lado)
          ..drawArc(
            _arcoReflexo,
            -2.6 + sin(t * 0.9 + f) * 0.35,
            0.95,
            false,
            _pReflexo,
          )
          ..restore();
        if (s.r > 0.5) _setas(c, cx, s.py, lado, a);
      }
      return;
    }
    final fruta = _imgFruta[s.p.tipo.clamp(0, _imgFruta.length - 1)];
    final e = s.p.especial;
    if (e == Especial.redemoinho) {
      _pImg.color = _branco(0.75 * a);
      c
        ..save()
        ..translate(s.px, s.py)
        ..rotate(-_tempo * 2.4)
        ..scale(lado * 1.35 / AtlasEfeitos.grande)
        ..drawImageRect(
          atlas.espiral,
          AtlasEfeitos.fonteGrande,
          AtlasEfeitos.destinoGrande,
          _pImg,
        )
        ..restore();
    }
    _img(c, fruta, s.px, s.py, lado * s.sx, lado * s.sy, s.ang, _pFruta);
    if (s.ouro > 0) {
      _pOuro.color = _branco(min(1.0, s.ouro / 0.2) * 0.75 * a);
      _img(c, fruta, s.px, s.py, lado * s.sx, lado * s.sy, s.ang, _pOuro);
    }
    if (s.flash > 0) {
      _pBranco.color = _branco(min(1.0, s.flash / 0.25) * a);
      _img(c, fruta, s.px, s.py, lado * s.sx, lado * s.sy, s.ang, _pBranco);
    }
    if (e == null) return;
    switch (e) {
      case Especial.linhaH:
        _varre(c, s, true, a);
        _chevrons(c, s, true, a);
      case Especial.linhaV:
        _varre(c, s, false, a);
        _chevrons(c, s, false, a);
      case Especial.pa || Especial.redemoinho:
        break;
    }
    _pImg.color = _branco(a);
    _img(
      c,
      img[_medalha(e)]!,
      s.px + lado * 0.3,
      s.py + lado * 0.3,
      cs * 0.38,
      cs * 0.38,
      0,
      _pImg,
    );
  }

  /// Ponteiro do tutorial: círculo branco com contorno e rastro.
  void _maozinha(Canvas c, Troca d) {
    const per = 1.7;
    final ph = (_tempo % per) / per;
    double k, aparece, aperta;
    if (ph < 0.2) {
      k = 0;
      aparece = ph / 0.2;
      aperta = ph / 0.2;
    } else if (ph < 0.7) {
      k = Curves.easeInOut.transform((ph - 0.2) / 0.5);
      aparece = 1;
      aperta = 1;
    } else {
      k = 1;
      aparece = 1 - (ph - 0.7) / 0.3;
      aperta = aparece;
    }
    final off = cs * 0.16;
    double px(double k) => _x(d.a.c + (d.b.c - d.a.c) * k) + off;
    double py(double k) => _y(d.a.r + (d.b.r - d.a.r) * k) + off;
    if (ph > 0.2 && ph < 0.78) {
      for (var i = 1; i <= 6; i++) {
        final kt = Curves.easeInOut.transform(
          ((ph - i * 0.022 - 0.2) / 0.5).clamp(0.0, 1.0),
        );
        _pMao.color = _branco(0.4 * (1 - i / 7) * aparece);
        c.drawCircle(Offset(px(kt), py(kt)), cs * (0.17 - i * 0.015), _pMao);
      }
    }
    final centro = Offset(px(k), py(k));
    if (aperta > 0) {
      _frente.add(
        Spr.anel,
        centro.dx,
        centro.dy,
        cs * (0.55 + 0.25 * aperta),
        0xFFFFFF,
        0.6 * aparece,
        luz: true,
      );
    }
    final raio = cs * 0.2 * (1 - 0.15 * aperta);
    _pMao.color = _branco(0.95 * aparece);
    _pMaoTraco.color = Cores.contorno.withValues(
      alpha: aparece.clamp(0.0, 1.0),
    );
    c
      ..drawCircle(centro, raio, _pMao)
      ..drawCircle(centro, raio, _pMaoTraco);
  }

  /// Ferramenta armada: moldura dourada pulsante com faíscas correndo.
  void _desenhaArmada(Canvas c) {
    final t = _tempo;
    final pul = 0.5 + 0.5 * sin(t * 6);
    final rr = _pin.rrMoldura;
    _pArmadaLuz.color = Color.fromRGBO(255, 201, 60, 0.18 + 0.22 * pul);
    _pArmada.strokeWidth = 3 + 2 * pul;
    c
      ..drawRRect(rr, _pArmadaLuz)
      ..drawRRect(rr, _pArmada);
    final r = rr.outerRect;
    final per = 2 * (r.width + r.height);
    for (var i = 0; i < 4; i++) {
      var d = ((t * 0.22 + i / 4) % 1) * per;
      double x, y;
      if (d < r.width) {
        x = r.left + d;
        y = r.top;
      } else if ((d -= r.width) < r.height) {
        x = r.right;
        y = r.top + d;
      } else if ((d -= r.height) < r.width) {
        x = r.right - d;
        y = r.bottom;
      } else {
        d -= r.width;
        x = r.left;
        y = r.bottom - d;
      }
      _frente
        ..add(Spr.halo, x, y, cs * 0.7, 0xFFD25C, 0.7, luz: true)
        ..add(Spr.estrela, x, y, cs * 0.42, 0xFFFFFF, 1, rot: t * 4, luz: true);
    }
  }

  /// Troncos e aguapés por cima das frutas (que passam por trás deles) e as
  /// lascas dos golpes.
  void _desenhaBloqueios(Canvas c) {
    for (var r = 0; r < _h; r++) {
      for (var k = 0; k < _w; k++) {
        final v = _blocoVisto[r][k];
        if (v == 0) continue;
        final i = r * _w + k;
        final tr_ = _blocoTreme[i] ?? 0;
        final dx = tr_ > 0 ? sin(_tempo * 70) * cs * 0.06 * (tr_ / 0.3) : 0.0;
        final x = _x(k.toDouble()) + dx, y = _y(r.toDouble());
        if (v == _ag) {
          final g = _blocoCresce[i];
          final esc = g == null ? 1.0 : Curves.easeOutBack.transform(g);
          _bloq.aguape(c, x, y, _animado ? _tempo : 0, esc: esc);
        } else {
          _bloq.tronco(
            c,
            x,
            y,
            v,
            rachado: _rachados.contains(i),
            esc: 1 + (tr_ > 0 ? 0.06 * tr_ / 0.3 : 0),
          );
        }
      }
    }
    for (final x in _lascas) {
      final a = (1 - x.t / _Lasca.dur).clamp(0.0, 1.0);
      _pLasca.color = x.folha
          ? Color.fromRGBO(110, 200, 70, a)
          : Color.fromRGBO(160, 96, 42, a);
      c
        ..save()
        ..translate(x.x, x.y)
        ..rotate(x.rot);
      if (x.folha) {
        c.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: x.tam,
            height: x.tam * 0.7,
          ),
          _pLasca,
        );
      } else {
        c.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: x.tam * 1.3,
            height: x.tam * 0.45,
          ),
          _pLasca,
        );
      }
      c.restore();
    }
  }

  @override
  void render(Canvas c) {
    if (!_pronto) return;
    c.save();
    if (_tremor > 0) {
      c.translate(
        sin(_tempo * 83) * _tremor * cs * 0.13,
        cos(_tempo * 71) * _tremor * cs * 0.1,
      );
    }
    if (_entradaT >= 0) {
      // Pop da moldura: 0.95 → ~1.02 → 1.
      final k = _entradaT / _durPop;
      final e = 1 - 0.05 * (1 - k) * (1 - k) + 0.03 * sin(pi * k);
      final m = _pin.interior.center;
      c
        ..translate(m.dx, m.dy)
        ..scale(e)
        ..translate(-m.dx, -m.dy);
    }
    _pin.desenhaFundo(c);
    c
      ..save()
      ..clipRRect(_pin.rrInterior);
    _pin
      ..desenhaSuperficie(c, _tempo)
      ..desenhaLodoVivo(c, _tempo, _lodoVisto);
    for (final s in _spr.values) {
      _pose(s);
    }
    for (final s in _soltos) {
      _pose(s);
    }
    _atras.desenha(c);
    for (final s in _spr.values) {
      if (!s.frente) _desenhaPeca(c, s);
    }
    for (final s in _soltos) {
      if (!s.frente) _desenhaPeca(c, s);
    }
    _desenhaBloqueios(c);
    if (_reflexoT >= 0) {
      _pin.desenhaReflexo(c, Curves.easeInOut.transform(_reflexoT));
    }
    if (_afunda > 0) {
      _pEscuro.color = Cores.contorno.withValues(alpha: 0.38 * _afunda);
      c.drawRect(_pin.interior, _pEscuro);
    }
    if (_veu > 0) {
      // Véu azul-escuro: o clarão do disparo forte se destaca.
      _pVeu.color = Color.fromRGBO(6, 22, 56, 0.35 * _veu);
      c.drawRect(_pin.interior, _pVeu);
    }
    c.restore();
    _pin.desenhaFrente(c);
    if (_vinheta > 0) {
      final p = _pVinheta[_corVinheta.clamp(0, _pVinheta.length - 1)];
      p.color = _branco(0.85 * _vinheta);
      _pin.desenhaVinheta(c, p);
    }
    if (game.armada != null) _desenhaArmada(c);
    for (final s in _spr.values) {
      if (s.frente) _desenhaPeca(c, s);
    }
    for (final s in _soltos) {
      if (s.frente) _desenhaPeca(c, s);
    }
    for (final f in _feixes) {
      f.desenha(c, atlas, _pFeixeCor, _pFeixeBranco, _frente);
    }
    for (final g in _giros) {
      g.desenha(c, atlas, _pImg, _pRaio, _frente);
    }
    final d = _dica;
    if (game.dicaImediata && d != null && _podeJogar) _maozinha(c, d);
    _parts.desenha(_frente);
    for (final cd in _cadentes) {
      cd.desenha(_frente);
    }
    _frente.desenha(c);
    for (final t in _textos) {
      t.desenha(c, _pImg);
    }
    _faixa?.desenha(c, _pImg, atlas);
    c.restore();
  }
}
