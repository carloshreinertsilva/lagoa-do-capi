import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../services/sons.dart';
import 'palette.dart';

export 'kit_compra.dart';

/// Kit visual do CapiMatch!: botões 3D, painéis "vidro oceano", fitas de
/// título, cenários animados e celebrações. Todas as telas usam estes
/// componentes para falar a mesma língua visual.
abstract final class Kit {
  /// Liga ou desliga as animações contínuas (respiro, flutuar, cenário,
  /// confete, entradas). Os testes de widget desligam para o
  /// `pumpAndSettle` não esperar para sempre.
  static bool animacoesLigadas = true;

  /// Sombras desfocadas dos painéis e botões. A qualidade gráfica automática
  /// desliga em aparelho que engasga.
  static bool sombrasLigadas = true;

  /// Animações valem só se o kit e o sistema (acessibilidade) permitirem.
  static bool anima(BuildContext context) =>
      animacoesLigadas &&
      !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
}

// ---------------------------------------------------------------------------
// Botões
// ---------------------------------------------------------------------------

enum EstiloBotao { verde, ouro, azul, vermelho, neutro }

/// Cores de cada estilo: topo claro, base, lábio escuro e o texto.
class _Tom {
  const _Tom(this.claro, this.base, this.escuro, this.texto, this.contorno);
  final Color claro, base, escuro, texto;

  /// Contorno do texto; nulo = texto sem contorno.
  final Color? contorno;
}

_Tom _tom(EstiloBotao e) => switch (e) {
  EstiloBotao.verde => const _Tom(
    Color(0xFF9BF06A),
    Cores.verde,
    Cores.verdeEscuro,
    Colors.white,
    Color(0xFF1C5E12),
  ),
  EstiloBotao.ouro => const _Tom(
    Color(0xFFFFE58A),
    Cores.ouro,
    Cores.ouroEscuro,
    Cores.marrom,
    null,
  ),
  EstiloBotao.azul => const _Tom(
    Color(0xFF8ADBFF),
    Cores.azulBotao,
    Cores.azulBotaoEscuro,
    Colors.white,
    Cores.contorno,
  ),
  EstiloBotao.vermelho => const _Tom(
    Color(0xFFFF9497),
    Cores.vermelho,
    Cores.vermelhoEscuro,
    Colors.white,
    Color(0xFF6E1219),
  ),
  EstiloBotao.neutro => const _Tom(
    Color(0xFFF3F9FF),
    Color(0xFFBCD6EE),
    Color(0xFF7B9CC2),
    Colors.white,
    Cores.contorno,
  ),
};

/// Matriz que tira ~80% da saturação (botão desabilitado).
const _cinza = ColorFilter.matrix(<double>[
  0.45, 0.46, 0.09, 0, 0, //
  0.17, 0.74, 0.09, 0, 0, //
  0.17, 0.46, 0.37, 0, 0, //
  0, 0, 0, 1, 0, //
]);

const _labio = 5.0;
const _descida = 4.0;

