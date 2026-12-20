import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/fases.dart';
import '../../core/lagoa.dart';
import '../../game/cartao_fim.dart';
import '../../l10n/idioma.dart';
import '../../ui/kit.dart';
import '../../ui/palette.dart';

/// Nomes (no plural) e arquivos das frutas, na ordem dos tipos do motor.
const nomesFruta = ['acerolas', 'cajus', 'jabuticabas', 'limões', 'cocos'];
const arquivosFruta = ['acerola', 'caju', 'jabuticaba', 'limao', 'coco'];

String imagemFruta(int tipo) => 'assets/frutas/${arquivosFruta[tipo]}.webp';

// ---------------------------------------------------------------------------
// Pequenos movimentos
// ---------------------------------------------------------------------------

/// "Quique": cresce e volta com mola sempre que [valor] muda.
class Quique extends StatefulWidget {
  const Quique({
    super.key,
    required this.valor,
    required this.child,
    this.escala = 0.3,
  });
  final Object? valor;
  final Widget child;
  final double escala;

  @override
  State<Quique> createState() => _QuiqueState();
}

class _QuiqueState extends State<Quique> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );

  @override
  void didUpdateWidget(Quique old) {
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
      // Sobe rápido e assenta com um rebote pequeno.
      final s = sin(t * pi) * (1 - t * 0.5) - 0.08 * sin(t * pi * 2) * t;
      return Transform.scale(scale: 1 + widget.escala * s, child: filho);
    },
    child: widget.child,
  );
}

/// Pulsar contínuo de escala enquanto [ligado].
class Pulso extends StatefulWidget {
  const Pulso({
    super.key,
    required this.ligado,
    required this.child,
    this.amplitude = 0.07,
    this.periodo = const Duration(milliseconds: 700),
  });
  final bool ligado;
  final Widget child;
  final double amplitude;
  final Duration periodo;

  @override
  State<Pulso> createState() => _PulsoState();
}

class _PulsoState extends State<Pulso> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.periodo,
  );

  void _ajusta() {
    final deve = widget.ligado && Kit.anima(context);
    if (deve && !_c.isAnimating) {
      _c.repeat(reverse: true);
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
  void didUpdateWidget(Pulso old) {
    super.didUpdateWidget(old);
    _ajusta();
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

/// Aparece com um "pop" (escala com mola) ao entrar na árvore.
class Pop extends StatelessWidget {
  const Pop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!Kit.anima(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.elasticOut,
      builder: (_, k, filho) => Transform.scale(scale: k, child: filho),
      child: child,
    );
  }
}

/// Selo verde de meta cumprida.
class SeloOk extends StatelessWidget {
  const SeloOk({super.key, this.tamanho = 20});
  final double tamanho;

  @override
  Widget build(BuildContext context) => Container(
    width: tamanho,
    height: tamanho,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF9BF06A), Cores.verdeEscuro],
      ),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: [
        BoxShadow(
          color: Cores.contorno.withValues(alpha: 0.5),
          blurRadius: 3,
          offset: const Offset(0, 1),
        ),
      ],
    ),
    child: Icon(Icons.check_rounded, size: tamanho * 0.72, color: Colors.white),
  );
}

// ---------------------------------------------------------------------------
// Metas da fase
// ---------------------------------------------------------------------------

enum TipoMeta { filhotes, coleta, lodo }

/// Uma meta (que não seja de pontos) com o estado atual.
class MetaFase {
  const MetaFase({
    required this.tipo,
    required this.valor,
    required this.total,
    required this.rotulo,
    required this.feita,
    this.fruta,
  });
  final TipoMeta tipo;

  /// O que aparece na ficha ("2 / 4", ou quantas faltam).
  final String valor;

  /// O tamanho da meta, para o cartão de abertura.
  final int total;
  final String rotulo;
  final bool feita;
  final int? fruta;

  Widget icone(double tam) => switch (tipo) {
    TipoMeta.filhotes => Image.asset(
      'assets/capi/filhote.webp',
      width: tam,
      height: tam,
      excludeFromSemantics: true,
    ),
    TipoMeta.coleta => Image.asset(
      imagemFruta(fruta!),
      width: tam,
      height: tam,
      excludeFromSemantics: true,
    ),
    TipoMeta.lodo => IconeLodo(tamanho: tam),
  };
}

