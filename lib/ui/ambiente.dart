import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'kit.dart';

/// Vida ambiente da lagoa, por cima do [FundoCena] e por baixo do conteúdo:
/// brilhos de sol na água, nuvens derivando, libélulas cruzando em S,
/// ondulações e um peixinho que pula de vez em quando.
///
/// Tudo sai de UM [Ticker] e UM [CustomPainter]. Os desenhos são gravados
/// uma vez em imagens (sprites) e o quadro só posiciona: nenhuma `Paint`,
/// `Path` ou imagem nova por quadro. O tempo é uma função pura, então nada
/// é sorteado durante a animação. Fica parado quando as animações estão
/// desligadas, quando a rota está coberta (o [TickerMode] silencia o
/// ticker) e com o app em segundo plano.
class AmbienteLagoa extends StatefulWidget {
  const AmbienteLagoa({super.key, required this.child});
  final Widget child;

  @override
  State<AmbienteLagoa> createState() => _AmbienteLagoaState();
}

class _AmbienteLagoaState extends State<AmbienteLagoa>
    with SingleTickerProviderStateMixin {
  final _tempo = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(_quadro);
  late final AppLifecycleListener _ciclo = AppLifecycleListener(
    onStateChange: (s) {
      _primeiroPlano = s == AppLifecycleState.resumed;
      _ajusta();
    },
  );
  bool _primeiroPlano = true;
  bool _anima = false;
  _Sprites? _sprites;

  /// Tempo acumulado antes da última parada (o ticker recomeça do zero).
  Duration _acumulado = Duration.zero, _ultimo = Duration.zero;

  void _quadro(Duration d) {
    _ultimo = d;
    _tempo.value = (_acumulado + d).inMicroseconds / 1e6;
  }

  void _ajusta() {
    final deve = _anima && _primeiroPlano;
    if (deve && !_ticker.isActive) {
      _ticker.start();
    } else if (!deve && _ticker.isActive) {
      _acumulado += _ultimo;
      _ultimo = Duration.zero;
      _ticker.stop();
    }
  }

  @override
  void initState() {
    super.initState();
    _ciclo; // começa a ouvir o ciclo de vida do app
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _anima = Kit.anima(context);
    if (_anima) _sprites ??= _Sprites();
    _ajusta();
  }

  @override
  void dispose() {
    _ciclo.dispose();
    _ticker.dispose();
    _tempo.dispose();
    _sprites?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _sprites;
    if (!_anima || s == null) return widget.child;
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(painter: _AmbientePainter(_tempo, s)),
          ),
        ),
        widget.child,
      ],
    );
  }
}

/// Os desenhos do ambiente, gravados uma vez em imagens 2x.
class _Sprites {
  _Sprites()
    : brilho = _grava(_tamBrilho, _desenhaBrilho),
      nuvem = _grava(_tamNuvem, _desenhaNuvem),
      corpo = _grava(_tamLibelula, _desenhaCorpo),
      asas = _grava(_tamLibelula, _desenhaAsas),
      peixe = _grava(_tamPeixe, _desenhaPeixe),
      gota = _grava(_tamGota, _desenhaGota);

  static const escala = 2.0;
  static const _tamBrilho = Size(26, 26);
  static const _tamNuvem = Size(150, 58);
  static const _tamLibelula = Size(38, 30);
  static const _tamPeixe = Size(30, 16);
  static const _tamGota = Size(7, 9);

  final ui.Image brilho, nuvem, corpo, asas, peixe, gota;

  void dispose() {
    for (final i in [brilho, nuvem, corpo, asas, peixe, gota]) {
      i.dispose();
    }
  }

  static ui.Image _grava(Size s, void Function(Canvas, Size) desenho) {
    final gravador = ui.PictureRecorder();
    final c = Canvas(gravador)..scale(escala);
    desenho(c, s);
    final figura = gravador.endRecording();
    final img = figura.toImageSync(
      (s.width * escala).ceil(),
      (s.height * escala).ceil(),
    );
    figura.dispose();
    return img;
  }