/// Corpo 3D compartilhado pelos botões: lábio escuro embaixo, face com
/// degradê, brilho branco na metade de cima e contorno fino.
Widget _corpo3D({
  required _Tom tom,
  required double largura,
  required double altura,
  required double raio,
  required double apertado,
  required Widget conteudo,
  bool circulo = false,
}) {
  final borda = circulo
      ? null
      : BorderRadius.circular(raio.clamp(0, altura / 2));
  final forma = circulo ? BoxShape.circle : BoxShape.rectangle;
  final desce = _descida * apertado;
  return SizedBox(
    width: largura,
    height: altura + _labio,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        // Lábio: a "espessura" do botão.
        Positioned(
          left: 0,
          right: 0,
          top: _labio,
          height: altura,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: tom.escuro,
              shape: forma,
              borderRadius: borda,
              border: Border.all(
                color: Cores.contorno.withValues(alpha: 0.55),
                width: 1.5,
              ),
              boxShadow: Kit.sombrasLigadas
                  ? [
                      BoxShadow(
                        color: Cores.contorno.withValues(
                          alpha: 0.35 * (1 - apertado),
                        ),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
          ),
        ),
        // Face.
        Positioned(
          left: 0,
          right: 0,
          top: desce,
          height: altura,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: forma,
              borderRadius: borda,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [tom.claro, tom.base, tom.base],
                stops: const [0, 0.55, 1],
              ),
              border: Border.all(
                color: Cores.contorno.withValues(alpha: 0.55),
                width: 1.5,
              ),
            ),
            child: Stack(
              children: [
                // Brilho na metade de cima.
                Positioned(
                  left: circulo ? altura * 0.2 : min(raio * 0.6, largura * 0.1),
                  right: circulo
                      ? altura * 0.2
                      : min(raio * 0.6, largura * 0.1),
                  top: altura * 0.07,
                  height: altura * 0.38,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(altura * 0.2),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: 0.55),
                          Colors.white.withValues(alpha: 0.12),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(child: Center(child: conteudo)),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Mistura de estado para botões apertáveis: desce, solta com mola e respira.
mixin _Apertavel<T extends StatefulWidget>
    on State<T>, TickerProviderStateMixin<T> {
  late final AnimationController _aperto = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 80),
    reverseDuration: const Duration(milliseconds: 260),
  );
  late final Animation<double> _curvaAperto = CurvedAnimation(
    parent: _aperto,
    curve: Curves.easeOut,
    reverseCurve: Curves.elasticIn,
  );
  AnimationController? _pulso;

  bool get _ativo;
  bool get _querPulsar => false;

  void _atualizaPulso() {
    final deve = _querPulsar && _ativo && Kit.anima(context);
    if (deve && _pulso == null) {
      _pulso = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1100),
      )..repeat(reverse: true);
    } else if (!deve && _pulso != null) {
      _pulso!.dispose();
      _pulso = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _atualizaPulso();
  }

  @override
  void dispose() {
    _aperto.dispose();
    _pulso?.dispose();
    super.dispose();
  }

  void _desce() {
    if (_ativo) _aperto.forward();
  }

  void _sobe() {
    if (_aperto.value > 0 || _aperto.isAnimating) _aperto.reverse();
  }

  Listenable get _ouvintes =>
      Listenable.merge([_aperto, if (_pulso != null) _pulso]);

  double get _escalaPulso =>
      _pulso == null ? 1 : 1 + 0.04 * Curves.easeInOut.transform(_pulso!.value);

  Widget _toque({
    required VoidCallback? aoTocar,
    required String rotulo,
    required Widget Function(double apertado) desenho,
  }) {
    final ativo = aoTocar != null;
    final toca = aoTocar == null
        ? null
        : () {
            Sons.toca('click.wav', volume: 0.5);
            aoTocar();
          };
    Widget corpo = AnimatedBuilder(
      animation: _ouvintes,
      builder: (_, _) => Transform.scale(
        scale: _escalaPulso,
        child: desenho(_curvaAperto.value.clamp(-0.4, 1.0)),
      ),
    );
    if (!ativo) {
      corpo = Opacity(
        opacity: 0.55,
        child: ColorFiltered(colorFilter: _cinza, child: corpo),
      );
    }
    return Semantics(
      button: true,
      enabled: ativo,
      label: rotulo,
      excludeSemantics: true,
      onTap: toca,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: ativo ? (_) => _desce() : null,
        onTapUp: ativo ? (_) => _sobe() : null,
        onTapCancel: ativo ? _sobe : null,
        onTap: toca,
        child: corpo,
      ),
    );
  }
}

/// Botão principal do jogo: gordinho, em 3D, com lábio e brilho.
class BotaoCapi extends StatefulWidget {
  const BotaoCapi({
    super.key,
    required this.texto,
    required this.aoTocar,
    this.estilo = EstiloBotao.verde,
    this.icone,
    this.prefixo,
    this.altura = 58,
    this.largura,
    this.tamanhoTexto = 22,
    this.rotulo,
    this.pulsar = false,
  });

  final String texto;
  final VoidCallback? aoTocar;
  final EstiloBotao estilo;
  final IconData? icone;

  /// Widget antes do texto (ex.: uma imagem); tem prioridade sobre [icone].
  final Widget? prefixo;
  final double altura;

  /// Nulo = ocupa a largura disponível.
  final double? largura;
  final double tamanhoTexto;

  /// Rótulo de acessibilidade; padrão = [texto].
  final String? rotulo;

  /// Respiro suave de escala para chamar atenção.
  final bool pulsar;

  @override
  State<BotaoCapi> createState() => _BotaoCapiState();
}