/// As metas da fase além dos pontos. Sem [l] (antes de carregar), tudo zerado.
List<MetaFase> metasDaFase(Fase f, Lagoa? l) => [
  if (f.metaFilhotes != null)
    () {
      final m = f.metaFilhotes!;
      final r = min(l?.resgatados ?? 0, m);
      return MetaFase(
        tipo: TipoMeta.filhotes,
        valor: '$r / $m',
        total: m,
        rotulo: tr('Filhotes: {n} de {m}', {'n': r, 'm': m}),
        feita: r >= m,
      );
    }(),
  if (f.coletarTipo != null)
    () {
      final t = f.coletarTipo!, q = f.coletarQtd!;
      final faltam = max(0, q - (l == null ? 0 : l.coletadas[t]));
      return MetaFase(
        tipo: TipoMeta.coleta,
        valor: '$faltam',
        total: q,
        fruta: t,
        rotulo: tr('Coletar {fruta}: faltam {n}', {
          'fruta': tr(nomesFruta[t]),
          'n': faltam,
        }),
        feita: faltam == 0,
      );
    }(),
  if (f.limparLodo)
    () {
      final r = l?.lodoRestante ?? f.config.lodo.length;
      return MetaFase(
        tipo: TipoMeta.lodo,
        valor: '$r',
        total: f.config.lodo.length,
        rotulo: tr('Lodo restante: {n}', {'n': r}),
        feita: r == 0,
      );
    }(),
];

// ---------------------------------------------------------------------------
// Placar
// ---------------------------------------------------------------------------

/// Painel do topo: medalhão de jogadas à esquerda e fichas das metas.
class PlacarJogo extends StatelessWidget {
  const PlacarJogo({
    super.key,
    required this.fase,
    required this.lagoa,
    required this.restantes,
    this.compacto = false,
  });
  final Fase fase;
  final Lagoa? lagoa;
  final int restantes;
  final bool compacto;

