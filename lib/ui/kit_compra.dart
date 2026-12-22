import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../services/sons.dart';
import 'kit.dart';
import 'palette.dart';

/// Cores do botão de compra: degradê de pôr do sol (rosa, laranja e ouro),
/// diferente de tudo o que existe no jogo para chamar o olho na hora.
abstract final class CoresCompra {
  static const topo = Color(0xFFFFB347);
  static const meio = Color(0xFFFF6B4A);
  static const fundo = Color(0xFFE83F8C);
  static const labio = Color(0xFF9E1F5C);
  static const contorno = Color(0xFF6B0F3C);
  static const etiqueta = Color(0xFFFFF4C2);
}

/// Botão de compra do kit: grande, com o degradê de [CoresCompra], o preço
/// numa etiqueta à direita, um reflexo que varre a face, estrelinhas que
/// piscam e um respiro de escala. Desce ao apertar como o [BotaoCapi].
///
/// Com o kit sem animações, fica parado (mas igual de grande e colorido).
class BotaoCompra extends StatefulWidget {
  const BotaoCompra({
    super.key,
    required this.texto,
    required this.aoTocar,
    this.preco,
    this.detalhe,
    this.icone,
    this.altura = 78,
    this.rotulo,
    this.estilo = EstiloCompra.compra,
    this.atrasoPulso = Duration.zero,
    this.pulsa = true,
  });

  /// Falso: sem respiro nem brilho (listas com vários botões).
  final bool pulsa;

  /// Quanto esperar antes de começar a pulsar (o painel entra primeiro).
  final Duration atrasoPulso;

  /// O que vem ("+5 jogadas").
  final String texto;

  /// Etiqueta à direita ("R$ 1,90"); nula = sem etiqueta.
  final String? preco;

  /// Linha pequena embaixo do texto.
  final String? detalhe;

  /// Imagem à esquerda (medalha da ferramenta, ícone).
  final Widget? icone;
  final double altura;
  final String? rotulo;
  final VoidCallback? aoTocar;
  final EstiloCompra estilo;

  @override
  State<BotaoCompra> createState() => _BotaoCompraState();
}

/// [compra] é o pôr do sol; [video] usa o verde do jogo, quando a opção de
/// destaque é assistir a um vídeo.
enum EstiloCompra { compra, video }