class _BotaoCapiState extends State<BotaoCapi>
    with TickerProviderStateMixin, _Apertavel {
  @override
  bool get _ativo => widget.aoTocar != null;
  @override
  bool get _querPulsar => widget.pulsar;

  @override
  void didUpdateWidget(BotaoCapi old) {
    super.didUpdateWidget(old);
    if (old.pulsar != widget.pulsar ||
        (old.aoTocar == null) != (widget.aoTocar == null)) {
      _atualizaPulso();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tom = _tom(widget.estilo);
    final t = widget.tamanhoTexto;
    final texto = tom.contorno == null
        ? Text(
            widget.texto,
            maxLines: 1,
            style: TextStyle(
              fontFamily: 'Lilita',
              fontSize: t,
              color: tom.texto,
              height: 1.1,
              shadows: [
                Shadow(
                  color: Colors.white.withValues(alpha: 0.6),
                  offset: const Offset(0, 1),
                ),
              ],
            ),
          )
        : TextoContorno(
            widget.texto,
            tamanho: t,
            cor: tom.texto,
            contorno: tom.contorno!,
            maxLinhas: 1,
          );
    final antes =
        widget.prefixo ??
        (widget.icone == null
            ? null
            : _IconeContorno(
                widget.icone!,
                tamanho: t * 1.15,
                cor: tom.texto,
                contorno: tom.contorno,
              ));
    final conteudo = Padding(
      padding: EdgeInsets.symmetric(horizontal: widget.altura * 0.32),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (antes != null) ...[antes, SizedBox(width: t * 0.35)],
            texto,
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, c) {
        final largura =
            widget.largura ??
            (c.hasBoundedWidth ? c.maxWidth : widget.altura * 3);
        return _toque(
          aoTocar: widget.aoTocar,
          rotulo: widget.rotulo ?? widget.texto,
          desenho: (k) => _corpo3D(
            tom: tom,
            largura: largura,
            altura: widget.altura,
            raio: widget.altura * 0.36,
            apertado: k,
            conteudo: conteudo,
          ),
        );
      },
    );
  }
}

/// Botão circular com ícone (pausa, voltar, ajustes...).
class BotaoRedondo extends StatefulWidget {
  const BotaoRedondo({
    super.key,
    required this.icone,
    required this.aoTocar,
    required this.rotulo,
    this.tamanho = 48,
    this.estilo = EstiloBotao.azul,
  });

  final IconData icone;
  final VoidCallback? aoTocar;
  final String rotulo;
  final double tamanho;
  final EstiloBotao estilo;

  @override
  State<BotaoRedondo> createState() => _BotaoRedondoState();
}

class _BotaoRedondoState extends State<BotaoRedondo>
    with TickerProviderStateMixin, _Apertavel {
  @override
  bool get _ativo => widget.aoTocar != null;

  @override
  Widget build(BuildContext context) {
    final tom = _tom(widget.estilo);
    final s = widget.tamanho;
    return _toque(
      aoTocar: widget.aoTocar,
      rotulo: widget.rotulo,
      desenho: (k) => _corpo3D(
        tom: tom,
        largura: s,
        altura: s,
        raio: s / 2,
        apertado: k,
        circulo: true,
        conteudo: _IconeContorno(
          widget.icone,
          tamanho: s * 0.56,
          cor: tom.texto,
          contorno: tom.contorno,
        ),
      ),
    );
  }
}

/// Ícone com uma sombra escura curta, para não sumir na face clara.
class _IconeContorno extends StatelessWidget {
  const _IconeContorno(
    this.icone, {
    required this.tamanho,
    required this.cor,
    this.contorno,
  });
  final IconData icone;
  final double tamanho;
  final Color cor;
  final Color? contorno;

