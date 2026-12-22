import 'dart:math';

import 'package:flutter/material.dart';

import '../core/lagoa.dart' show Ferramenta;
import 'kit.dart';
import 'palette.dart';

/// Peças da trilha do mapa de fases: o caminho de pedrinhas entre os nós,
/// a decoração da lagoa ao lado, a plaquinha de cada trecho e o nó 3D.
///
/// Cada item da lista (uma fase) desenha só o que cabe na própria altura:
/// meia ligação para baixo, o nó e meia ligação para cima. O meio de cada
/// ligação cai exatamente na borda entre dois itens, então o caminho fecha
/// sem emenda e a lista continua leve (`itemExtent` fixo).

/// Altura de cada fase na lista do mapa.
const alturaItemMapa = 112.0;

/// Largura máxima útil da trilha (tablet/web).
const larguraMaxTrilha = 480.0;

/// Centro horizontal do nó da fase [n] numa faixa de [largura] px.
double xDoNo(int n, double largura) {
  final amplitude = min(largura / 2 - 66, 140.0);
  return largura / 2 + sin(n * 0.9) * amplitude;
}

/// Lado livre (longe do caminho) para decorar o item da fase [n].
double xLivre(int n, double largura) {
  final ocupados = [
    (xDoNo(n - 1, largura) + xDoNo(n, largura)) / 2,
    xDoNo(n, largura),
    (xDoNo(n, largura) + xDoNo(n + 1, largura)) / 2,
  ];
  double folga(double x) =>
      ocupados.map((o) => (o - x).abs()).reduce((a, b) => min(a, b));
  final esq = largura * 0.15, dir = largura * 0.85;
  return folga(esq) >= folga(dir) ? esq : dir;
}

/// Medalha que a fase dá de prêmio na primeira vitória.
String assetFerramenta(Ferramenta f) => switch (f) {
  Ferramenta.martelo => 'assets/frutas/esp_linhah.webp',
  Ferramenta.pa => 'assets/frutas/esp_pa.webp',
  Ferramenta.redemoinho => 'assets/frutas/esp_redemoinho.webp',
};

/// Fundo de um item: decoração da lagoa, vitória-régia sob o nó e o
/// caminho pontilhado. Desenha uma vez por item (fica sob um
/// [RepaintBoundary]); nada aqui anima.
class TrechoTrilhaPainter extends CustomPainter {
  TrechoTrilhaPainter({
    required this.n,
    required this.total,
    required this.liberada,
    required this.tamNo,
    this.decorar = true,
    this.ligacaoAcesa,
    this.acende = 1,
  });

  final int n, total, liberada;
  final double tamNo;

  /// Comemoração de avanço: a ligação que sai do nó [ligacaoAcesa] para o
  /// seguinte vai virando ouro até a fração [acende] (0..1) do caminho.
  final int? ligacaoAcesa;
  final double acende;

  /// Falso quando o lado livre já tem a plaquinha do trecho.
  final bool decorar;