  static void _desenhaBrilho(Canvas c, Size s) {
    final m = s.center(Offset.zero);
    c.drawCircle(
      m,
      s.width * 0.42,
      Paint()
        ..shader = ui.Gradient.radial(m, s.width * 0.42, const [
          Color(0x88FFFFFF),
          Color(0x00FFFFFF),
        ]),
    );
    // Estrela de quatro pontas, de lados côncavos.
    final r = s.width * 0.48, k = s.width * 0.07;
    final p = Path()
      ..moveTo(m.dx, m.dy - r)
      ..quadraticBezierTo(m.dx + k, m.dy - k, m.dx + r, m.dy)
      ..quadraticBezierTo(m.dx + k, m.dy + k, m.dx, m.dy + r)
      ..quadraticBezierTo(m.dx - k, m.dy + k, m.dx - r, m.dy)
      ..quadraticBezierTo(m.dx - k, m.dy - k, m.dx, m.dy - r)
      ..close();
    c
      ..drawPath(p, Paint()..color = const Color(0xFFFFFFFF))
      ..drawCircle(m, 2.2, Paint()..color = const Color(0xFFFFF6C8));
  }

  static void _desenhaNuvem(Canvas c, Size s) {
    final sombra = Paint()
      ..color = const Color(0x66C9E6F7)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    final branco = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    const bolas = [
      (0.22, 0.66, 0.17),
      (0.40, 0.45, 0.24),
      (0.60, 0.40, 0.21),
      (0.78, 0.62, 0.16),
      (0.50, 0.70, 0.2),
    ];
    for (final (x, y, r) in bolas) {
      c.drawCircle(
        Offset(s.width * x, s.height * y + 4),
        s.width * r * 0.62,
        sombra,
      );
    }
    for (final (x, y, r) in bolas) {
      c.drawCircle(
        Offset(s.width * x, s.height * y),
        s.width * r * 0.6,
        branco,
      );
    }
  }

  /// Corpo da libélula, de cabeça para a direita (+x).
  static void _desenhaCorpo(Canvas c, Size s) {
    final y = s.height / 2;
    final corpo = Paint()..color = const Color(0xFF1E9FB0);
    c
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(3, y - 1.6, s.width * 0.62, 3.2),
          const Radius.circular(2),
        ),
        corpo,
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(s.width * 0.7, y),
          width: 8,
          height: 5.5,
        ),
        corpo,
      )
      ..drawCircle(
        Offset(s.width * 0.82, y),
        3.2,
        Paint()..color = const Color(0xFF136B7A),
      )
      ..drawCircle(
        Offset(s.width * 0.84, y - 1),
        1,
        Paint()..color = const Color(0xCCFFFFFF),
      );
  }

  static void _desenhaAsas(Canvas c, Size s) {
    final y = s.height / 2;
    final asa = Paint()..color = const Color(0x99E6FBFF);
    final borda = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0xAA7FC6D6);
    for (final (x, w) in [(s.width * 0.6, 9.0), (s.width * 0.46, 8.0)]) {
      for (final lado in [-1.0, 1.0]) {
        final r = Rect.fromCenter(
          center: Offset(x, y + lado * (s.height * 0.26)),
          width: w,
          height: s.height * 0.46,
        );
        c
          ..drawOval(r, asa)
          ..drawOval(r, borda);
      }
    }
  }

  /// Peixinho laranja de cabeça para a direita (+x).
  static void _desenhaPeixe(Canvas c, Size s) {
    final y = s.height / 2;
    final rabo = Path()
      ..moveTo(9, y)
      ..lineTo(1, y - 6)
      ..quadraticBezierTo(3, y, 1, y + 6)
      ..close();
    c
      ..drawPath(rabo, Paint()..color = const Color(0xFFE5672B))
      ..drawOval(
        Rect.fromLTWH(6, y - 5.5, s.width - 7, 11),
        Paint()..color = const Color(0xFFFF8A3D),
      )
      ..drawOval(
        Rect.fromLTWH(11, y, s.width - 15, 4.5),
        Paint()..color = const Color(0xFFFFC08A),
      )
      ..drawCircle(Offset(s.width - 6, y - 1.5), 1.6, Paint());
  }

  static void _desenhaGota(Canvas c, Size s) {
    c.drawOval(
      Rect.fromLTWH(0, 0, s.width, s.height),
      Paint()..color = const Color(0xFFEFFBFF),
    );
  }
}