  @override
  Widget build(BuildContext context) => Icon(
    icone,
    size: tamanho,
    color: cor,
    shadows: [
      Shadow(
        color: (contorno ?? Colors.white).withValues(alpha: 0.85),
        offset: Offset(0, tamanho * 0.06),
        blurRadius: tamanho * 0.08,
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Texto
// ---------------------------------------------------------------------------

/// Texto de jogo: Lilita branca com traço grosso por baixo e sombra curta.
class TextoContorno extends StatelessWidget {
  const TextoContorno(
    this.texto, {
    super.key,
    required this.tamanho,
    this.cor = Colors.white,
    this.contorno = Cores.contorno,
    this.espessura,
    this.alinhamento,
    this.maxLinhas,
    this.familia = 'Lilita',
  });

  final String texto;
  final double tamanho;
  final Color cor;

  /// Cor do traço e da sombra; nulo = só o preenchimento (texto escuro: uma
  /// sombra da mesma cor engole o pingo do "i").
  final Color? contorno;

  /// Largura do traço; padrão = tamanho * 0.16.
  final double? espessura;
  final TextAlign? alinhamento;
  final int? maxLinhas;
  final String familia;

  @override
  Widget build(BuildContext context) {
    // Mesmo estilo nas duas camadas, já mesclado ao padrão do contexto,
    // para o traço casar letra a letra com o preenchimento.
    final base = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontFamily: familia,
        fontSize: tamanho,
        height: 1.1,
        letterSpacing: 0,
        decoration: TextDecoration.none,
      ),
    );
    final contorno = this.contorno;
    final cheio = Text(
      texto,
      textAlign: alinhamento,
      maxLines: maxLinhas,
      style: base.copyWith(color: cor),
    );
    if (contorno == null) return cheio;
    final traco = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = espessura ?? tamanho * 0.16
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = contorno;
    return Stack(
      children: [
        // O de baixo (RichText, fora da semântica e dos `find.text` dos
        // testes) leva o traço e a sombra; o de cima, o preenchimento.
        ExcludeSemantics(
          child: RichText(
            textAlign: alinhamento ?? TextAlign.start,
            maxLines: maxLinhas,
            textScaler: MediaQuery.textScalerOf(context),
            text: TextSpan(
              text: texto,
              style: base.copyWith(
                foreground: traco,
                shadows: [
                  Shadow(color: contorno, offset: Offset(0, tamanho * 0.09)),
                ],
              ),
            ),
          ),
        ),
        cheio,
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Painéis, fitas e cartões
// ---------------------------------------------------------------------------

/// Painel "vidro oceano" (ou creme, com [claro]).
class PainelCapi extends StatelessWidget {
  const PainelCapi({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.raio = 20,
    this.claro = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final double raio;
  final bool claro;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(raio);
    final decoracao = claro
        ? BoxDecoration(
            borderRadius: r,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFFBEE), Cores.creme],
            ),
            border: Border.all(color: Cores.ouroEscuro, width: 2.5),
            boxShadow: Kit.sombrasLigadas ? _sombraPainel : null,
          )
        : BoxDecoration(
            borderRadius: r,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Cores.painel2.withValues(alpha: 0.92),
                Cores.painel.withValues(alpha: 0.92),
              ],
            ),
            border: Border.all(
              color: Cores.borda.withValues(alpha: 0.7),
              width: 2.5,
            ),
            boxShadow: Kit.sombrasLigadas ? _sombraPainel : null,
          );
    return DecoratedBox(
      decoration: decoracao,
      child: Stack(
        children: [
          // Brilho interno no topo (desenhado antes do conteúdo).
          Positioned(
            left: raio * 0.5,
            right: raio * 0.5,
            top: 3,
            height: raio * 1.4,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(raio * 0.7),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: claro ? 0.7 : 0.2),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

final _sombraPainel = [
  BoxShadow(
    color: Cores.contorno.withValues(alpha: 0.4),
    blurRadius: 16,
    offset: const Offset(0, 6),
  ),
];

/// Fita de título com as pontas dobradas para trás.
class FaixaTitulo extends StatelessWidget {
  const FaixaTitulo(
    this.texto, {
    super.key,
    this.estilo = EstiloBotao.vermelho,
    this.tamanho = 26,
  });

  final String texto;
  final EstiloBotao estilo;
  final double tamanho;

  /// Altura total da fita para um dado tamanho de texto.
  static double alturaPara(double tamanho) => tamanho * 1.9;

  @override
  Widget build(BuildContext context) {
    final tom = _tom(estilo);
    final h = alturaPara(tamanho);
    final recuo = h * 0.42;
    return Semantics(
      header: true,
      label: texto,
      excludeSemantics: true,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _FaixaPainter(tom),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              recuo + tamanho * 0.5,
              0,
              recuo + tamanho * 0.5,
              h * 0.22,
            ),
            child: SizedBox(
              height: h * 0.78,
              child: Center(
                widthFactor: 1,
                child: TextoContorno(
                  texto,
                  tamanho: tamanho,
                  cor: tom.texto,
                  contorno: tom.contorno,
                  maxLinhas: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FaixaPainter extends CustomPainter {
  _FaixaPainter(this.tom)
    : _ponta = Paint()..color = tom.escuro,
      _dobra = Paint()..color = Color.lerp(tom.escuro, Colors.black, 0.35)!,
      _traco = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round
        ..color = Cores.contorno.withValues(alpha: 0.6),
      _sombra = Paint()..color = Cores.contorno.withValues(alpha: 0.3);

  final _Tom tom;
  final Paint _ponta, _dobra, _traco, _sombra;
  final Paint _corpo = Paint();
  final Paint _brilho = Paint();
  final Path _pontas = Path(), _dobras = Path();
  Size? _tamanho;
  RRect _rr = RRect.zero, _rrBrilho = RRect.zero;

  void _monta(Size s) {
    final w = s.width, h = s.height;
    final recuo = h * 0.42, alto = h * 0.78, aba = h * 0.28;
    _pontas
      ..reset()
      // Ponta esquerda (rabo de andorinha).
      ..moveTo(recuo + aba, h * 0.22)
      ..lineTo(0, h * 0.22)
      ..lineTo(h * 0.2, h * 0.61)
      ..lineTo(0, h)
      ..lineTo(recuo + aba, h)
      ..close()
      // Ponta direita.
      ..moveTo(w - recuo - aba, h * 0.22)
      ..lineTo(w, h * 0.22)
      ..lineTo(w - h * 0.2, h * 0.61)
      ..lineTo(w, h)
      ..lineTo(w - recuo - aba, h)
      ..close();
    _dobras
      ..reset()
      ..moveTo(recuo, alto)
      ..lineTo(recuo + aba, alto)
      ..lineTo(recuo + aba, h)
      ..close()
      ..moveTo(w - recuo, alto)
      ..lineTo(w - recuo - aba, alto)
      ..lineTo(w - recuo - aba, h)
      ..close();
    _rr = RRect.fromLTRBR(recuo, 0, w - recuo, alto, Radius.circular(h * 0.2));
    _rrBrilho = RRect.fromLTRBR(
      recuo + h * 0.2,
      h * 0.06,
      w - recuo - h * 0.2,
      alto * 0.45,
      Radius.circular(h * 0.15),
    );
    _corpo.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [tom.claro, tom.base, tom.base],
      stops: const [0, 0.6, 1],
    ).createShader(_rr.outerRect);
    _brilho.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.white.withValues(alpha: 0.5),
        Colors.white.withValues(alpha: 0.05),
      ],
    ).createShader(_rrBrilho.outerRect);
    _tamanho = s;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (_tamanho != size) _monta(size);
    canvas
      ..save()
      ..translate(0, 3)
      ..drawPath(_pontas, _sombra)
      ..drawRRect(_rr, _sombra)
      ..restore()
      ..drawPath(_pontas, _ponta)
      ..drawPath(_pontas, _traco)
      ..drawPath(_dobras, _dobra)
      ..drawRRect(_rr, _corpo)
      ..drawRRect(_rrBrilho, _brilho)
      ..drawRRect(_rr, _traco);
  }

  @override
  bool shouldRepaint(_FaixaPainter old) => old.tom != tom;
}

/// Cartão modal padrão: painel com a fita de título meio para fora do topo.
/// Entra com um pulinho de escala. Não inclui o véu escuro (veja [veu]).
class CartaoCapi extends StatelessWidget {
  const CartaoCapi({
    super.key,
    required this.filhos,
    this.titulo,
    this.estiloTitulo = EstiloBotao.vermelho,
    this.largura = 330,
  });

  final List<Widget> filhos;
  final String? titulo;
  final EstiloBotao estiloTitulo;
  final double largura;

  static const _tamFaixa = 26.0;

  @override
  Widget build(BuildContext context) {
    final hFaixa = FaixaTitulo.alturaPara(_tamFaixa);
    final temTitulo = titulo != null;
    final cartao = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: largura),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.only(top: temTitulo ? hFaixa * 0.5 : 0),
            child: PainelCapi(
              raio: 26,
              padding: EdgeInsets.fromLTRB(
                18,
                temTitulo ? hFaixa * 0.5 + 12 : 18,
                18,
                18,
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: filhos),
            ),
          ),
          if (temTitulo)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: largura - 8),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: FaixaTitulo(
                      titulo!,
                      estilo: estiloTitulo,
                      tamanho: _tamFaixa,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (!Kit.anima(context)) return cartao;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      builder: (_, k, filho) => Opacity(
        opacity: Curves.easeOut.transform(k),
        child: Transform.scale(
          scale: 0.7 + 0.3 * Curves.easeOutBack.transform(k),
          child: filho,
        ),
      ),
      child: cartao,
    );
  }
}

/// Estrela 3D; apagada vira silhueta azul-escura translúcida.
class EstrelaCapi extends StatelessWidget {
  const EstrelaCapi({super.key, required this.tamanho, this.acesa = true});
  final double tamanho;
  final bool acesa;

  static const _apagada = ColorFilter.mode(Color(0x800B2A5C), BlendMode.srcIn);

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(
      'assets/ui/estrela.webp',
      width: tamanho,
      height: tamanho,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );
    return acesa ? img : ColorFiltered(colorFilter: _apagada, child: img);
  }
}

// ---------------------------------------------------------------------------
// Cenários
// ---------------------------------------------------------------------------

enum Cena { lagoa, submersa }

/// Cenário ilustrado em tela cheia com uma camada animada leve por cima:
/// bolhas e raios de sol debaixo d'água; cintilações na lagoa.
class FundoCena extends StatefulWidget {
  const FundoCena({
    super.key,
    required this.cena,
    required this.child,
    this.animado = true,
    this.escurecer = 0,
  });

  final Cena cena;
  final Widget child;
  final bool animado;

  /// 0..1: véu azul-escuro para dar contraste ao conteúdo.
  final double escurecer;

  @override
  State<FundoCena> createState() => _FundoCenaState();
}

class _FundoCenaState extends State<FundoCena>
    with SingleTickerProviderStateMixin {
  final _tempo = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(
    (d) => _tempo.value = d.inMicroseconds / 1e6,
  );

  void _ajusta() {
    final deve = widget.animado && Kit.anima(context);
    if (deve && !_ticker.isActive) {
      _ticker.start();
    } else if (!deve && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajusta();
  }

  @override
  void didUpdateWidget(FundoCena old) {
    super.didUpdateWidget(old);
    _ajusta();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tempo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final submersa = widget.cena == Cena.submersa;
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Cores.fundoMeio),
        Image.asset(
          submersa ? 'assets/fundos/submersa.webp' : 'assets/fundos/lagoa.webp',
          fit: BoxFit.cover,
          alignment: submersa ? Alignment.topCenter : Alignment.center,
          gaplessPlayback: true,
          excludeFromSemantics: true,
        ),
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: submersa
                  ? _SubmersaPainter(_tempo)
                  : _LagoaBrilhoPainter(_tempo),
            ),
          ),
        ),
        if (widget.escurecer > 0)
          IgnorePointer(
            child: ColoredBox(
              color: Cores.contorno.withValues(
                alpha: widget.escurecer.clamp(0.0, 1.0),
              ),
            ),
          ),
        widget.child,
      ],
    );
  }
}

