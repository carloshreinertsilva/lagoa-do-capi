import 'dart:math';

import 'package:flutter/material.dart';

import '../core/lagoa.dart' hide Entrada;
import '../l10n/idioma.dart';
import '../services/sons.dart';
import '../ui/ambiente.dart' show Pulsando;
import '../ui/kit.dart';
import '../ui/palette.dart';
import 'ganchos.dart';

/// Nome de cada ferramenta para o jogador.
String nomeFerramenta(Ferramenta f) => switch (f) {
  Ferramenta.martelo => tr('Martelo'),
  Ferramenta.pa => tr('Pá'),
  Ferramenta.redemoinho => tr('Redemoinho'),
};

/// Medalha de cada ferramenta (as mesmas dos especiais do tabuleiro).
String imagemFerramenta(Ferramenta f) => switch (f) {
  Ferramenta.martelo => 'assets/frutas/esp_linhah.webp',
  Ferramenta.pa => 'assets/frutas/esp_pa.webp',
  Ferramenta.redemoinho => 'assets/frutas/esp_redemoinho.webp',
};

/// Painel modal sobre o jogo, com véu escuro por trás e, com [titulo], a
/// fita de título no topo.
class CartaoJogo extends StatelessWidget {
  const CartaoJogo({
    super.key,
    required this.filhos,
    this.titulo,
    this.estiloTitulo = EstiloBotao.vermelho,
  });
  final List<Widget> filhos;
  final String? titulo;
  final EstiloBotao estiloTitulo;

  @override
  Widget build(BuildContext context) => veu(
    child: CartaoCapi(
      titulo: titulo,
      estiloTitulo: estiloTitulo,
      filhos: filhos,
    ),
  );
}

class BotaoJogo extends StatelessWidget {
  const BotaoJogo({
    super.key,
    required this.texto,
    required this.aoTocar,
    this.principal = false,
    this.pulsar = false,
    this.estilo,
  });
  final String texto;
  final VoidCallback? aoTocar;
  final bool principal;

  /// Respiro suave para chamar atenção (o botão que o jogador deve tocar).
  final bool pulsar;

  /// Estilo no lugar do padrão (verde se [principal], senão azul).
  final EstiloBotao? estilo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: BotaoCapi(
      texto: texto,
      aoTocar: aoTocar,
      estilo: estilo ?? (principal ? EstiloBotao.verde : EstiloBotao.azul),
      altura: 50,
      tamanhoTexto: 20,
      pulsar: pulsar,
    ),
  );
}

/// Barra de vitórias seguidas: cada vitória acende uma ferramenta. A
/// [compacta] (para a barra do topo) mostra só uma chama e as medalhas.
class BarraVitorias extends StatelessWidget {
  const BarraVitorias({
    super.key,
    required this.vitorias,
    this.compacta = false,
  });
  final int vitorias;
  final bool compacta;

