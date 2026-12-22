import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/fases.dart';
import '../../core/lagoa.dart' hide Entrada;
import '../../game/lagoa_game.dart';
import '../../ui/kit.dart';
import '../../ui/palette.dart';

// ---------------------------------------------------------------------------
// Placar "vivo": o número só avança quando o voo chega
// ---------------------------------------------------------------------------

/// Guarda quanto do progresso de cada meta o placar já mostra. O motor
/// resolve a jogada inteira de uma vez; a tela segura o número de cada meta
/// enquanto os ícones voam do tabuleiro e solta quando eles pousam.
///
/// O progresso é sempre crescente: frutas coletadas, filhotes salvos, casas
/// de lodo limpas (o negativo do lodo restante), troncos e aguapés (idem) e
/// pontos. O aguapé pode crescer: aí o placar acompanha o real na hora.
class PlacarVivo {
  /// Tipos de voo que a cena já mandou nesta execução. Enquanto a cena não
  /// manda voos de um tipo, o placar desse tipo segue o valor real na hora.
  static final _cenaVoa = <TipoVoo>{};

  /// Para os testes: esquece o que a cena já mandou.
  @visibleForTesting
  static void esquece() => _cenaVoa.clear();

  final _exibido = <TipoVoo, int>{};
  final _emVoo = <TipoVoo, int>{};

  /// Progresso real de [t] na lagoa.
  static int real(Fase f, Lagoa l, TipoVoo t) => switch (t) {
    TipoVoo.fruta => f.coletarTipo == null ? 0 : l.coletadas[f.coletarTipo!],
    TipoVoo.filhote => l.resgatados,
    TipoVoo.lodo => -l.lodoRestante,
    TipoVoo.tronco => -l.troncosRestantes,
    TipoVoo.aguape => -l.aguapeRestante,
    TipoVoo.pontos => l.pontos,
  };

  /// Quanto o placar está atrás do valor real em [t] (nunca negativo).
  int atras(Fase f, Lagoa l, TipoVoo t) {
    final e = _exibido[t];
    if (e == null) return 0;
    return max(0, real(f, l, t) - e);
  }

  /// Mapa com o atraso de cada tipo, para o placar.
  Map<TipoVoo, int> atrasos(Fase f, Lagoa l) => {
    for (final t in TipoVoo.values) t: atras(f, l, t),
  };

  /// Há voo deste tipo no ar.
  bool voando(TipoVoo t) => (_emVoo[t] ?? 0) > 0;

  /// Um voo de [t] saiu do tabuleiro.
  void decolou(TipoVoo t) {
    _cenaVoa.add(t);
    _emVoo[t] = (_emVoo[t] ?? 0) + 1;
  }

  /// Um voo de [t] chegou ao placar, trazendo [valor].
  void pousou(
    TipoVoo t,
    int valor,
    Fase f,
    Lagoa l, {
    required bool anima,
    required bool segura,
  }) {
    _emVoo[t] = max(0, (_emVoo[t] ?? 0) - 1);
    final r = real(f, l, t);
    _exibido[t] = min(r, (_exibido[t] ?? r) + valor);
    acerta(f, l, anima: anima, segura: segura);
  }

  /// A cada mudança: decide se o número exibido acompanha o real já.
  /// [segura] = a jogada ainda está em andamento (mais voos podem vir).
  void acerta(Fase f, Lagoa l, {required bool anima, required bool segura}) {
    for (final t in TipoVoo.values) {
      final r = real(f, l, t), e = _exibido[t];
      final segue =
          e == null ||
          e > r ||
          !anima ||
          !_cenaVoa.contains(t) ||
          (!segura && !voando(t));
      if (segue) _exibido[t] = r;
    }
  }

  /// Fim da partida (ou da jogada sem voos): tudo igual ao real.
  void alcanca(Fase f, Lagoa l) {
    for (final t in TipoVoo.values) {
      _exibido[t] = real(f, l, t);
    }
  }
}

// ---------------------------------------------------------------------------
// Camada de voo
// ---------------------------------------------------------------------------