/// Partícula do cenário: tudo sorteado uma vez, com semente fixa.
class _Particula {
  _Particula(Random r)
    : x = r.nextDouble(),
      y = r.nextDouble(),
      vel = 0.03 + r.nextDouble() * 0.05,
      raio = 2.5 + r.nextDouble() * 5.5,
      fase = r.nextDouble() * pi * 2,
      freq = 0.6 + r.nextDouble() * 1.2;
  final double x, y, vel, raio, fase, freq;
}

final _bolhas = () {
  final r = Random(11);
  return List.generate(14, (_) => _Particula(r), growable: false);
}();

final _brilhos = () {
  final r = Random(23);
  return List.generate(10, (_) => _Particula(r), growable: false);
}();

class _SubmersaPainter extends CustomPainter {
  _SubmersaPainter(this.tempo) : super(repaint: tempo);
  final ValueNotifier<double> tempo;

  static final _aro = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.3
    ..color = const Color(0x99FFFFFF);
  static final _miolo = Paint()..color = const Color(0x22BFF3FF);
  static final _reflexo = Paint()..color = const Color(0xCCFFFFFF);
  static final _raio = Paint()..blendMode = BlendMode.plus;
  static final _faixas = List.generate(3, (_) => Path(), growable: false);
  static Size? _tamanho;