  static final _pedraSombra = Paint()..color = const Color(0x550B2A5C);
  static final _pedraFeita = Paint()..color = const Color(0xFFFFF4C9);
  static final _pedraMiolo = Paint()..color = const Color(0xFFFFC93C);
  static final _pedraFutura = Paint()..color = const Color(0x8CFFFFFF);
  static final _brilho = Paint()..color = const Color(0xE6FFFFFF);
  static final _folha = Paint()..color = const Color(0xFF3FAE4A);
  static final _folhaBorda = Paint()..color = const Color(0xFF2A8A3A);
  static final _folhaClara = Paint()..color = const Color(0x557BD66A);
  static final _veio = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2
    ..color = const Color(0x662A8A3A);
  static final _sombraAgua = Paint()..color = const Color(0x330B2A5C);
  static final _petala = Paint()..color = const Color(0xFFFF9CC8);
  static final _petalaClara = Paint()..color = const Color(0xFFFFD3E6);
  static final _miolo = Paint()..color = const Color(0xFFFFD84A);
  static final _junco = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round
    ..color = const Color(0xFF3C9A3A);
  static final _taboa = Paint()..color = const Color(0xFF8A5528);
  static final _bolha = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4
    ..color = const Color(0xAAFFFFFF);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, c = h / 2;
    final x = xDoNo(n, w);
    if (decorar) _decora(canvas, xLivre(n, w), c, n);
    // Vitória-régia sob o nó.
    _vitoriaRegia(canvas, Offset(x, c + tamNo * 0.3), tamNo * 0.7, n * 0.7);
    // Meia ligação para baixo (da fase anterior até este nó).
    if (n > 1) {
      _pedras(
        canvas,
        Offset(xDoNo(n - 1, w), c + h),
        Offset(x, c),
        0.5,
        1,
        n <= liberada,
        limite: ligacaoAcesa == n - 1 ? acende : null,
      );
    }
    // Meia ligação para cima (deste nó até a próxima fase).
    if (n < total) {
      _pedras(
        canvas,
        Offset(x, c),
        Offset(xDoNo(n + 1, w), c - h),
        0.5,
        0,
        n < liberada,
        limite: ligacaoAcesa == n ? acende : null,
      );
    }
  }

  /// Ponto da curva em S entre dois nós (tangentes verticais nas pontas).
  static Offset _curva(Offset a, Offset b, double t) {
    final d = (a.dy - b.dy) / 2;
    final u = 1 - t;
    final p1y = a.dy - d, p2y = b.dy + d;
    final xx =
        u * u * u * a.dx +
        3 * u * u * t * a.dx +
        3 * u * t * t * b.dx +
        t * t * t * b.dx;
    final yy =
        u * u * u * a.dy +
        3 * u * u * t * p1y +
        3 * u * t * t * p2y +
        t * t * t * b.dy;
    return Offset(xx, yy);
  }

  /// Pedrinhas a cada ~14 px, saindo do meio da ligação ([de]) para o nó
  /// ([ate]); assim os dois itens vizinhos marcam o mesmo ritmo. Com
  /// [limite], só as pedras até essa fração da ligação (0 = nó de baixo)
  /// ficam acesas, e a que acabou de acender cresce um pouco.
  void _pedras(
    Canvas canvas,
    Offset a,
    Offset b,
    double de,
    double ate,
    bool feito, {
    double? limite,
  }) {
    const passos = 28, espaco = 14.0;
    final raioNo = tamNo / 2 + 2;
    final no = ate == 1 ? b : a;
    var anterior = _curva(a, b, de);
    var acumulado = espaco; // desenha já a pedra do meio
    for (var i = 0; i <= passos; i++) {
      final t = de + (ate - de) * i / passos;
      final p = _curva(a, b, t);
      acumulado += (p - anterior).distance;
      anterior = p;
      if (acumulado < espaco) continue;
      acumulado = 0;
      if ((p - no).distance < raioNo) break;
      final acesa = limite == null ? feito : t <= limite;
      if (acesa) {
        // Pop da pedra recém-acesa: 1,35x que volta a 1x.
        final novo = limite == null ? 0.0 : 1 - (limite - t) / 0.12;
        final k = 1 + 0.35 * novo.clamp(0.0, 1.0);
        canvas
          ..drawCircle(p.translate(0, 2), 6.2 * k, _pedraSombra)
          ..drawCircle(p, 6 * k, _pedraFeita)
          ..drawCircle(p, 3.2 * k, _pedraMiolo)
          ..drawCircle(p.translate(-1.8, -2), 1.6, _brilho);
      } else {
        canvas
          ..drawCircle(p.translate(0, 1.5), 4.8, _pedraSombra)
          ..drawCircle(p, 4.6, _pedraFutura);
      }
    }
  }

  /// Folha redonda com o corte em "V" (boca de pacman), achatada.
  static void _vitoriaRegia(Canvas canvas, Offset c, double raio, double giro) {
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(1, 0.5)
      ..drawCircle(const Offset(0, 6), raio * 1.04, _sombraAgua);
    final r = Rect.fromCircle(center: Offset.zero, radius: raio);
    final ri = Rect.fromCircle(center: Offset.zero, radius: raio * 0.86);
    final inicio = -pi / 2 + 0.25 + sin(giro) * 0.6;
    canvas
      ..drawArc(r, inicio, pi * 2 - 0.55, true, _folhaBorda)
      ..drawArc(ri, inicio + 0.04, pi * 2 - 0.63, true, _folha)
      ..drawArc(
        Rect.fromCircle(center: const Offset(-3, -6), radius: raio * 0.5),
        pi * 1.1,
        pi * 0.6,
        false,
        _veio,
      )
      ..drawArc(
        Rect.fromCircle(center: const Offset(-2, -4), radius: raio * 0.62),
        pi * 1.05,
        pi * 0.45,
        true,
        _folhaClara,
      )
      ..restore();
  }

  static void _flor(Canvas canvas, Offset c, double r) {
    for (var i = 0; i < 7; i++) {
      final a = -pi / 2 + (i - 3) * 0.42;
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(a + pi / 2)
        ..drawOval(
          Rect.fromCenter(
            center: Offset(0, -r * 0.55),
            width: r * 0.55,
            height: r * 1.1,
          ),
          i.isEven ? _petala : _petalaClara,
        )
        ..restore();
    }
    canvas.drawCircle(c.translate(0, -r * 0.1), r * 0.28, _miolo);
  }

  static void _juncos(Canvas canvas, Offset base, double alto, int semente) {
    for (var i = 0; i < 3; i++) {
      final dx = (i - 1) * 9.0;
      final curva = (i - 1) * 6.0 + ((semente + i) % 3 - 1) * 3.0;
      final topo = base.translate(dx + curva, -alto * (0.75 + 0.12 * i));
      final path = Path()
        ..moveTo(base.dx + dx, base.dy)
        ..quadraticBezierTo(
          base.dx + dx + curva * 0.2,
          base.dy - alto * 0.5,
          topo.dx,
          topo.dy,
        );
      canvas.drawPath(path, _junco);
      if (i != 1) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: topo.translate(0, 9), width: 7, height: 17),
            const Radius.circular(4),
          ),
          _taboa,
        );
      }
    }
  }

  /// Enfeite do lado livre, escolhido pelo número da fase (sem sorteio).
  static void _decora(Canvas canvas, double x, double c, int n) {
    final dy = ((n * 13) % 21 - 10).toDouble();
    final p = Offset(x, c + dy);
    switch ((n * 7 + 3) % 5) {
      case 0:
        _vitoriaRegia(canvas, p, 24, n.toDouble());
        _vitoriaRegia(canvas, p.translate(20, 24), 14, n + 2.0);
      case 1:
        _vitoriaRegia(canvas, p, 26, n.toDouble());
        _flor(canvas, p.translate(0, -6), 20);
      case 2:
        _juncos(canvas, p.translate(0, 18), 46, n);
        _vitoriaRegia(canvas, p.translate(-16, 24), 13, n + 1.0);
      case 3:
        _vitoriaRegia(canvas, p.translate(-12, 0), 18, n.toDouble());
        _vitoriaRegia(canvas, p.translate(14, 18), 20, n + 3.0);
        _flor(canvas, p.translate(14, 12), 13);
      default:
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(
            p.translate(i * 9.0 - 9, -i * 13.0),
            4.0 + i * 2,
            _bolha,
          );
        }
        _vitoriaRegia(canvas, p.translate(0, 26), 15, n.toDouble());
    }
  }

  @override
  bool shouldRepaint(TrechoTrilhaPainter old) =>
      old.n != n ||
      old.liberada != liberada ||
      old.tamNo != tamNo ||
      old.decorar != decorar ||
      old.total != total ||
      old.ligacaoAcesa != ligacaoAcesa ||
      old.acende != acende;
}