/// Pinta o ambiente a partir do tempo. Só posiciona sprites e anéis.
class _AmbientePainter extends CustomPainter {
  _AmbientePainter(this.tempo, this.s) : super(repaint: tempo);
  final ValueNotifier<double> tempo;
  final _Sprites s;

  /// Pincéis com opacidade em 21 degraus: nada de cor nova por quadro.
  static final _alfa = List<Paint>.generate(
    21,
    (i) => Paint()
      ..color = Color.fromRGBO(255, 255, 255, i / 20)
      ..filterQuality = FilterQuality.low,
    growable: false,
  );
  static final _anel = List<Paint>.generate(
    21,
    (i) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = Color.fromRGBO(255, 255, 255, i / 20),
    growable: false,
  );

  static Paint _p(double a) => _alfa[(a.clamp(0.0, 1.0) * 20).round()];
  static Paint _pa(double a) => _anel[(a.clamp(0.0, 1.0) * 20).round()];

  /// Número "sorteado" fixo a partir de [a] (0..1).
  static double _h(double a) {
    final v = sin(a * 12.9898 + 78.233) * 43758.5453;
    return v - v.floorToDouble();
  }

  // Brilhos: posição, frequência e fase fixas.
  static const _nBrilhos = 12;
  static final _bx = List<double>.generate(
    _nBrilhos,
    (i) => _h(i + 0.5),
    growable: false,
  );
  static final _by = List<double>.generate(
    _nBrilhos,
    (i) => _h(i * 3.1 + 7),
    growable: false,
  );
  static final _bf = List<double>.generate(
    _nBrilhos,
    (i) => 1.3 + _h(i * 5.7 + 2) * 1.4,
    growable: false,
  );
  static final _bp = List<double>.generate(
    _nBrilhos,
    (i) => _h(i * 9.3 + 1) * pi * 2,
    growable: false,
  );

  /// Desenha [img] centrado em (x, y), girado e em [tam] px de largura.
  void _sprite(
    Canvas c,
    ui.Image img,
    double x,
    double y,
    double largura,
    Paint p, {
    double giro = 0,
    double escalaY = 1,
  }) {
    final k = largura / img.width;
    c
      ..save()
      ..translate(x, y)
      ..rotate(giro)
      ..scale(k, k * escalaY)
      ..translate(-img.width / 2, -img.height / 2)
      ..drawImage(img, Offset.zero, p)
      ..restore();
  }

  void _onda(Canvas c, double x, double y, double r, double a) {
    c
      ..save()
      ..translate(x, y)
      ..scale(1, 0.36)
      ..drawCircle(Offset.zero, r, _pa(a))
      ..restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = tempo.value;
    final w = size.width, h = size.height;
    final esc = (min(w, 480) / 400).clamp(0.8, 1.2);
    _nuvens(canvas, t, w, h, esc);
    _brilhos(canvas, t, w, h, esc);
    _ondas(canvas, t, w, h, esc);
    _peixe(canvas, t, w, h, esc);
    _libelulas(canvas, t, w, h, esc);
  }

  void _nuvens(Canvas c, double t, double w, double h, double esc) {
    for (var i = 0; i < 3; i++) {
      final larg = (110 + 40 * _h(i + 20.0)) * esc;
      final vel = 4.0 + i * 2.5;
      final volta = w + larg;
      final x = (_h(i + 30.0) * volta + vel * t) % volta - larg / 2;
      final y = h * (0.05 + 0.085 * i);
      _sprite(c, s.nuvem, x, y, larg, _p(0.42 - i * 0.07));
    }
  }

  void _brilhos(Canvas c, double t, double w, double h, double esc) {
    for (var i = 0; i < _nBrilhos; i++) {
      final v = sin(t * _bf[i] + _bp[i]);
      if (v <= 0.05) continue;
      final a = v * v * v;
      _sprite(
        c,
        s.brilho,
        w * (0.05 + 0.9 * _bx[i]),
        h * (0.56 + 0.4 * _by[i]),
        (10 + 10 * a) * esc,
        _p(a * 0.85),
        giro: t * 0.4 + i,
      );
    }
  }