  static void _monta(Size s) {
    // Três faixas inclinadas, largas em cima e afinando para baixo.
    for (var i = 0; i < 3; i++) {
      final x = s.width * (0.18 + i * 0.3);
      final l = s.width * (0.09 + 0.03 * i);
      _faixas[i]
        ..reset()
        ..moveTo(x - l, 0)
        ..lineTo(x + l, 0)
        ..lineTo(x + l * 0.4 + s.width * 0.28, s.height * 0.85)
        ..lineTo(x - l * 0.4 + s.width * 0.28, s.height * 0.85)
        ..close();
    }
    _raio.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0x40FFFFFF), Color(0x00FFFFFF)],
    ).createShader(Offset.zero & s);
    _tamanho = s;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (_tamanho != size) _monta(size);
    final t = tempo.value;
    for (var i = 0; i < 3; i++) {
      final a = 0.55 + 0.45 * sin(t * (0.35 + i * 0.12) + i * 2.1);
      _raio.color = Color.fromRGBO(255, 255, 255, a);
      canvas.drawPath(_faixas[i], _raio);
    }
    for (final b in _bolhas) {
      // Sobe de baixo para cima e volta, com balanço lateral.
      final p = (b.y + t * b.vel) % 1.0;
      final y = size.height * (1.05 - p * 1.1);
      final x =
          size.width * b.x + sin(t * b.freq + b.fase) * (6 + b.raio * 1.2);
      final c = Offset(x, y);
      canvas
        ..drawCircle(c, b.raio, _miolo)
        ..drawCircle(c, b.raio, _aro)
        ..drawCircle(
          c.translate(-b.raio * 0.35, -b.raio * 0.35),
          b.raio * 0.25,
          _reflexo,
        );
    }
  }

  @override
  bool shouldRepaint(_SubmersaPainter old) => old.tempo != tempo;
}