/// Plaquinha de madeira que marca o começo de cada trecho de 10 fases.
class PlacaTrecho extends StatelessWidget {
  const PlacaTrecho({super.key, required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE0A464), Color(0xFFB0703A)],
          ),
          border: Border.all(color: Cores.marrom, width: 2),
          boxShadow: const [
            BoxShadow(
              color: Color(0x660B2A5C),
              blurRadius: 4,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: TextoContorno(
          texto,
          tamanho: 14,
          contorno: Cores.marrom,
          maxLinhas: 1,
        ),
      ),
      Container(
        width: 6,
        height: 14,
        decoration: const BoxDecoration(
          color: Color(0xFF8A5528),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(3)),
        ),
      ),
    ],
  );
}

enum EstadoNo { vencida, atual, bloqueada }

/// Nó redondo 3D da trilha. A fase atual pulsa com um anel de brilho; a
/// bloqueada treme ao toque e não abre nada.
class NoFase extends StatefulWidget {
  const NoFase({
    super.key,
    required this.numero,
    required this.estado,
    required this.estrelas,
    required this.rotulo,
    required this.aoTocar,
    this.selo,
    this.cadeado = true,
  });

  final int numero, estrelas;
  final EstadoNo estado;
  final String rotulo;
  final VoidCallback aoTocar;