  @override
  Widget build(BuildContext context) {
    final tam = compacta ? 22.0 : 26.0;
    return Semantics(
      label: tr('Vitórias seguidas: {n} de 3', {'n': vitorias}),
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compacta ? 6 : 10,
          vertical: compacta ? 3 : 5,
        ),
        decoration: BoxDecoration(
          color: Cores.contorno.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Cores.borda.withValues(alpha: 0.5),
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.local_fire_department_rounded,
              size: tam * 0.85,
              color: vitorias > 0
                  ? const Color(0xFFFF8A3D)
                  : Cores.suave.withValues(alpha: 0.6),
            ),
            if (!compacta) ...[
              const SizedBox(width: 4),
              Text(tr('Vitórias seguidas'), style: corpo(13, Cores.suave)),
            ],
            const SizedBox(width: 4),
            for (final f in Ferramenta.values)
              Padding(
                padding: const EdgeInsets.only(left: 2),
                child: Opacity(
                  opacity: f.index < vitorias ? 1 : 0.28,
                  child: Image.asset(
                    imagemFerramenta(f),
                    width: tam,
                    height: tam,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Na derrota com vitórias seguidas acesas: o aviso de que desistir apaga a
/// barra, com as ferramentas que estão em jogo.
class AvisoVitorias extends StatelessWidget {
  const AvisoVitorias({super.key, required this.vitorias});
  final int vitorias;

  @override
  Widget build(BuildContext context) {
    final texto = tr('Se desistir, você perde as vitórias seguidas');
    return Semantics(
      label: texto,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFF8A3D).withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFF8A3D), width: 1.5),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.local_fire_department_rounded,
              size: 24,
              color: Color(0xFFFF8A3D),
            ),
            const SizedBox(width: 6),
            Expanded(child: Text(texto, style: corpo(14))),
            for (final f in Ferramenta.values.take(vitorias.clamp(0, 3)))
              Padding(
                padding: const EdgeInsets.only(left: 2),
                child: Image.asset(
                  imagemFerramenta(f),
                  width: 24,
                  height: 24,
                  excludeFromSemantics: true,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Uma meta que faltou na derrota ("Faltaram 2 filhotes"), com ícone.
class Falta {
  const Falta(this.texto, {this.icone});
  final String texto;
  final Widget? icone;
}

/// Fim de fase: vitória com confete, estrelas carimbadas e pontuação
/// contando; derrota com o que faltou, nova tentativa e oferta de
/// continuar. Os botões nulos não aparecem. Use dentro de um [Stack].
class CartaoFim extends StatefulWidget {
  const CartaoFim({
    super.key,
    required this.venceu,
    required this.estrelas,
    required this.filhotes,
    required this.restantes,
    required this.aoSair,
    required this.rotuloSair,
    this.barra,
    this.premio,
    this.aoProxima,
    this.aoTentar,
    this.aoVideo,
    this.aoPacote,
    this.pontos,
    this.faltas = const [],
    this.chamada,
    this.oferta,
    this.aoDesafiar,
    this.quase = false,
  });

  final bool venceu;
  final int estrelas, filhotes, restantes;
  final int? barra;
  final Ferramenta? premio;
  final String rotuloSair;
  final VoidCallback aoSair;
  final VoidCallback? aoProxima, aoTentar, aoVideo, aoPacote;

  /// Pontuação da partida (contada de 0 até o total); nula = não mostra.
  final int? pontos;

  /// Na derrota, o que faltou para cada meta.
  final List<Falta> faltas;

  /// Na derrota com oferta: a frase grande de cima (`Faltou só 2!`).
  final String? chamada;

  /// Na derrota: o bloco de oferta. Enquanto ele está na tela, os botões de
  /// tentar de novo e de sair esperam o "Não, obrigado".
  final Widget? oferta;

  /// Na vitória: "Desafiar um amigo".
  final VoidCallback? aoDesafiar;

  /// Na derrota: faltou pouco de verdade ("Quase!"). Senão, "Não foi dessa
  /// vez!".
  final bool quase;

  @override
  State<CartaoFim> createState() => _CartaoFimState();
}

class _CartaoFimState extends State<CartaoFim>
    with SingleTickerProviderStateMixin {
  // Linha do tempo das estrelas (ms): a primeira cai depois de [_inicio], as
  // outras a cada [_passo]; cada carimbo dura [_carimbo].
  static const _inicio = 450, _passo = 350, _carimbo = 320;
  static const _total = _inicio + 2 * _passo + _carimbo + 100;

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _total),
  );
  bool _anima = false, _iniciou = false;
  int _tocadas = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_iniciou) return;
    _iniciou = true;
    _anima = Kit.anima(context);
    if (_anima && widget.venceu) {
      _c
        ..addListener(_somDasEstrelas)
        ..forward();
    } else {
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Progresso 0..1 do carimbo da estrela [i].
  double _k(int i) {
    final ms = _c.value * _total;
    return ((ms - (_inicio + i * _passo)) / _carimbo).clamp(0.0, 1.0);
  }

  void _somDasEstrelas() {
    while (_tocadas < widget.estrelas && _k(_tocadas) >= 0.55) {
      Sons.toca('estrela.wav');
      _tocadas++;
    }
  }

  Widget _estrela(int i) {
    final meio = i == 1;
    final tam = meio ? 74.0 : 56.0;
    final acesa = i < widget.estrelas;
    final apagada = EstrelaCapi(tamanho: tam, acesa: false);
    Widget corpo;
    if (!acesa) {
      corpo = apagada;
    } else {
      corpo = AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final k = _k(i);
          if (k >= 1) return EstrelaCapi(tamanho: tam);
          if (k <= 0) return apagada;
          final e = Curves.easeOutBack.transform(k);
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              apagada,
              Opacity(
                opacity: (k * 3).clamp(0.0, 1.0),
                child: Transform.rotate(
                  angle: (1 - e) * (i == 0 ? -0.6 : 0.6),
                  child: Transform.scale(
                    scale: 2.2 - 1.2 * e,
                    child: EstrelaCapi(tamanho: tam),
                  ),
                ),
              ),
            ],
          );
        },
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: meio ? 14 : 0),
      child: corpo,
    );
  }