  @override
  Widget build(BuildContext context) {
    final metas = metasDaFase(fase, lagoa);
    final pontos = lagoa?.pontos ?? 0;
    final medalhao = compacto ? 58.0 : 66.0;
    return PainelCapi(
      raio: 22,
      padding: const EdgeInsets.fromLTRB(8, 7, 10, 7),
      child: Row(
        children: [
          MedalhaoJogadas(restantes: restantes, tamanho: medalhao),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (fase.metaPontos != null)
                  BarraPontos(pontos: pontos, meta: fase.metaPontos!)
                else
                  _PontosSoltos(
                    pontos: pontos,
                    grande: metas.isEmpty,
                    compacto: compacto,
                  ),
                if (metas.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (final (i, m) in metas.indexed) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(child: FichaMeta(meta: m)),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Medalhão redondo com as jogadas que restam. Fica vermelho e pulsa nas
/// três últimas; quica a cada jogada.
class MedalhaoJogadas extends StatelessWidget {
  const MedalhaoJogadas({
    super.key,
    required this.restantes,
    this.tamanho = 66,
  });
  final int restantes;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    final critico = restantes <= 3;
    final t = tamanho;
    return Semantics(
      label: tr('Jogadas restantes: {n}', {'n': restantes}),
      excludeSemantics: true,
      child: Pulso(
        ligado: critico && restantes > 0,
        amplitude: 0.08,
        child: Quique(
          valor: restantes,
          child: AnimatedContainer(
            duration: Kit.anima(context)
                ? const Duration(milliseconds: 300)
                : Duration.zero,
            width: t,
            height: t,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: critico
                    ? const [
                        Color(0xFFFF9497),
                        Cores.vermelho,
                        Cores.vermelhoEscuro,
                      ]
                    : const [
                        Color(0xFF8ADBFF),
                        Cores.azulBotao,
                        Cores.azulBotaoEscuro,
                      ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.9),
                width: 3,
              ),
              boxShadow: [
                BoxShadow(
                  color: (critico ? Cores.vermelho : Cores.contorno).withValues(
                    alpha: critico ? 0.6 : 0.45,
                  ),
                  blurRadius: critico ? 14 : 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: t * 0.1),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: t * 0.5,
                    child: FittedBox(
                      child: TextoContorno('$restantes', tamanho: t * 0.44),
                    ),
                  ),
                  SizedBox(
                    height: t * 0.2,
                    child: FittedBox(
                      child: Text(
                        tr('Jogadas'),
                        style: corpo(t * 0.16)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra de pontos que enche em ouro até a meta.
class BarraPontos extends StatelessWidget {
  const BarraPontos({
    super.key,
    required this.pontos,
    required this.meta,
    this.altura = 24,
  });
  final int pontos, meta;
  final double altura;

  @override
  Widget build(BuildContext context) {
    final frac = meta <= 0 ? 1.0 : (pontos / meta).clamp(0.0, 1.0);
    final feita = pontos >= meta;
    final h = altura;
    return Semantics(
      label: tr('Pontos: {n} de {m}', {'n': milhar(pontos), 'm': milhar(meta)}),
      excludeSemantics: true,
      child: Row(
        children: [
          Quique(
            valor: pontos,
            escala: 0.25,
            child: EstrelaCapi(tamanho: h + 6),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: SizedBox(
              height: h,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Cores.contorno.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(h / 2),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(2.5),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: frac),
                        duration: Kit.anima(context)
                            ? const Duration(milliseconds: 500)
                            : Duration.zero,
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: v,
                            heightFactor: 1,
                            child: v <= 0
                                ? null
                                : DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(h),
                                      gradient: const LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Color(0xFFFFF0A8),
                                          Cores.ouro,
                                          Cores.ouroEscuro,
                                        ],
                                        stops: [0, 0.5, 1],
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: h * 0.5),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: TextoContorno(
                            '${milhar(pontos)} / ${milhar(meta)}',
                            tamanho: h * 0.62,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (feita)
                    Positioned(
                      right: -6,
                      top: -6,
                      child: Pop(child: SeloOk(tamanho: h * 0.85)),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pontos sem meta: estrela e número (grande quando é a única coisa).
class _PontosSoltos extends StatelessWidget {
  const _PontosSoltos({
    required this.pontos,
    required this.grande,
    required this.compacto,
  });
  final int pontos;
  final bool grande, compacto;

  @override
  Widget build(BuildContext context) {
    final tam = grande ? (compacto ? 26.0 : 30.0) : 18.0;
    return Semantics(
      label: tr('Pontos: {n}', {'n': milhar(pontos)}),
      excludeSemantics: true,
      child: Row(
        children: [
          Quique(
            valor: pontos,
            escala: 0.25,
            child: EstrelaCapi(tamanho: tam * 1.1),
          ),
          const SizedBox(width: 6),
          if (grande) ...[
            Text(tr('Pontos'), style: corpo(13, Cores.suave)),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: TextoContorno(
                milhar(pontos),
                tamanho: tam,
                cor: grande ? Cores.ouro : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ficha de uma meta: ícone + contador, com selo verde quando cumprida.
class FichaMeta extends StatelessWidget {
  const FichaMeta({super.key, required this.meta});
  final MetaFase meta;

  @override
  Widget build(BuildContext context) => Semantics(
    label: meta.rotulo,
    excludeSemantics: true,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: meta.feita
                ? Cores.verdeEscuro.withValues(alpha: 0.55)
                : Cores.contorno.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: (meta.feita ? const Color(0xFF9BF06A) : Cores.borda)
                  .withValues(alpha: 0.6),
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Quique(valor: meta.valor, escala: 0.3, child: meta.icone(28)),
              const SizedBox(width: 4),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Quique(
                    valor: meta.valor,
                    child: TextoContorno(meta.valor, tamanho: 19),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (meta.feita)
          const Positioned(
            right: -5,
            top: -7,
            child: Pop(child: SeloOk(tamanho: 20)),
          ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Ferramentas
// ---------------------------------------------------------------------------

const _cinza = ColorFilter.matrix(<double>[
  0.45, 0.46, 0.09, 0, 0, //
  0.17, 0.74, 0.09, 0, 0, //
  0.17, 0.46, 0.37, 0, 0, //
  0, 0, 0, 1, 0, //
]);

/// Botão redondo e gordinho de uma ferramenta, com o saldo num selo.
class BotaoFerramenta extends StatelessWidget {
  const BotaoFerramenta({
    super.key,
    required this.ferramenta,
    required this.saldo,
    required this.armada,
    required this.aoTocar,
    this.tamanho = 58,
  });
  final Ferramenta ferramenta;
  final int saldo;
  final bool armada;
  final VoidCallback aoTocar;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    final t = tamanho;
    final nome = nomeFerramenta(ferramenta);
    final ativo = saldo > 0 || armada;
    Widget botao = SizedBox(
      width: t + 8,
      height: t + 8,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 4,
            top: 4,
            width: t,
            height: t,
            child: AnimatedContainer(
              duration: Kit.anima(context)
                  ? const Duration(milliseconds: 220)
                  : Duration.zero,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: armada
                      ? const [Color(0xFFFFF0A8), Cores.ouro, Cores.ouroEscuro]
                      : [const Color(0xFF4F9BE8), Cores.painel2, Cores.painel],
                ),
                border: Border.all(
                  color: armada
                      ? Colors.white
                      : Cores.borda.withValues(alpha: 0.8),
                  width: 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: armada
                        ? Cores.ouro.withValues(alpha: 0.85)
                        : Cores.contorno.withValues(alpha: 0.5),
                    blurRadius: armada ? 18 : 6,
                    spreadRadius: armada ? 2 : 0,
                    offset: Offset(0, armada ? 0 : 3),
                  ),
                ],
              ),
              child: Padding(
                padding: EdgeInsets.all(t * 0.13),
                child: Image.asset(
                  imagemFerramenta(ferramenta),
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: Container(
              constraints: const BoxConstraints(minWidth: 22),
              height: 22,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: saldo > 0 ? Cores.vermelho : const Color(0xFF7B9CC2),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: Colors.white, width: 2),
              ),
              alignment: Alignment.center,
              child: Text(
                '$saldo',
                style: const TextStyle(
                  fontFamily: 'Lilita',
                  fontSize: 13,
                  height: 1,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (!ativo) {
      botao = Opacity(
        opacity: 0.5,
        child: ColorFiltered(colorFilter: _cinza, child: botao),
      );
    }
    return Semantics(
      button: true,
      enabled: saldo > 0,
      selected: armada,
      excludeSemantics: true,
      label: armada
          ? tr('Cancelar {f}', {'f': nome})
          : tr('Usar {f}. Disponíveis: {n}', {'f': nome, 'n': saldo}),
      onTap: aoTocar,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: aoTocar,
        child: Pulso(ligado: armada, amplitude: 0.1, child: botao),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Balão de fala, lodo e cartão de abertura
// ---------------------------------------------------------------------------

/// Balão creme com a pontinha à esquerda (apontando para o Capi).
class BalaoFala extends StatelessWidget {
  const BalaoFala({
    super.key,
    required this.child,
    this.pontaY = 22,
    this.padding = const EdgeInsets.fromLTRB(12, 9, 12, 10),
  });
  final Widget child;
  final double pontaY;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 10),
        child: PainelCapi(
          claro: true,
          raio: 18,
          padding: padding,
          child: child,
        ),
      ),
      Positioned(
        left: 0,
        top: pontaY,
        child: const CustomPaint(size: Size(14, 18), painter: _PontaPainter()),
      ),
    ],
  );
}

class _PontaPainter extends CustomPainter {
  const _PontaPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final corpo = Path()
      ..moveTo(s.width, 0)
      ..lineTo(0, s.height / 2)
      ..lineTo(s.width, s.height)
      ..close();
    canvas.drawPath(corpo, Paint()..color = const Color(0xFFFFF9E6));
    final borda = Path()
      ..moveTo(s.width - 3, 0.6)
      ..lineTo(0, s.height / 2)
      ..lineTo(s.width - 3, s.height - 0.6);
    canvas.drawPath(
      borda,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..color = Cores.ouroEscuro,
    );
  }

  @override
  bool shouldRepaint(_PontaPainter old) => false;
}

/// Ícone de lodo: uma mancha marrom-esverdeada com bolinhas.
class IconeLodo extends StatelessWidget {
  const IconeLodo({super.key, this.tamanho = 28});
  final double tamanho;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: tamanho,
    height: tamanho,
    child: CustomPaint(painter: _LodoPainter()),
  );
}

class _LodoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final mancha = Path()
      ..moveTo(w * 0.12, h * 0.62)
      ..cubicTo(w * 0.02, h * 0.3, w * 0.3, h * 0.12, w * 0.5, h * 0.2)
      ..cubicTo(w * 0.72, h * 0.06, w * 1.0, h * 0.3, w * 0.9, h * 0.6)
      ..cubicTo(w * 0.98, h * 0.88, w * 0.62, h * 0.95, w * 0.46, h * 0.86)
      ..cubicTo(w * 0.28, h * 0.96, w * 0.04, h * 0.86, w * 0.12, h * 0.62)
      ..close();
    canvas
      ..drawPath(
        mancha.shift(Offset(0, h * 0.05)),
        Paint()..color = Cores.contorno.withValues(alpha: 0.45),
      )
      ..drawPath(
        mancha,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF8FA34A), Color(0xFF5B5A26), Color(0xFF3E3A18)],
          ).createShader(Offset.zero & s),
      )
      ..drawPath(
        mancha,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1, w * 0.05)
          ..color = const Color(0xFF2B2810),
      )
      ..drawCircle(
        Offset(w * 0.36, h * 0.42),
        w * 0.07,
        Paint()..color = const Color(0xFFB9CC6A),
      )
      ..drawCircle(
        Offset(w * 0.62, h * 0.58),
        w * 0.05,
        Paint()..color = const Color(0xFFB9CC6A),
      )
      ..drawCircle(
        Offset(w * 0.33, h * 0.34),
        w * 0.035,
        Paint()..color = Colors.white.withValues(alpha: 0.7),
      );
  }

  @override
  bool shouldRepaint(_LodoPainter old) => false;
}

/// "Fase N" com o objetivo e as metas: entra, fica ~1,4 s e sai sozinho.
/// Um toque fecha antes.
class CartaoAbertura extends StatefulWidget {
  const CartaoAbertura({
    super.key,
    required this.titulo,
    required this.fase,
    required this.objetivo,
    required this.aoFechar,
  });
  final String titulo, objetivo;
  final Fase fase;
  final VoidCallback aoFechar;

  @override
  State<CartaoAbertura> createState() => _CartaoAberturaState();
}

class _CartaoAberturaState extends State<CartaoAbertura>
    with SingleTickerProviderStateMixin {
  // 300 ms de entrada, 1400 ms parado, 300 ms de saída.
  static const _total = 2000;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _total),
  );
  bool _fechou = false;

  @override
  void initState() {
    super.initState();
    _c.forward().whenCompleteOrCancel(_fecha);
  }

  void _fecha() {
    if (_fechou || !mounted) return;
    _fechou = true;
    widget.aoFechar();
  }

  @override
  void dispose() {
    // O cancelamento do controle não pode avisar a tela, que pode estar
    // saindo junto.
    _fechou = true;
    _c.dispose();
    super.dispose();
  }

  Widget _meta(Widget icone, String valor) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 46, height: 46, child: Center(child: icone)),
        const SizedBox(height: 2),
        TextoContorno(valor, tamanho: 18),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final f = widget.fase;
    final metas = <Widget>[
      if (f.metaPontos != null)
        _meta(const EstrelaCapi(tamanho: 42), milhar(f.metaPontos!)),
      for (final m in metasDaFase(f, null)) _meta(m.icone(42), '×${m.total}'),
    ];
    final cartao = CartaoCapi(
      titulo: widget.titulo,
      estiloTitulo: EstiloBotao.ouro,
      largura: 320,
      filhos: [
        Text(widget.objetivo, style: corpo(18), textAlign: TextAlign.center),
        if (metas.isNotEmpty) ...[
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: metas),
          ),
        ],
      ],
    );
    return Positioned.fill(
      child: Semantics(
        button: true,
        label: tr('Fechar'),
        onTap: _fecha,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _fecha,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, filho) {
              final ms = _c.value * _total;
              final entra = Curves.easeOut.transform((ms / 300).clamp(0, 1));
              final sai = Curves.easeIn.transform(
                ((ms - (_total - 300)) / 300).clamp(0, 1),
              );
              final a = entra * (1 - sai);
              return ColoredBox(
                color: Cores.contorno.withValues(alpha: 0.35 * a),
                child: Opacity(
                  opacity: a,
                  child: Transform.translate(
                    offset: Offset(0, -60 * sai),
                    child: filho,
                  ),
                ),
              );
            },
            child: Center(
              child: Padding(padding: const EdgeInsets.all(20), child: cartao),
            ),
          ),
        ),
      ),
    );
  }
}