class _LagoaBrilhoPainter extends CustomPainter {
  _LagoaBrilhoPainter(this.tempo) : super(repaint: tempo);
  final ValueNotifier<double> tempo;

  static final _linha = Paint()
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 2;
  static final _ponto = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = tempo.value;
    for (final b in _brilhos) {
      final s = sin(t * b.freq * 1.6 + b.fase);
      if (s <= 0) continue;
      final a = s * s * s;
      final c = Offset(
        size.width * (0.06 + b.x * 0.88),
        size.height * (0.56 + b.y * 0.38),
      );
      final l = (4 + b.raio) * a;
      final cor = Color.fromRGBO(255, 255, 255, 0.9 * a);
      _linha.color = cor;
      _ponto.color = cor;
      canvas
        ..drawLine(c.translate(-l, 0), c.translate(l, 0), _linha)
        ..drawLine(c.translate(0, -l * 0.7), c.translate(0, l * 0.7), _linha)
        ..drawCircle(c, 1.8 * a + 0.6, _ponto);
    }
  }

  @override
  bool shouldRepaint(_LagoaBrilhoPainter old) => old.tempo != tempo;
}

// ---------------------------------------------------------------------------
// Movimento e celebração
// ---------------------------------------------------------------------------

/// Idle de personagem: sobe e desce em seno e respira em escala.
class Flutuar extends StatefulWidget {
  const Flutuar({
    super.key,
    required this.child,
    this.amplitude = 6,
    this.periodo = const Duration(milliseconds: 2400),
    this.respiro = 0.02,
  });

  final Widget child;
  final double amplitude;
  final Duration periodo;
  final double respiro;

  @override
  State<Flutuar> createState() => _FlutuarState();
}

class _FlutuarState extends State<Flutuar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.periodo,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Kit.anima(context)) {
      if (!_c.isAnimating) _c.repeat();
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
    builder: (_, filho) {
      final a = _c.value * pi * 2;
      final r = widget.respiro;
      return Transform.translate(
        offset: Offset(0, -widget.amplitude * sin(a)),
        child: Transform.scale(
          scaleX: 1 + r * 0.6 * sin(a * 2),
          scaleY: 1 + r * sin(a * 2 + pi / 2),
          alignment: Alignment.bottomCenter,
          child: filho,
        ),
      );
    },
    child: widget.child,
  );
}

/// Chuva de confete em tela cheia, disparada uma vez ao montar.
class Confete extends StatefulWidget {
  const Confete({
    super.key,
    this.pecas = 90,
    this.duracao = const Duration(seconds: 3),
  });