  void _ondas(Canvas c, double t, double w, double h, double esc) {
    const periodos = [5.3, 6.9, 8.3];
    const vida = 2.2;
    for (var i = 0; i < 3; i++) {
      final tt = t + i * 1.9;
      final u = (tt % periodos[i]) / vida;
      if (u >= 1) continue;
      final ciclo = (tt / periodos[i]).floorToDouble();
      final x = w * (0.08 + 0.84 * _h(ciclo * 7.1 + i));
      final y = h * (0.6 + 0.34 * _h(ciclo * 11.3 + i * 3));
      final k = 1 - (1 - u) * (1 - u);
      _onda(c, x, y, (4 + 26 * k) * esc, (1 - u) * 0.5);
      if (u > 0.2) {
        final u2 = (u - 0.2) / 0.8;
        _onda(c, x, y, (3 + 16 * u2) * esc, (1 - u2) * 0.35);
      }
    }
  }

  void _respingo(Canvas c, double x, double y, double u, double esc) {
    if (u < 0 || u >= 1) return;
    _onda(c, x, y, (3 + 18 * u) * esc, (1 - u) * 0.7);
    for (var j = 0; j < 4; j++) {
      final ang = -pi / 2 + (j - 1.5) * 0.55;
      final dx = cos(ang) * 22 * u * esc;
      final dy = sin(ang) * 30 * u * esc + 48 * u * u * esc;
      _sprite(c, s.gota, x + dx, y + dy, 5 * esc, _p(1 - u));
    }
  }

  void _peixe(Canvas c, double t, double w, double h, double esc) {
    const periodo = 11.4, salto = 0.95, respingo = 0.5;
    final tt = t + 4;
    final u = (tt % periodo) / salto;
    if (u > 1 + respingo / salto) return;
    final ciclo = (tt / periodo).floorToDouble();
    final x0 = w * (0.14 + 0.6 * _h(ciclo * 5.3));
    final y0 = h * (0.66 + 0.24 * _h(ciclo * 13.7));
    final dir = _h(ciclo * 17.9) > 0.5 ? 1.0 : -1.0;
    final dx = 74 * dir * esc, alto = 40 * esc;
    _respingo(c, x0, y0, u * salto / respingo, esc);
    _respingo(c, x0 + dx, y0, (u - 1) * salto / respingo, esc);
    if (u >= 1) return;
    final x = x0 + dx * u;
    final y = y0 - alto * 4 * u * (1 - u);
    final giro = atan2(-alto * 4 * (1 - 2 * u), dx);
    final a = min(1.0, min(u, 1 - u) * 7);
    _sprite(c, s.peixe, x, y, 26 * esc, _p(a), giro: giro, escalaY: dir);
  }

  void _libelulas(Canvas c, double t, double w, double h, double esc) {
    const periodos = [13.0, 17.0], atrasos = [2.0, 9.0], duracoes = [6.0, 7.5];
    for (var i = 0; i < 2; i++) {
      final tt = t + atrasos[i];
      final u = (tt % periodos[i]) / duracoes[i];
      if (u >= 1) continue;
      final ciclo = (tt / periodos[i]).floorToDouble();
      final dir = (ciclo + i) % 2 == 0 ? 1.0 : -1.0;
      final y0 = h * (0.3 + 0.24 * _h(ciclo * 3.3 + i));
      final amp = h * 0.06;
      final vai = (w + 80) * dir;
      final x = dir > 0 ? -40 + (w + 80) * u : w + 40 - (w + 80) * u;
      final y = y0 + sin(u * pi * 2) * amp + sin(t * 7 + i) * 2;
      final giro = atan2(cos(u * pi * 2) * pi * 2 * amp, vai);
      final larg = 30 * esc;
      final p = _p(0.95);
      _sprite(c, s.corpo, x, y, larg, p, giro: giro);
      _sprite(
        c,
        s.asas,
        x,
        y,
        larg,
        p,
        giro: giro,
        escalaY: 0.3 + 0.7 * sin(t * 48 + i * 2).abs(),
      );
    }
  }