  /// Iconezinho do tipo da fase (filhote, lodo, fruta), no canto do nó.
  final Widget? selo;

  /// Mostra o cadeadinho no canto do nó bloqueado. A comemoração de avanço
  /// desliga para desenhar o cadeado que balança, abre e cai.
  final bool cadeado;

  static double tamanho(EstadoNo e) => switch (e) {
    EstadoNo.atual => 84,
    EstadoNo.vencida => 68,
    EstadoNo.bloqueada => 62,
  };

  @override
  State<NoFase> createState() => _NoFaseState();
}

class _NoFaseState extends State<NoFase> with TickerProviderStateMixin {
  AnimationController? _pulso, _treme;

  bool get _bloqueada => widget.estado == EstadoNo.bloqueada;

  void _ajustaPulso() {
    final deve = widget.estado == EstadoNo.atual && Kit.anima(context);
    if (deve && _pulso == null) {
      _pulso = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1000),
      )..repeat(reverse: true);
    } else if (!deve && _pulso != null) {
      _pulso!.dispose();
      _pulso = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustaPulso();
  }

  @override
  void didUpdateWidget(NoFase old) {
    super.didUpdateWidget(old);
    if (old.estado != widget.estado) _ajustaPulso();
  }

  @override
  void dispose() {
    _pulso?.dispose();
    _treme?.dispose();
    super.dispose();
  }

  void _toca() {
    if (_bloqueada) {
      final t = _treme ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 420),
      );
      t.forward(from: 0);
      setState(() {});
      return;
    }
    widget.aoTocar();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.estado;
    final s = NoFase.tamanho(e);
    final (claro, base, escuro, contorno) = switch (e) {
      EstadoNo.vencida => (
        const Color(0xFF9BF06A),
        Cores.verde,
        Cores.verdeEscuro,
        const Color(0xFF1C5E12),
      ),
      EstadoNo.atual => (
        const Color(0xFFFFE58A),
        Cores.ouro,
        Cores.ouroEscuro,
        Cores.marrom,
      ),
      EstadoNo.bloqueada => (
        const Color(0xFFC4D3E4),
        const Color(0xFF8FA6C0),
        const Color(0xFF5D7390),
        const Color(0xFF34465E),
      ),
    };
    final conteudo = _bloqueada
        ? TextoContorno(
            '${widget.numero}',
            tamanho: 22,
            cor: const Color(0xFFDCE6F2),
            contorno: contorno.withValues(alpha: 0.75),
            maxLinhas: 1,
          )
        : TextoContorno(
            '${widget.numero}',
            tamanho: e == EstadoNo.atual ? 32 : 26,
            contorno: contorno,
            maxLinhas: 1,
          );
    Widget botao = SizedBox(
      width: s,
      height: s + 5,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 5,
            height: s,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: escuro,
                border: Border.all(
                  color: Cores.contorno.withValues(alpha: 0.55),
                  width: 1.5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x590B2A5C),
                    blurRadius: 6,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: s,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [claro, base, base],
                  stops: const [0, 0.55, 1],
                ),
                border: Border.all(
                  color: e == EstadoNo.atual
                      ? Colors.white
                      : Cores.contorno.withValues(alpha: 0.55),
                  width: e == EstadoNo.atual ? 3 : 1.5,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    left: s * 0.2,
                    right: s * 0.2,
                    top: s * 0.07,
                    height: s * 0.36,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(s),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.55),
                            Colors.white.withValues(alpha: 0.08),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Center(child: conteudo),
                ],
              ),
            ),
          ),
          if (widget.selo != null)
            Positioned(right: -6, top: -6, child: widget.selo!),
          if (_bloqueada && widget.cadeado)
            const Positioned(right: -5, bottom: -3, child: SeloCadeado()),
        ],
      ),
    );
    final pulso = _pulso, treme = _treme;
    if (pulso != null) {
      botao = AnimatedBuilder(
        animation: pulso,
        builder: (_, filho) {
          final k = Curves.easeInOut.transform(pulso.value);
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Anel de brilho que respira.
              Positioned(
                left: -s * 0.3,
                right: -s * 0.3,
                top: -s * 0.3,
                bottom: -s * 0.3,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFFFFF1B0)
                              .withValues(alpha: 0.55 + 0.35 * k),
                          const Color(0x00FFE07A),
                        ],
                        stops: const [0.45, 1],
                      ),
                    ),
                  ),
                ),
              ),
              Transform.scale(scale: 1 + 0.05 * k, child: filho),
            ],
          );
        },
        child: botao,
      );
    } else if (e == EstadoNo.atual) {
      botao = DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Color(0xAAFFF1B0), blurRadius: 18)],
        ),
        child: botao,
      );
    }
    if (treme != null) {
      botao = AnimatedBuilder(
        animation: treme,
        builder: (_, filho) {
          final t = treme.value;
          return Transform.translate(
            offset: Offset(sin(t * pi * 7) * 7 * (1 - t), 0),
            child: filho,
          );
        },
        child: botao,
      );
    }
    return Semantics(
      button: true,
      enabled: !_bloqueada,
      label: widget.rotulo,
      excludeSemantics: true,
      onTap: _bloqueada ? null : widget.aoTocar,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toca,
        child: botao,
      ),
    );
  }
}