class _BotaoCompraState extends State<BotaoCompra>
    with TickerProviderStateMixin {
  static const _labio = 7.0;

  late final AnimationController _aperto = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 80),
    reverseDuration: const Duration(milliseconds: 280),
  );
  late final Animation<double> _curva = CurvedAnimation(
    parent: _aperto,
    curve: Curves.easeOut,
    reverseCurve: Curves.elasticIn,
  );

  /// Um ciclo de 2,6 s: respiro, reflexo e brilho das estrelinhas.
  AnimationController? _ciclo;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final anima = Kit.anima(context) && widget.aoTocar != null && widget.pulsa;
    if (anima && _ciclo == null) {
      final ciclo = _ciclo = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2600),
      );
      if (widget.atrasoPulso == Duration.zero) {
        ciclo.repeat();
      } else {
        _espera = Timer(widget.atrasoPulso, () {
          if (mounted && _ciclo == ciclo) ciclo.repeat();
        });
      }
    } else if (!anima && _ciclo != null) {
      _espera?.cancel();
      _ciclo!.dispose();
      _ciclo = null;
    }
  }

  Timer? _espera;

  @override
  void dispose() {
    _espera?.cancel();
    _aperto.dispose();
    _ciclo?.dispose();
    super.dispose();
  }

  void _sobe() {
    if (_aperto.value > 0 || _aperto.isAnimating) _aperto.reverse();
  }

  void _toca() {
    Sons.toca('click.wav', volume: 0.6);
    widget.aoTocar?.call();
  }

  List<Color> get _degrade => widget.estilo == EstiloCompra.video
      ? const [Color(0xFF9BF06A), Cores.verde, Color(0xFF2FA84F)]
      : const [CoresCompra.topo, CoresCompra.meio, CoresCompra.fundo];

  Color get _corLabio => widget.estilo == EstiloCompra.video
      ? Cores.verdeEscuro
      : CoresCompra.labio;

  Color get _corContorno => widget.estilo == EstiloCompra.video
      ? const Color(0xFF1C5E12)
      : CoresCompra.contorno;

  @override
  Widget build(BuildContext context) {
    final a = widget.altura;
    final raio = BorderRadius.circular(a * 0.34);
    final ativo = widget.aoTocar != null;
    // Só o texto (o preço na loja): centralizado.
    final soTexto = widget.icone == null && widget.detalhe == null;
    final conteudo = Padding(
      padding: EdgeInsets.fromLTRB(a * 0.16, 4, a * 0.12, 4),
      child: Row(
        children: [
          if (widget.icone != null) ...[
            SizedBox(width: a * 0.62, height: a * 0.62, child: widget.icone),
            SizedBox(width: a * 0.1),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: soTexto
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: soTexto ? Alignment.center : Alignment.centerLeft,
                  child: TextoContorno(
                    widget.texto,
                    tamanho: a * 0.34,
                    contorno: _corContorno,
                    maxLinhas: 1,
                  ),
                ),
                if (widget.detalhe != null)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      widget.detalhe!,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: 'Fredoka',
                        fontWeight: FontWeight.w700,
                        fontSize: a * 0.17,
                        color: Colors.white,
                        shadows: [Shadow(color: _corContorno, blurRadius: 3)],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (widget.preco != null) ...[
            const SizedBox(width: 6),
            _Etiqueta(texto: widget.preco!, altura: a * 0.52),
          ],
        ],
      ),
    );
    Widget corpo = LayoutBuilder(
      builder: (context, c) {
        final largura = c.hasBoundedWidth ? c.maxWidth : a * 4;
        return AnimatedBuilder(
          animation: Listenable.merge([_curva, ?_ciclo]),
          builder: (_, filho) {
            final t = _ciclo?.value ?? 0;
            final desce = 5 * _curva.value.clamp(-0.4, 1.0);
            final respiro = _ciclo == null ? 1.0 : 1 + 0.035 * sin(t * 2 * pi);
            return Transform.scale(
              scale: respiro,
              child: SizedBox(
                width: largura,
                height: a + _labio,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Halo colorido atrás do botão.
                    if (Kit.sombrasLigadas)
                      Positioned(
                        left: 6,
                        right: 6,
                        top: 6,
                        height: a,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: raio,
                            boxShadow: [
                              BoxShadow(
                                color: _degrade[1].withValues(
                                  alpha: 0.45 + 0.2 * sin(t * 2 * pi),
                                ),
                                blurRadius: 18,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                      ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: _labio,
                      height: a,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _corLabio,
                          borderRadius: raio,
                          border: Border.all(color: _corContorno, width: 2),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: desce,
                      height: a,
                      child: ClipRRect(
                        borderRadius: raio,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: _degrade,
                            ),
                            border: Border.all(color: _corContorno, width: 2),
                            borderRadius: raio,
                          ),
                          child: CustomPaint(
                            foregroundPainter: _BrilhoCompra(
                              t: t,
                              anima: _ciclo != null,
                            ),
                            child: filho,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
          child: conteudo,
        );
      },
    );
    if (!ativo) corpo = Opacity(opacity: 0.6, child: corpo);
    return Semantics(
      button: true,
      enabled: ativo,
      label: widget.rotulo ?? [widget.texto, ?widget.preco].join(', '),
      excludeSemantics: true,
      onTap: ativo ? _toca : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: ativo ? (_) => _aperto.forward() : null,
        onTapUp: ativo ? (_) => _sobe() : null,
        onTapCancel: ativo ? _sobe : null,
        onTap: ativo ? _toca : null,
        child: corpo,
      ),
    );
  }
}

/// A etiqueta de preço: pílula creme com o valor em marrom.
class _Etiqueta extends StatelessWidget {
  const _Etiqueta({required this.texto, required this.altura});
  final String texto;
  final double altura;

  @override
  Widget build(BuildContext context) => Container(
    height: altura,
    padding: EdgeInsets.symmetric(horizontal: altura * 0.3),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: CoresCompra.etiqueta,
      borderRadius: BorderRadius.circular(altura / 2),
      border: Border.all(color: CoresCompra.contorno, width: 2),
      boxShadow: const [
        BoxShadow(color: Color(0x556B0F3C), offset: Offset(0, 2)),
      ],
    ),
    child: Text(
      texto,
      maxLines: 1,
      style: TextStyle(
        fontFamily: 'Lilita',
        fontSize: altura * 0.48,
        color: CoresCompra.contorno,
        height: 1.05,
      ),
    ),
  );
}

/// Brilho de cima, reflexo diagonal que varre e três estrelinhas piscando.
class _BrilhoCompra extends CustomPainter {
  _BrilhoCompra({required this.t, required this.anima});
  final double t;
  final bool anima;

  static final _topo = Paint();
  static final _faixa = Paint();
  static final _estrela = Paint()..color = Colors.white;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromLTWH(s.width * 0.04, 3, s.width * 0.92, s.height * 0.4);
    _topo.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.white.withValues(alpha: 0.55),
        Colors.white.withValues(alpha: 0.05),
      ],
    ).createShader(r);
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, Radius.circular(s.height * 0.2)),
      _topo,
    );
    if (!anima) return;
    // O reflexo passa no primeiro terço do ciclo.
    final k = (t / 0.35).clamp(0.0, 1.0);
    if (k > 0 && k < 1) {
      final x = -s.height + (s.width + 2 * s.height) * k;
      final faixa = Path()
        ..moveTo(x, 0)
        ..lineTo(x + s.height * 0.45, 0)
        ..lineTo(x - s.height * 0.35, s.height)
        ..lineTo(x - s.height * 0.8, s.height)
        ..close();
      _faixa.color = Colors.white.withValues(alpha: 0.38 * sin(k * pi));
      canvas.drawPath(faixa, _faixa);
    }
    for (final (i, (fx, fy)) in const [
      (0.18, 0.22),
      (0.62, 0.18),
      (0.84, 0.72),
    ].indexed) {
      final b = sin(((t + i * 0.33) % 1) * pi);
      final tam = s.height * 0.07 * b * b;
      if (tam < 0.5) continue;
      _estrela.color = Colors.white.withValues(alpha: 0.9 * b);
      final c = Offset(s.width * fx, s.height * fy);
      final p = Path()
        ..moveTo(c.dx, c.dy - tam * 2)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + tam * 2, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + tam * 2)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - tam * 2, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - tam * 2)
        ..close();
      canvas.drawPath(p, _estrela);
    }
  }

  @override
  bool shouldRepaint(_BrilhoCompra old) => old.t != t || old.anima != anima;
}

/// "Não, obrigado": sempre visível, mas pequeno e discreto (texto sublinhado,
/// sem botão em volta). Área de toque confortável mesmo assim.
class BotaoNaoObrigado extends StatelessWidget {
  const BotaoNaoObrigado({
    super.key,
    required this.texto,
    required this.aoTocar,
  });
  final String texto;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: texto,
    excludeSemantics: true,
    onTap: aoTocar,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: aoTocar == null
          ? null
          : () {
              Sons.toca('click.wav', volume: 0.4);
              aoTocar!();
            },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40, minWidth: 120),
        child: Center(
          child: Text(
            texto,
            style: TextStyle(
              fontFamily: 'Fredoka',
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: Cores.suave.withValues(alpha: 0.85),
              decoration: TextDecoration.underline,
              decorationColor: Cores.suave.withValues(alpha: 0.6),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Entrada do painel de oferta: sobe de baixo com uma mola.
class SobeComMola extends StatelessWidget {
  const SobeComMola({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 700),
    curve: Curves.elasticOut,
    builder: (_, k, filho) => Transform.translate(
      offset: Offset(0, 90 * (1 - k)),
      child: Opacity(opacity: k.clamp(0.0, 1.0), child: filho),
    ),
    child: child,
  );
}
