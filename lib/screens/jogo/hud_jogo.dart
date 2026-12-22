import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/fases.dart';
import '../../core/lagoa.dart';
import '../../game/cartao_fim.dart';
import '../../game/pintura_bloqueios.dart';
import '../../game/lagoa_game.dart' show TipoVoo;
import '../../l10n/idioma.dart';
import '../../ui/kit.dart';
import '../../ui/palette.dart';
import 'efeitos_tela.dart';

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

enum TipoMeta { filhotes, coleta, lodo, troncos, aguape }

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

  /// O tipo de voo que chega a esta ficha.
  TipoVoo get voo => switch (tipo) {
    TipoMeta.filhotes => TipoVoo.filhote,
    TipoMeta.coleta => TipoVoo.fruta,
    TipoMeta.lodo => TipoVoo.lodo,
    TipoMeta.troncos => TipoVoo.tronco,
    TipoMeta.aguape => TipoVoo.aguape,
  };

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
    TipoMeta.troncos => IconeTronco(tamanho: tam),
    TipoMeta.aguape => IconeAguape(tamanho: tam),
  };
}

/// As metas da fase além dos pontos. Sem [l] (antes de carregar), tudo zerado.
/// [atras] diz quanto de cada meta ainda está voando para o placar: o valor
/// mostrado fica esse tanto atrás do real.
List<MetaFase> metasDaFase(
  Fase f,
  Lagoa? l, {
  Map<TipoVoo, int> atras = const {},
}) => [
  if (f.metaFilhotes != null)
    () {
      final m = f.metaFilhotes!;
      final r = min(
        max(0, (l?.resgatados ?? 0) - (atras[TipoVoo.filhote] ?? 0)),
        m,
      );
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
      final feitas = l == null
          ? 0
          : max(0, l.coletadas[t] - (atras[TipoVoo.fruta] ?? 0));
      final faltam = max(0, q - feitas);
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
      final r = min(
        f.config.lodo.length,
        (l?.lodoRestante ?? f.config.lodo.length) + (atras[TipoVoo.lodo] ?? 0),
      );
      return MetaFase(
        tipo: TipoMeta.lodo,
        valor: '$r',
        total: f.config.lodo.length,
        rotulo: tr('Lodo restante: {n}', {'n': r}),
        feita: r == 0,
      );
    }(),
  if (f.quebrarTroncos)
    () {
      final total = f.config.troncos.length;
      final r = min(
        total,
        (l?.troncosRestantes ?? total) + (atras[TipoVoo.tronco] ?? 0),
      );
      return MetaFase(
        tipo: TipoMeta.troncos,
        valor: '$r',
        total: total,
        rotulo: tr('Troncos restantes: {n}', {'n': r}),
        feita: r == 0,
      );
    }(),
  if (f.limparAguape)
    () {
      final total = f.config.aguape.length;
      final r = (l?.aguapeRestante ?? total) + (atras[TipoVoo.aguape] ?? 0);
      return MetaFase(
        tipo: TipoMeta.aguape,
        valor: '$r',
        total: total,
        rotulo: tr('Aguapé restante: {n}', {'n': r}),
        feita: r == 0,
      );
    }(),
];

// ---------------------------------------------------------------------------
// Placar
// ---------------------------------------------------------------------------

/// Painel do topo: medalhão de jogadas à esquerda e fichas das metas.
///
/// [alvos] recebe uma chave por tipo de voo (fichas e estrela dos pontos),
/// para a camada de voo achar o destino; [toques] conta as chegadas de cada
/// tipo (quique e brilho); [atras] é o quanto cada meta ainda está voando.
class PlacarJogo extends StatelessWidget {
  const PlacarJogo({
    super.key,
    required this.fase,
    required this.lagoa,
    required this.restantes,
    this.compacto = false,
    this.festa = false,
    this.alerta = false,
    this.celebra,
    this.alvos = const {},
    this.toques = const {},
    this.atras = const {},
  });
  final Fase fase;
  final Lagoa? lagoa;
  final int restantes;
  final bool compacto;

  /// Festa de bônus da vitória: medalhão dourado.
  final bool festa;

  /// Derrota: as metas não cumpridas tremem e ficam vermelhas.
  final bool alerta;

  /// Vitória: a cada valor novo, os selos ✓ estalam em sequência.
  final int? celebra;

  final Map<TipoVoo, GlobalKey> alvos;
  final Map<TipoVoo, int> toques, atras;