/// Três estrelinhas em arco sob um nó vencido.
class ArcoEstrelas extends StatelessWidget {
  const ArcoEstrelas({super.key, required this.estrelas, this.tamanho = 19});
  final int estrelas;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    final t = tamanho;
    return SizedBox(
      width: t * 3.1,
      height: t * 1.35,
      child: Stack(
        children: [
          for (var i = 0; i < 3; i++)
            Positioned(
              left: i * t * 1.05,
              top: i == 1 ? t * 0.3 : 0,
              child: Transform.rotate(
                angle: (i - 1) * 0.3,
                child: i < estrelas
                    ? EstrelaCapi(tamanho: t)
                    : EstrelaVazia(tamanho: t),
              ),
            ),
        ],
      ),
    );
  }
}

/// Vaga de estrela ainda não ganha: miolo claro com contorno escuro, bem
/// visível como convite a rejogar.
class EstrelaVazia extends StatelessWidget {
  const EstrelaVazia({super.key, required this.tamanho});
  final double tamanho;

  static const _borda = ColorFilter.mode(Color(0xB30B2A5C), BlendMode.srcIn);
  static const _miolo = ColorFilter.mode(Color(0xD9E8F2FC), BlendMode.srcIn);

  @override
  Widget build(BuildContext context) {
    Widget img(double t) => Image.asset(
      'assets/ui/estrela.webp',
      width: t,
      height: t,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );
    return SizedBox(
      width: tamanho,
      height: tamanho,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ColorFiltered(colorFilter: _borda, child: img(tamanho)),
          ColorFiltered(colorFilter: _miolo, child: img(tamanho * 0.7)),
        ],
      ),
    );
  }
}

/// Cadeadinho redondo no canto do nó bloqueado.
class SeloCadeado extends StatelessWidget {
  const SeloCadeado({super.key, this.aberto = false});
  final bool aberto;

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF7D8EA6), Color(0xFF465870)],
      ),
      border: Border.all(color: Colors.white, width: 1.8),
      boxShadow: const [
        BoxShadow(color: Color(0x660B2A5C), offset: Offset(0, 2)),
      ],
    ),
    child: Icon(
      aberto ? Icons.lock_open_rounded : Icons.lock_rounded,
      size: 14,
      color: Colors.white,
    ),
  );
}