  final int pecas;
  final Duration duracao;

  @override
  State<Confete> createState() => _ConfeteState();
}

class _Papel {
  _Papel(Random r, this.cor)
    : x = r.nextDouble(),
      atraso = r.nextDouble() * 0.35,
      queda = 0.55 + r.nextDouble() * 0.45,
      giro = (r.nextDouble() - 0.5) * 14,
      vira = 4 + r.nextDouble() * 8,
      balanco = 10 + r.nextDouble() * 26,
      freq = 2 + r.nextDouble() * 4,
      fase = r.nextDouble() * pi * 2,
      w = 6 + r.nextDouble() * 6,
      h = 9 + r.nextDouble() * 8;
  final Paint cor;
  final double x, atraso, queda, giro, vira, balanco, freq, fase, w, h;
}

class _ConfeteState extends State<Confete> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duracao,
  );
  static final _tintas = [
    Cores.vermelho,
    Cores.ouro,
    Cores.verde,
    Cores.azulBotao,
    const Color(0xFFFF7EC8),
    Colors.white,
  ].map((c) => Paint()..color = c).toList(growable: false);
  late final List<_Papel> _papeis = () {
    final r = Random(widget.pecas * 31 + 7);
    return List.generate(
      widget.pecas,
      (i) => _Papel(r, _tintas[i % _tintas.length]),
      growable: false,
    );
  }();
  bool _ligado = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ligado && Kit.anima(context)) {
      _ligado = true;
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ligado) return const SizedBox.shrink();
    return IgnorePointer(
      child: SizedBox.expand(
        child: RepaintBoundary(
          child: CustomPaint(painter: _ConfetePainter(_c, _papeis)),
        ),
      ),
    );
  }
}

class _ConfetePainter extends CustomPainter {
  _ConfetePainter(this.anim, this.papeis) : super(repaint: anim);
  final Animation<double> anim;
  final List<_Papel> papeis;

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value;
    if (t <= 0 || t >= 1 || size.isEmpty) return;
    for (final p in papeis) {
      final k = (t - p.atraso) / (1 - p.atraso);
      if (k <= 0) continue;
      final y = -30 + k * (size.height + 60) / p.queda * 0.75;
      if (y > size.height + 20) continue;
      final x = size.width * p.x + sin(k * p.freq * 3 + p.fase) * p.balanco;
      // Some aos poucos no fim.
      final s = cos(k * p.vira * 3 + p.fase);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(k * p.giro)
        ..scale(s.abs() < 0.15 ? 0.15 : s, 1)
        ..drawRect(
          Rect.fromCenter(center: Offset.zero, width: p.w, height: p.h),
          p.cor,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfetePainter old) => old.anim != anim;
}

/// Entrada em cascata: desliza, aparece e cresce um pouco, depois de um
/// atraso. Termina sozinha (seguro para `pumpAndSettle`).
class Entrada extends StatelessWidget {
  const Entrada({
    super.key,
    required this.child,
    this.atraso = Duration.zero,
    this.duracao = const Duration(milliseconds: 380),
    this.de = const Offset(0, 24),
  });

  final Widget child;
  final Duration atraso, duracao;
  final Offset de;

  @override
  Widget build(BuildContext context) {
    if (!Kit.anima(context)) return child;
    final total = atraso + duracao;
    final inicio = total.inMicroseconds == 0
        ? 0.0
        : atraso.inMicroseconds / total.inMicroseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(inicio, 1, curve: Curves.easeOutCubic),
      builder: (_, k, filho) => Opacity(
        opacity: k.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: de * (1 - k),
          child: Transform.scale(scale: 0.94 + 0.06 * k, child: filho),
        ),
      ),
      child: child,
    );
  }
}

/// Rota padrão: aparece com fade e um zoom leve.
Route<T> rotaCapi<T>(WidgetBuilder builder, {RouteSettings? settings}) =>
    PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (context, _, _) => builder(context),
      transitionsBuilder: (_, anim, _, filho) {
        final c = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: c,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1).animate(c),
            child: filho,
          ),
        );
      },
    );

/// Véu azul-escuro em tela cheia com o filho centralizado e rolável
/// (para cartões modais sobre o jogo). Use dentro de um [Stack].
Widget veu({required Widget child}) => Positioned.fill(
  child: ColoredBox(
    color: const Color(0xB30B2A5C),
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    ),
  ),
);