  @override
  bool shouldRepaint(_AmbientePainter old) => old.tempo != tempo || old.s != s;
}

/// Reflexo claro que atravessa o filho na diagonal a cada [periodo].
/// Pinta só onde o filho tem cor (ShaderMask `srcATop`).
class ReflexoVarre extends StatefulWidget {
  const ReflexoVarre({
    super.key,
    required this.child,
    this.periodo = const Duration(seconds: 5),
    this.varredura = const Duration(milliseconds: 850),
    this.forca = 0.55,
    this.atraso = Duration.zero,
  });

  final Widget child;
  final Duration periodo, varredura, atraso;

  /// Opacidade do miolo da faixa.
  final double forca;

  @override
  State<ReflexoVarre> createState() => _ReflexoVarreState();
}

class _ReflexoVarreState extends State<ReflexoVarre>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.periodo,
  );
  bool _anima = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _anima = Kit.anima(context);
    if (_anima) {
      if (!_c.isAnimating) {
        final inicio =
            widget.atraso.inMicroseconds / widget.periodo.inMicroseconds;
        _c
          ..value = (1 - inicio).clamp(0.0, 1.0) % 1
          ..repeat();
      }
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_anima) return widget.child;
    final fracao =
        widget.varredura.inMicroseconds / widget.periodo.inMicroseconds;
    final miolo = Color.fromRGBO(255, 255, 255, widget.forca);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, filho) {
        final k = _c.value / fracao;
        final ativo = k < 1;
        final p = Curves.easeInOut.transform(ativo ? k : 1);
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: ativo
                ? [const Color(0x00FFFFFF), miolo, const Color(0x00FFFFFF)]
                : const [
                    Color(0x00FFFFFF),
                    Color(0x00FFFFFF),
                    Color(0x00FFFFFF),
                  ],
            stops: ativo
                ? [
                    (p * 1.4 - 0.32).clamp(0.0, 1.0),
                    (p * 1.4 - 0.2).clamp(0.0, 1.0),
                    (p * 1.4 - 0.08).clamp(0.0, 1.0),
                  ]
                : const [0, 0.5, 1],
          ).createShader(r),
          child: filho,
        );
      },
      child: widget.child,
    );
  }
}

/// Entrada com quique: cresce de 0,6 a 1,08 e assenta em 1, depois de um
/// atraso. Termina sozinha (seguro para `pumpAndSettle`).
class EntradaQuique extends StatelessWidget {
  const EntradaQuique({
    super.key,
    required this.child,
    this.atraso = Duration.zero,
    this.duracao = const Duration(milliseconds: 460),
  });

  final Widget child;
  final Duration atraso, duracao;

  static double escala(double k) {
    if (k < 0.6) return 0.6 + 0.48 * Curves.easeOut.transform(k / 0.6);
    return 1.08 - 0.08 * Curves.easeInOut.transform((k - 0.6) / 0.4);
  }

  @override
  Widget build(BuildContext context) {
    if (!Kit.anima(context)) return child;
    final total = atraso + duracao;
    final inicio = atraso.inMicroseconds / total.inMicroseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(inicio, 1),
      builder: (_, k, filho) => Opacity(
        opacity: (k * 3).clamp(0.0, 1.0),
        child: Transform.scale(scale: escala(k), child: filho),
      ),
      child: child,
    );
  }
}

/// Pulso contínuo de escala (selos de novidade). Parado sem animações.
class Pulsando extends StatefulWidget {
  const Pulsando({
    super.key,
    required this.child,
    this.amplitude = 0.14,
    this.periodo = const Duration(milliseconds: 900),
  });

  final Widget child;
  final double amplitude;
  final Duration periodo;

  @override
  State<Pulsando> createState() => _PulsandoState();
}

class _PulsandoState extends State<Pulsando>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.periodo,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Kit.anima(context)) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else {
      _c
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, filho) => Transform.scale(
      scale: 1 + widget.amplitude * Curves.easeInOut.transform(_c.value),
      child: filho,
    ),
    child: widget.child,
  );
}