class _Voo {
  _Voo({
    required this.icone,
    required this.de,
    required this.para,
    required this.inicio,
    required this.tamanho,
    required this.brilho,
    required this.lado,
    this.aoChegar,
  });
  final Widget icone;
  final Offset de, para;
  final double inicio, tamanho, lado;
  final Color brilho;
  VoidCallback? aoChegar;
}

class _Faisca {
  _Faisca(this.pos, this.inicio, this.cor);
  final Offset pos;
  final double inicio;
  final Color cor;
}

/// Camada por cima da tela onde os ícones voam do tabuleiro (ou do cartão de
/// abertura) até o placar. Um só [Ticker] anima todos os voos; ela não
/// recebe toques. Lance voos pelo estado (`GlobalKey<CamadaVooState>`).
class CamadaVoo extends StatefulWidget {
  const CamadaVoo({super.key});

  @override
  State<CamadaVoo> createState() => CamadaVooState();
}

class CamadaVooState extends State<CamadaVoo>
    with SingleTickerProviderStateMixin {
  /// No máximo tantos voos no ar; além disso o mais antigo chega na hora.
  static const maximo = 24;

  /// Pulinho para fora do tabuleiro e o voo em arco (segundos).
  static const pulo = 0.11, voo = 0.42;

  /// Atraso entre voos lançados no mesmo quadro (segundos).
  static const escalonamento = 0.04;

  /// Duração do brilho de chegada (segundos).
  static const _faisca = 0.32;

  /// Tempo total de um voo sem atraso, para os testes.
  static const duracao = Duration(milliseconds: 530);

  late final Ticker _ticker = createTicker(_tique);
  final _voos = <_Voo>[];
  final _faiscas = <_Faisca>[];
  double _base = 0, _agora = 0;
  int _lote = 0;
  bool _loteAgendado = false;

  /// Voos no ar agora.
  int get ativos => _voos.length;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tique(Duration d) {
    _agora = _base + d.inMicroseconds / 1e6;
    final chegaram = <_Voo>[];
    _voos.removeWhere((v) {
      final fim = _agora >= v.inicio + pulo + voo;
      if (fim) chegaram.add(v);
      return fim;
    });
    _faiscas.removeWhere((f) => _agora >= f.inicio + _faisca);
    for (final v in chegaram) {
      _faiscas.add(_Faisca(v.para, _agora, v.brilho));
      _chega(v);
    }
    if (_voos.isEmpty && _faiscas.isEmpty) {
      _base = _agora;
      _ticker.stop();
    }
    if (mounted) setState(() {});
  }

  void _chega(_Voo v) {
    final f = v.aoChegar;
    v.aoChegar = null;
    f?.call();
  }

  Offset? _local(Offset global) {
    final caixa = context.findRenderObject();
    if (caixa is! RenderBox || !caixa.hasSize) return null;
    return caixa.globalToLocal(global);
  }

  /// Lança um voo de [de] até [para] (coordenadas globais). [aoChegar] é
  /// chamado sempre, uma vez: na chegada, ou na hora se o voo não puder
  /// acontecer.
  void lanca({
    required Widget icone,
    required Offset de,
    required Offset para,
    double tamanho = 40,
    Color brilho = Cores.ouro,
    VoidCallback? aoChegar,
  }) {
    final a = _local(de), b = _local(para);
    if (!mounted || a == null || b == null || !Kit.anima(context)) {
      aoChegar?.call();
      return;
    }
    if (_voos.length >= maximo) {
      final velho = _voos.removeAt(0);
      _chega(velho);
    }
    // Voos do mesmo quadro (o mesmo passo de limpeza) saem escalonados.
    final ordem = min(_lote, 12);
    _lote++;
    if (!_loteAgendado) {
      _loteAgendado = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _lote = 0;
        _loteAgendado = false;
      });
    }
    _voos.add(
      _Voo(
        icone: icone,
        de: a,
        para: b,
        inicio: _agora + ordem * escalonamento,
        tamanho: tamanho,
        brilho: brilho,
        lado: a.dx > b.dx ? 1 : -1,
        aoChegar: aoChegar,
      ),
    );
    if (!_ticker.isActive) {
      _base = _agora;
      _ticker.start();
    }
    setState(() {});
  }

  /// Ponto do arco (Bézier quadrática) em [e] de 0 a 1.
  static Offset _arco(Offset p0, Offset p2, double lado, double e) {
    final d = (p2 - p0).distance;
    final meio = Offset.lerp(p0, p2, 0.5)!;
    // A curva estufa para o lado de onde veio e para cima.
    final c = meio + Offset(lado * d * 0.28, -d * 0.12);
    final u = 1 - e;
    return p0 * (u * u) + c * (2 * u * e) + p2 * (e * e);
  }

  Widget _desenha(_Voo v) {
    final k = _agora - v.inicio;
    if (k < 0) return const SizedBox.shrink();
    late Offset pos;
    late double escala;
    final p0 = v.de - const Offset(0, 16);
    if (k < pulo) {
      // Pulinho para fora: cresce e sobe um pouco.
      final q = Curves.easeOutBack.transform(k / pulo);
      pos = Offset.lerp(v.de, p0, q)!;
      escala = 0.7 + 0.5 * q;
    } else {
      final u = ((k - pulo) / voo).clamp(0.0, 1.0);
      final e = Curves.easeInCubic.transform(u);
      pos = _arco(p0, v.para, v.lado, e);
      escala = 1.2 - 0.65 * e;
    }
    final t = v.tamanho;
    return Positioned(
      left: pos.dx - t / 2,
      top: pos.dy - t / 2,
      width: t,
      height: t,
      child: Transform.scale(
        scale: escala,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                v.brilho.withValues(alpha: 0.55),
                v.brilho.withValues(alpha: 0),
              ],
            ),
          ),
          child: v.icone,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_voos.isEmpty && _faiscas.isEmpty) {
      return const IgnorePointer(child: SizedBox.expand());
    }
    return IgnorePointer(
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            if (_faiscas.isNotEmpty)
              CustomPaint(painter: _FaiscasPainter(_faiscas, _agora)),
            for (final v in _voos) _desenha(v),
          ],
        ),
      ),
    );
  }
}