  @override
  Widget build(BuildContext context) {
    final metas = metasDaFase(fase, lagoa, atras: atras);
    final pontos = max(0, (lagoa?.pontos ?? 0) - (atras[TipoVoo.pontos] ?? 0));
    final medalhao = compacto ? 58.0 : 66.0;
    final comBarra = fase.metaPontos != null;
    return PainelCapi(
      raio: 22,
      padding: const EdgeInsets.fromLTRB(8, 7, 10, 7),
      child: Row(
        children: [
          MedalhaoJogadas(
            restantes: restantes,
            tamanho: medalhao,
            festa: festa,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (comBarra)
                  BarraPontos(
                    pontos: pontos,
                    meta: fase.metaPontos!,
                    chave: alvos[TipoVoo.pontos],
                    toque: toques[TipoVoo.pontos],
                    alerta: alerta,
                    celebra: celebra,
                  )
                else
                  _PontosSoltos(
                    pontos: pontos,
                    grande: metas.isEmpty,
                    compacto: compacto,
                    chave: alvos[TipoVoo.pontos],
                    toque: toques[TipoVoo.pontos],
                  ),
                if (metas.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (final (i, m) in metas.indexed) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: FichaMeta(
                            meta: m,
                            chave: alvos[m.voo],
                            toque: toques[m.voo],
                            alerta: alerta && !m.feita,
                            celebra: celebra,
                            ordem: i + (comBarra ? 1 : 0),
                          ),
                        ),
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
/// três últimas; quica a cada jogada; dourado na festa de bônus da vitória.
class MedalhaoJogadas extends StatelessWidget {
  const MedalhaoJogadas({
    super.key,
    required this.restantes,
    this.tamanho = 66,
    this.festa = false,
  });
  final int restantes;
  final double tamanho;
  final bool festa;

  @override
  Widget build(BuildContext context) {
    final critico = restantes <= 3 && !festa;
    final t = tamanho;
    final List<Color> cores;
    final Color sombra;
    if (festa) {
      cores = const [Color(0xFFFFF0A8), Cores.ouro, Cores.ouroEscuro];
      sombra = Cores.ouro;
    } else if (critico) {
      cores = const [Color(0xFFFF9497), Cores.vermelho, Cores.vermelhoEscuro];
      sombra = Cores.vermelho;
    } else {
      cores = const [Color(0xFF8ADBFF), Cores.azulBotao, Cores.azulBotaoEscuro];
      sombra = Cores.contorno;
    }
    final destaque = festa || critico;
    return Semantics(
      label: tr('Jogadas restantes: {n}', {'n': restantes}),
      excludeSemantics: true,
      child: Pulso(
        ligado: critico && restantes > 0,
        amplitude: 0.08,
        child: Quique(
          valor: restantes,
          escala: festa ? 0.36 : 0.3,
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
                colors: cores,
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.9),
                width: 3,
              ),
              boxShadow: [
                BoxShadow(
                  color: sombra.withValues(alpha: destaque ? 0.65 : 0.45),
                  blurRadius: destaque ? 14 : 8,
                  spreadRadius: festa ? 2 : 0,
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

/// Número que conta rolando até o valor novo (pontos).
class NumeroRolando extends StatelessWidget {
  const NumeroRolando({super.key, required this.valor, required this.monta});
  final int valor;
  final Widget Function(int v) monta;

  @override
  Widget build(BuildContext context) {
    if (!Kit.anima(context)) return monta(valor);
    return TweenAnimationBuilder<int>(
      tween: IntTween(end: valor),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => monta(v),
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
    this.chave,
    this.toque,
    this.alerta = false,
    this.celebra,
  });
  final int pontos, meta;
  final double altura;

  /// Chave da estrela (destino dos voos de pontos).
  final GlobalKey? chave;
  final int? toque, celebra;
  final bool alerta;

  @override
  Widget build(BuildContext context) {
    final frac = meta <= 0 ? 1.0 : (pontos / meta).clamp(0.0, 1.0);
    final feita = pontos >= meta;
    final h = altura;
    final vermelho = alerta && !feita;
    return Semantics(
      label: tr('Pontos: {n} de {m}', {'n': milhar(pontos), 'm': milhar(meta)}),
      excludeSemantics: true,
      child: Tremor(
        ativo: vermelho,
        child: Row(
          children: [
            BrilhoChegada(
              valor: toque,
              child: Quique(
                valor: (pontos, toque),
                escala: 0.25,
                child: SizedBox(
                  key: chave,
                  child: EstrelaCapi(tamanho: h + 6),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: SizedBox(
                height: h,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: AnimatedContainer(
                        duration: Kit.anima(context)
                            ? const Duration(milliseconds: 160)
                            : Duration.zero,
                        decoration: BoxDecoration(
                          color: vermelho
                              ? Cores.vermelhoEscuro.withValues(alpha: 0.8)
                              : Cores.contorno.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(h / 2),
                          border: Border.all(
                            color: vermelho
                                ? Cores.vermelho
                                : Colors.white.withValues(alpha: 0.35),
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
                            child: NumeroRolando(
                              valor: pontos,
                              monta: (v) => TextoContorno(
                                '${milhar(v)} / ${milhar(meta)}',
                                tamanho: h * 0.62,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (feita)
                      Positioned(
                        right: -6,
                        top: -6,
                        child: _Selo(tamanho: h * 0.85, celebra: celebra),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Selo ✓ da meta cumprida; estala de novo (na ordem [ordem]) a cada
/// [celebra] novo.
class _Selo extends StatelessWidget {
  const _Selo({required this.tamanho, this.celebra, this.ordem = 0});
  final double tamanho;
  final int? celebra;
  final int ordem;

  @override
  Widget build(BuildContext context) {
    final selo = SeloOk(tamanho: tamanho);
    if (celebra == null) return Pop(child: selo);
    return PopAtrasado(
      key: ValueKey(celebra),
      atraso: Duration(milliseconds: 80 * ordem),
      child: selo,
    );
  }
}

/// Pontos sem meta: estrela e número (grande quando é a única coisa).
class _PontosSoltos extends StatelessWidget {
  const _PontosSoltos({
    required this.pontos,
    required this.grande,
    required this.compacto,
    this.chave,
    this.toque,
  });
  final int pontos;
  final bool grande, compacto;
  final GlobalKey? chave;
  final int? toque;

  @override
  Widget build(BuildContext context) {
    final tam = grande ? (compacto ? 26.0 : 30.0) : 18.0;
    return Semantics(
      label: tr('Pontos: {n}', {'n': milhar(pontos)}),
      excludeSemantics: true,
      child: Row(
        children: [
          BrilhoChegada(
            valor: toque,
            child: Quique(
              valor: (pontos, toque),
              escala: 0.25,
              child: SizedBox(
                key: chave,
                child: EstrelaCapi(tamanho: tam * 1.1),
              ),
            ),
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
              child: NumeroRolando(
                valor: pontos,
                monta: (v) => TextoContorno(
                  milhar(v),
                  tamanho: tam,
                  cor: grande ? Cores.ouro : Colors.white,
                ),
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
  const FichaMeta({
    super.key,
    required this.meta,
    this.chave,
    this.toque,
    this.alerta = false,
    this.celebra,
    this.ordem = 0,
  });
  final MetaFase meta;

  /// Chave do ícone (destino dos voos desta meta).
  final GlobalKey? chave;

  /// Conta as chegadas de voos: cada uma dá um quique e um brilho.
  final int? toque;

  /// Derrota: treme e fica vermelha.
  final bool alerta;

  /// Vitória: o selo estala de novo, na vez [ordem].
  final int? celebra;
  final int ordem;

  @override
  Widget build(BuildContext context) {
    final cor = alerta
        ? Cores.vermelhoEscuro.withValues(alpha: 0.85)
        : meta.feita
        ? Cores.verdeEscuro.withValues(alpha: 0.55)
        : Cores.contorno.withValues(alpha: 0.45);
    final borda = alerta
        ? Cores.vermelho
        : (meta.feita ? const Color(0xFF9BF06A) : Cores.borda).withValues(
            alpha: 0.6,
          );
    return Semantics(
      label: meta.rotulo,
      excludeSemantics: true,
      child: Tremor(
        ativo: alerta,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: Kit.anima(context)
                  ? const Duration(milliseconds: 160)
                  : Duration.zero,
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: cor,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: borda, width: 1.5),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  BrilhoChegada(
                    valor: toque,
                    cor: switch (meta.tipo) {
                      TipoMeta.lodo ||
                      TipoMeta.aguape => const Color(0xFFB6F07A),
                      TipoMeta.troncos => const Color(0xFFF6D49A),
                      _ => Cores.ouro,
                    },
                    child: Quique(
                      valor: (meta.valor, toque),
                      escala: 0.3,
                      child: SizedBox(key: chave, child: meta.icone(28)),
                    ),
                  ),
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
              Positioned(
                right: -5,
                top: -7,
                child: _Selo(tamanho: 20, celebra: celebra, ordem: ordem),
              ),
          ],
        ),
      ),
    );
  }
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
    this.vende = false,
  });
  final Ferramenta ferramenta;
  final int saldo;
  final bool armada;
  final VoidCallback aoTocar;
  final double tamanho;

  /// Zerada, abre a compra: mostra um "+" no lugar do saldo.
  final bool vende;

  @override
  Widget build(BuildContext context) {
    final t = tamanho;
    final nome = nomeFerramenta(ferramenta);
    final compra = vende && saldo <= 0 && !armada;
    final ativo = saldo > 0 || armada || compra;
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
                color: compra
                    ? Cores.verde
                    : (saldo > 0 ? Cores.vermelho : const Color(0xFF7B9CC2)),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: Colors.white, width: 2),
              ),
              alignment: Alignment.center,
              child: Text(
                compra ? '+' : '$saldo',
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
      enabled: saldo > 0 || compra,
      selected: armada,
      excludeSemantics: true,
      label: compra
          ? tr('Conseguir mais: {f}', {'f': nome})
          : armada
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

/// Ícone de tronco (o mesmo desenho do tabuleiro).
class IconeTronco extends StatelessWidget {
  const IconeTronco({super.key, this.tamanho = 28, this.rachado = false});
  final double tamanho;
  final bool rachado;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: tamanho,
    height: tamanho,
    child: CustomPaint(
      painter: _BloqueioPainter(tronco: true, rachado: rachado),
    ),
  );
}

/// Ícone de aguapé (o mesmo desenho do tabuleiro).
class IconeAguape extends StatelessWidget {
  const IconeAguape({super.key, this.tamanho = 28});
  final double tamanho;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: tamanho,
    height: tamanho,
    child: const CustomPaint(painter: _BloqueioPainter(tronco: false)),
  );
}

class _BloqueioPainter extends CustomPainter {
  const _BloqueioPainter({required this.tronco, this.rachado = false});
  final bool tronco, rachado;

  @override
  void paint(Canvas canvas, Size s) {
    canvas
      ..save()
      ..translate(s.width / 2, s.height / 2 - s.height * 0.04);
    if (tronco) {
      PinturaBloqueios.pintaTronco(canvas, s.width * 1.12, rachado: rachado);
    } else {
      PinturaBloqueios.pintaAguape(canvas, s.width * 1.1);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BloqueioPainter old) =>
      old.tronco != tronco || old.rachado != rachado;
}

/// Um ícone de meta do cartão de abertura que sai voando para o placar.
typedef VooAbertura = ({TipoVoo tipo, Offset de, Widget icone});

/// "Fase N" com o objetivo e as metas, como um evento: a fita entra
/// carimbando, as metas aparecem uma a uma e, na saída, os ícones voam para
/// o placar ([aoVoar]) enquanto o cartão some. Tudo em ≤ 1,8 s; um toque
/// pula para a saída.
class CartaoAbertura extends StatefulWidget {
  const CartaoAbertura({
    super.key,
    required this.titulo,
    required this.fase,
    required this.objetivo,
    required this.aoFechar,
    this.aoVoar,
  });
  final String titulo, objetivo;
  final Fase fase;
  final VoidCallback aoFechar;

  /// Na saída: os ícones das metas, com o centro de cada um na tela.
  final void Function(List<VooAbertura>)? aoVoar;

  @override
  State<CartaoAbertura> createState() => _CartaoAberturaState();
}

class _CartaoAberturaState extends State<CartaoAbertura>
    with SingleTickerProviderStateMixin {
  // Linha do tempo (ms): fita carimba em 100–420, metas a partir de 420 (uma
  // a cada 130), saída em 1300 com os voos, fim em 1750.
  static const _total = 1750, _saida = 1300;
  static const _carimbo = (100, 320), _metas = 420, _passoMeta = 130;
  static const _tamIcone = 42.0;

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _total),
  );
  late final List<(TipoVoo, Widget, String)> _itens;
  late final List<GlobalKey> _chaves;
  bool _fechou = false, _voou = false;

  @override
  void initState() {
    super.initState();
    final f = widget.fase;
    _itens = [
      if (f.metaPontos != null)
        (
          TipoVoo.pontos,
          const EstrelaCapi(tamanho: _tamIcone),
          milhar(f.metaPontos!),
        ),
      for (final m in metasDaFase(f, null))
        (m.voo, m.icone(_tamIcone), '×${m.total}'),
    ];
    _chaves = [for (final _ in _itens) GlobalKey()];
    _c
      ..addListener(_vigia)
      ..forward().whenCompleteOrCancel(_fecha);
  }

  double get _ms => _c.value * _total;

  void _vigia() {
    if (!_voou && _ms >= _saida) _voa();
  }

  /// Solta os ícones para o placar (uma vez).
  void _voa() {
    _voou = true;
    final voar = widget.aoVoar;
    if (voar == null) return;
    final lista = <VooAbertura>[];
    for (final (i, item) in _itens.indexed) {
      final caixa = _chaves[i].currentContext?.findRenderObject();
      if (caixa is! RenderBox || !caixa.hasSize) continue;
      lista.add((
        tipo: item.$1,
        de: caixa.localToGlobal(caixa.size.center(Offset.zero)),
        icone: item.$2,
      ));
    }
    if (lista.isNotEmpty) voar(lista);
  }

  /// Toque: pula direto para a saída.
  void _pula() {
    if (_fechou || _ms >= _saida) return;
    _c.value = _saida / _total;
    _c.forward().whenCompleteOrCancel(_fecha);
  }

  void _fecha() {
    if (_fechou || !mounted || _c.value < 1) return;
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

  /// Progresso 0..1 de um trecho [inicio, inicio + dur] da linha do tempo.
  double _k(int inicio, int dur) => ((_ms - inicio) / dur).clamp(0.0, 1.0);

  Widget _meta(int i) {
    final (_, icone, valor) = _itens[i];
    final k = _k(_metas + i * _passoMeta, 300);
    final s = k <= 0 ? 0.0 : Curves.elasticOut.transform(k);
    // Depois da saída o ícone já está voando: some do cartão.
    final aqui = _ms < _saida;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Opacity(
        opacity: k.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: s,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 50,
                height: 50,
                child: Center(
                  child: Opacity(
                    opacity: aqui ? 1 : 0,
                    child: SizedBox(key: _chaves[i], child: icone),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              TextoContorno(valor, tamanho: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cartao() {
    const tamFaixa = 26.0;
    final hFaixa = FaixaTitulo.alturaPara(tamFaixa);
    final kc = _k(_carimbo.$1, _carimbo.$2);
    final carimbo = Curves.easeOutBack.transform(kc);
    final texto = _k(260, 260);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.only(top: hFaixa * 0.5),
            child: PainelCapi(
              raio: 26,
              padding: EdgeInsets.fromLTRB(18, hFaixa * 0.5 + 12, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(
                    opacity: texto,
                    child: Transform.translate(
                      offset: Offset(0, 10 * (1 - texto)),
                      child: Text(
                        widget.objetivo,
                        style: corpo(18),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  if (_itens.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < _itens.length; i++) _meta(i),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: Opacity(
                opacity: (kc * 3).clamp(0.0, 1.0),
                // Carimbo: cai grande e torto e assenta com um tranco.
                child: Transform.rotate(
                  angle: (1 - carimbo) * -0.12,
                  child: Transform.scale(
                    scale: 2.1 - 1.1 * carimbo,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 312),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: FaixaTitulo(
                          widget.titulo,
                          estilo: EstiloBotao.ouro,
                          tamanho: tamFaixa,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Semantics(
        button: true,
        label: tr('Fechar'),
        onTap: _pula,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _pula,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) {
              final ms = _ms;
              final entra = Curves.easeOut.transform((ms / 220).clamp(0, 1));
              final veu = Curves.easeIn.transform(
                ((ms - _saida) / (_total - _saida)).clamp(0, 1),
              );
              final sai = Curves.easeIn.transform(
                ((ms - _saida) / 300).clamp(0, 1),
              );
              final painel = Curves.easeOutBack.transform(
                (ms / 280).clamp(0, 1),
              );
              return ColoredBox(
                color: Cores.contorno.withValues(
                  alpha: 0.4 * entra * (1 - veu),
                ),
                child: Opacity(
                  opacity: (entra * (1 - sai)).clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, -40 * sai),
                    child: Transform.scale(
                      scale: 0.8 + 0.2 * painel,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: _cartao(),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