  Widget _linha(Widget icone, String texto, {int ordem = 0}) => Entrada(
    atraso: Duration(milliseconds: 500 + ordem * 90),
    child: Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Cores.contorno.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Cores.borda.withValues(alpha: 0.35),
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            SizedBox(width: 30, height: 30, child: Center(child: icone)),
            const SizedBox(width: 8),
            Expanded(child: Text(texto, style: corpo(15))),
          ],
        ),
      ),
    ),
  );

  Widget _iconeRedondo(IconData i, Color cor) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: cor,
      border: Border.all(color: Colors.white, width: 2),
    ),
    child: Icon(i, size: 17, color: Colors.white),
  );

  Widget _pontuacao(int total) {
    Widget numero(int v) =>
        TextoContorno(milhar(v), tamanho: 34, cor: Cores.ouro);
    return Semantics(
      label: tr('Pontos: {n}', {'n': milhar(total)}),
      excludeSemantics: true,
      child: Column(
        children: [
          Text(tr('Pontos'), style: corpo(13, Cores.suave)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: _anima
                ? TweenAnimationBuilder<int>(
                    tween: IntTween(begin: 0, end: total),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => numero(v),
                  )
                : numero(total),
          ),
        ],
      ),
    );
  }

  Widget _premio(Ferramenta p) {
    final medalha = Image.asset(
      imagemFerramenta(p),
      width: 46,
      height: 46,
      excludeFromSemantics: true,
    );
    return Entrada(
      atraso: const Duration(milliseconds: 1300),
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            colors: [
              Cores.ouro.withValues(alpha: 0.35),
              Cores.ouroEscuro.withValues(alpha: 0.2),
            ],
          ),
          border: Border.all(color: Cores.ouro, width: 2),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.85),
                    Cores.ouro.withValues(alpha: 0.4),
                    Cores.ouro.withValues(alpha: 0),
                  ],
                ),
              ),
              alignment: Alignment.center,
              child: _anima
                  ? TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 2200),
                      curve: Curves.easeOutBack,
                      builder: (_, k, filho) => Transform.rotate(
                        angle: k * pi * 4,
                        child: Transform.scale(
                          scale: 0.4 + 0.6 * k,
                          child: filho,
                        ),
                      ),
                      child: medalha,
                    )
                  : medalha,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tr('Você ganhou: {f}', {'f': nomeFerramenta(p)}),
                style: titulo(18, Cores.ouro),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final venceu = w.venceu;
    final comOferta = w.oferta != null;
    final oferta = comOferta || w.aoVideo != null || w.aoPacote != null;
    final baixo = (MediaQuery.maybeOf(context)?.size.height ?? 800) < 680;
    final capiAlt = baixo ? 84.0 : 108.0;
    final filhos = <Widget>[
      if (venceu)
        Semantics(
          label: tr('{n} de 3 estrelas', {'n': w.estrelas}),
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _estrela(0),
                const SizedBox(width: 6),
                _estrela(1),
                const SizedBox(width: 6),
                _estrela(2),
              ],
            ),
          ),
        )
      else if (w.chamada != null)
        Entrada(
          de: const Offset(0, -10),
          child: Pulsando(
            child: TextoContorno(
              w.chamada!,
              tamanho: 30,
              cor: Cores.ouro,
              alinhamento: TextAlign.center,
            ),
          ),
        )
      else if (w.faltas.isEmpty)
        Text(
          tr('As jogadas acabaram antes da meta.'),
          style: corpo(15, Cores.suave),
          textAlign: TextAlign.center,
        ),
      if (w.pontos != null && !comOferta) ...[
        const SizedBox(height: 4),
        _pontuacao(w.pontos!),
      ],
      if (venceu) ...[
        if (w.filhotes > 0)
          _linha(
            Image.asset(
              'assets/capi/filhote.webp',
              width: 30,
              height: 30,
              excludeFromSemantics: true,
            ),
            tr('Filhotes resgatados: {n}', {'n': w.filhotes}),
          ),
        _linha(
          _iconeRedondo(Icons.swipe_rounded, Cores.azulBotao),
          tr('Jogadas restantes: {n}', {'n': w.restantes}),
          ordem: 1,
        ),
      ] else if (w.chamada == null)
        // Com a chamada grande, a linha diria a mesma coisa: não repete.
        for (final (i, f) in w.faltas.indexed)
          _linha(
            f.icone ?? _iconeRedondo(Icons.flag_rounded, Cores.vermelho),
            f.texto,
            ordem: i,
          ),
      if (w.premio != null) _premio(w.premio!),
      if (venceu && w.barra != null) ...[
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: BarraVitorias(vitorias: w.barra!),
        ),
      ] else if (!venceu && oferta && (w.barra ?? 0) > 0) ...[
        // Só é verdade enquanto dá para continuar: a derrota só conta (e zera
        // a barra) quando o jogador desiste.
        const SizedBox(height: 10),
        AvisoVitorias(vitorias: w.barra!),
      ],
      const SizedBox(height: 6),
      if (comOferta) ...[
        const SizedBox(height: 6),
        _anima ? SobeComMola(child: w.oferta!) : w.oferta!,
      ] else ...[
        if (venceu && w.aoProxima != null)
          BotaoJogo(
            texto: tr('Próxima fase'),
            aoTocar: w.aoProxima,
            principal: true,
            pulsar: true,
          ),
        if (w.aoVideo != null)
          BotaoJogo(
            texto: tr('Assistir vídeo: +{n} jogadas', {
              'n': Ganchos.jogadasPorVideo,
            }),
            aoTocar: w.aoVideo,
            principal: true,
            pulsar: true,
          ),
        if (w.aoPacote != null)
          BotaoJogo(
            texto: tr('Usar pacote: +{n} jogadas', {
              'n': Ganchos.jogadasPorPacote,
            }),
            aoTocar: w.aoPacote,
            estilo: EstiloBotao.ouro,
            // Sem vídeo, o pacote é o convite para continuar: pulsa.
            pulsar: w.aoVideo == null,
          ),
        if (w.aoTentar != null)
          BotaoJogo(
            texto: tr('Tentar de novo'),
            aoTocar: w.aoTentar,
            principal: !venceu && !oferta,
          ),
        if (venceu && w.aoDesafiar != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: BotaoCapi(
              texto: tr('Desafiar um amigo'),
              icone: Icons.sports_kabaddi_rounded,
              estilo: EstiloBotao.azul,
              altura: 50,
              tamanhoTexto: 20,
              aoTocar: w.aoDesafiar,
            ),
          ),
        BotaoJogo(
          texto: w.rotuloSair,
          aoTocar: w.aoSair,
          estilo: EstiloBotao.neutro,
        ),
      ],
    ];
    final capi = Image.asset(
      'assets/capi/${venceu ? 'comemora' : 'triste'}.webp',
      height: capiAlt,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );
    return Positioned.fill(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xB30B2A5C)),
          if (venceu) const Confete(pecas: 110),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // O Capi aparece por cima do cartão (a fita cobre os pés).
                  venceu ? Flutuar(amplitude: 5, child: capi) : capi,
                  Transform.translate(
                    offset: Offset(0, -capiAlt * 0.22),
                    child: CartaoCapi(
                      titulo: venceu
                          ? tr('Fase vencida!')
                          : (w.quase ? tr('Quase!') : tr('Não foi dessa vez!')),
                      estiloTitulo: venceu
                          ? EstiloBotao.vermelho
                          : EstiloBotao.azul,
                      largura: 340,
                      filhos: filhos,
                    ),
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