/// Brilho de chegada: um anel que abre e quatro faíscas.
class _FaiscasPainter extends CustomPainter {
  _FaiscasPainter(this.faiscas, this.agora);
  final List<_Faisca> faiscas;
  final double agora;

  static final _anel = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  static final _ponto = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    for (final f in faiscas) {
      final k = ((agora - f.inicio) / CamadaVooState._faisca).clamp(0.0, 1.0);
      final e = Curves.easeOutCubic.transform(k);
      final a = 1 - k;
      _anel.color = Colors.white.withValues(alpha: 0.9 * a);
      canvas.drawCircle(f.pos, 8 + 18 * e, _anel);
      _ponto.color = f.cor.withValues(alpha: a);
      for (var i = 0; i < 4; i++) {
        final ang = i * pi / 2 + pi / 4;
        canvas.drawCircle(
          f.pos + Offset(cos(ang), sin(ang)) * (6 + 20 * e),
          3.2 * a + 0.5,
          _ponto,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FaiscasPainter old) => true;
}

// ---------------------------------------------------------------------------
// Pequenos efeitos da tela
// ---------------------------------------------------------------------------

/// Pulo vertical (o Capi comemorando) sempre que [valor] muda.
class Pulo extends StatefulWidget {
  const Pulo({
    super.key,
    required this.valor,
    required this.child,
    this.altura = 18,
  });
  final Object? valor;
  final Widget child;
  final double altura;

  @override
  State<Pulo> createState() => _PuloState();
}

class _PuloState extends State<Pulo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );

  @override
  void didUpdateWidget(Pulo old) {
    super.didUpdateWidget(old);
    if (old.valor != widget.valor && Kit.anima(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, filho) {
      final t = _c.value;
      // Sobe, cai e amassa um pouquinho ao pousar.
      final alto = sin(t * pi);
      final amassa = t > 0.8 ? sin((t - 0.8) / 0.2 * pi) * 0.08 : 0.0;
      return Transform.translate(
        offset: Offset(0, -widget.altura * alto),
        child: Transform.scale(
          scaleX: 1 + amassa,
          scaleY: 1 - amassa,
          alignment: Alignment.bottomCenter,
          child: filho,
        ),
      );
    },
    child: widget.child,
  );
}

/// Treme de um lado para o outro por ~500 ms quando [ativo] liga.
class Tremor extends StatelessWidget {
  const Tremor({super.key, required this.ativo, required this.child});
  final bool ativo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!ativo || !Kit.anima(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      builder: (_, k, filho) => Transform.translate(
        offset: Offset(sin(k * pi * 8) * 5 * (1 - k), 0),
        child: filho,
      ),
      child: child,
    );
  }
}

/// Brilho redondo que acende e apaga uma vez sempre que [valor] muda (a
/// ficha recebendo um voo). Fica por trás do filho.
class BrilhoChegada extends StatelessWidget {
  const BrilhoChegada({
    super.key,
    required this.valor,
    required this.child,
    this.cor = Cores.ouro,
  });
  final Object? valor;
  final Widget child;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    if (!Kit.anima(context) || valor == null) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(valor),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      builder: (_, k, filho) => Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (k < 1)
            Positioned.fill(
              child: Transform.scale(
                scale: 1 + 0.6 * k,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        cor.withValues(alpha: 0.85 * (1 - k)),
                        cor.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          filho!,
        ],
      ),
      child: child,
    );
  }
}

/// Pop com atraso (selos em sequência na vitória).
class PopAtrasado extends StatelessWidget {
  const PopAtrasado({super.key, required this.atraso, required this.child});
  final Duration atraso;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!Kit.anima(context)) return child;
    const dur = Duration(milliseconds: 380);
    final total = atraso + dur;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(
        atraso.inMicroseconds / total.inMicroseconds,
        1,
        curve: Curves.elasticOut,
      ),
      builder: (_, k, filho) =>
          Transform.scale(scale: k <= 0 ? 0 : 0.4 + 0.6 * k, child: filho),
      child: child,
    );
  }
}

/// Vinhetas pré-criadas: borda colorida que some para o centro.
BoxDecoration _vinheta(Color cor, double alfa) => BoxDecoration(
  gradient: RadialGradient(
    radius: 0.95,
    colors: [
      cor.withValues(alpha: 0),
      cor.withValues(alpha: 0),
      cor.withValues(alpha: alfa),
    ],
    stops: const [0, 0.6, 1],
  ),
);

/// Vinheta dos combos, por nível (3, 4, 5+).
final vinhetasCombo = [
  _vinheta(Cores.ouro, 0.55),
  _vinheta(const Color(0xFFFF9A3D), 0.6),
  _vinheta(const Color(0xFFFF5FC8), 0.6),
];

/// Batimento sutil nas bordas (vermelho) nas últimas jogadas.
class BatimentoBorda extends StatefulWidget {
  const BatimentoBorda({super.key, required this.ligado});
  final bool ligado;

  @override
  State<BatimentoBorda> createState() => _BatimentoBordaState();
}

class _BatimentoBordaState extends State<BatimentoBorda>
    with SingleTickerProviderStateMixin {
  static final _decoracao = _vinheta(Cores.vermelho, 0.32);
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  void _ajusta() {
    final deve = widget.ligado && Kit.anima(context);
    if (deve && !_c.isAnimating) {
      _c.repeat();
    } else if (!deve && _c.isAnimating) {
      _c
        ..stop()
        ..value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajusta();
  }

  @override
  void didUpdateWidget(BatimentoBorda old) {
    super.didUpdateWidget(old);
    _ajusta();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.ligado || !Kit.anima(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, filho) {
            // "Tum-tum" e uma pausa: dois picos no começo do ciclo.
            final t = _c.value;
            double pico(double c) => max(0, 1 - ((t - c) / 0.09).abs());
            final a = max(pico(0.1), 0.7 * pico(0.3));
            return Opacity(opacity: a, child: filho);
          },
          child: DecoratedBox(decoration: _decoracao),
        ),
      ),
    );
  }
}
