import 'package:flutter/material.dart';

import '../core/lagoa.dart';
import '../l10n/idioma.dart';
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

/// Painel centralizado sobre o jogo.
class CartaoJogo extends StatelessWidget {
  const CartaoJogo({super.key, required this.filhos});
  final List<Widget> filhos;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: ColoredBox(
      color: const Color(0xCC0D0F30),
      child: Center(
        child: SingleChildScrollView(
          child: Container(
            width: 320,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Cores.painel,
              border: Border.all(color: Cores.borda, width: 2),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: filhos),
          ),
        ),
      ),
    ),
  );
}

class BotaoJogo extends StatelessWidget {
  const BotaoJogo({
    super.key,
    required this.texto,
    required this.aoTocar,
    this.principal = false,
  });
  final String texto;
  final VoidCallback? aoTocar;
  final bool principal;

  @override
  Widget build(BuildContext context) {
    const escuro = Color(0xFF3A2300);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: Semantics(
          button: true,
          enabled: aoTocar != null,
          label: texto,
          excludeSemantics: true,
          child: FilledButton(
            onPressed: aoTocar,
            style: FilledButton.styleFrom(
              backgroundColor: principal ? Cores.ouro : Cores.painel2,
              foregroundColor: principal ? escuro : Cores.texto,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                texto,
                style: titulo(18, principal ? escuro : Cores.texto),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra de vitórias seguidas: cada vitória acende uma ferramenta.
class BarraVitorias extends StatelessWidget {
  const BarraVitorias({super.key, required this.vitorias});
  final int vitorias;

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr('Vitórias seguidas: {n} de 3', {'n': vitorias}),
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(tr('Vitórias seguidas'), style: corpo(13, Cores.suave)),
        const SizedBox(width: 8),
        for (final f in Ferramenta.values)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Opacity(
              opacity: f.index < vitorias ? 1 : 0.28,
              child: Image.asset(imagemFerramenta(f), width: 24, height: 24),
            ),
          ),
      ],
    ),
  );
}

/// Fim de fase: vitória com estrelas e filhotes, derrota com nova tentativa
/// e oferta de continuar. Os botões nulos não aparecem.
class CartaoFim extends StatelessWidget {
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
  });

  final bool venceu;
  final int estrelas, filhotes, restantes;
  final int? barra;
  final Ferramenta? premio;
  final String rotuloSair;
  final VoidCallback aoSair;
  final VoidCallback? aoProxima, aoTentar, aoVideo, aoPacote;

  Widget _estrela(int i) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Duration(milliseconds: 320 + i * 180),
    curve: Curves.easeOutBack,
    builder: (_, k, _) => Transform.scale(
      scale: k.clamp(0, 1.3),
      child: Icon(
        Icons.star_rounded,
        size: 44,
        color: i < estrelas ? Cores.ouro : Cores.painel2,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final oferta = aoVideo != null || aoPacote != null;
    return CartaoJogo(
      filhos: [
        Image.asset(
          'assets/capi/${venceu ? 'comemora' : 'triste'}.webp',
          height: 92,
        ),
        const SizedBox(height: 6),
        Text(
          venceu ? tr('Fase vencida!') : tr('Quase!'),
          style: titulo(28, Cores.ouro),
        ),
        const SizedBox(height: 4),
        if (venceu)
          Semantics(
            label: tr('{n} de 3 estrelas', {'n': estrelas}),
            excludeSemantics: true,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [for (var i = 0; i < 3; i++) _estrela(i)],
            ),
          ),
        if (venceu && filhotes > 0)
          Text(
            tr('Filhotes resgatados: {n}', {'n': filhotes}),
            style: corpo(16),
            textAlign: TextAlign.center,
          ),
        Text(
          venceu
              ? tr('Jogadas restantes: {n}', {'n': restantes})
              : tr('As jogadas acabaram antes da meta.'),
          style: corpo(15, Cores.suave),
          textAlign: TextAlign.center,
        ),
        if (premio != null) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(imagemFerramenta(premio!), width: 26, height: 26),
              const SizedBox(width: 6),
              Text(
                tr('Você ganhou: {f}', {'f': nomeFerramenta(premio!)}),
                style: corpo(15, Cores.ouro),
              ),
            ],
          ),
        ],
        if (barra != null) ...[
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: BarraVitorias(vitorias: barra!),
          ),
        ],
        const SizedBox(height: 4),
        if (venceu && aoProxima != null)
          BotaoJogo(
            texto: tr('Próxima fase'),
            aoTocar: aoProxima,
            principal: true,
          ),
        if (aoVideo != null)
          BotaoJogo(
            texto: tr('Assistir vídeo: +{n} jogadas', {
              'n': Ganchos.jogadasPorVideo,
            }),
            aoTocar: aoVideo,
            principal: true,
          ),
        if (aoPacote != null)
          BotaoJogo(
            texto: tr('Usar pacote: +{n} jogadas', {
              'n': Ganchos.jogadasPorPacote,
            }),
            aoTocar: aoPacote,
          ),
        if (aoTentar != null)
          BotaoJogo(
            texto: tr('Tentar de novo'),
            aoTocar: aoTentar,
            principal: !venceu && !oferta,
          ),
        BotaoJogo(texto: rotuloSair, aoTocar: aoSair),
      ],
    );
  }
}
