import 'package:flutter/material.dart';

import '../game/ganchos.dart' show Ganchos;
import '../l10n/idioma.dart';
import '../ofertas/motor_ofertas.dart';
import 'kit.dart';
import 'palette.dart';

/// Medalha das jogadas extras: "+5" da compra ou "+2" do vídeo.
class MedalhaJogadas extends StatelessWidget {
  const MedalhaJogadas({super.key, this.tamanho = 48, this.jogadas = 5});
  final int jogadas;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Container(
    width: tamanho,
    height: tamanho,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const RadialGradient(
        center: Alignment(-0.3, -0.4),
        colors: [Color(0xFFBFF3FF), Cores.azulBotao, Cores.azulBotaoEscuro],
        stops: [0, 0.55, 1],
      ),
      border: Border.all(color: Colors.white, width: tamanho * 0.06),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Padding(
        padding: EdgeInsets.all(tamanho * 0.12),
        child: TextoContorno(
          '+$jogadas',
          tamanho: tamanho * 0.42,
          maxLinhas: 1,
        ),
      ),
    ),
  );
}

/// Medalha do martelo (a mesma do especial do tabuleiro).
Widget medalhaMartelo(double t) => Image.asset(
  'assets/frutas/esp_linhah.webp',
  width: t,
  height: t,
  excludeFromSemantics: true,
);

/// Selo inclinado de oferta ("-69%", "Melhor valor").
class SeloOferta extends StatelessWidget {
  const SeloOferta(this.texto, {super.key, this.cor = Cores.vermelho});
  final String texto;
  final Color cor;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -0.08,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: TextoContorno(texto, tamanho: 16, maxLinhas: 1),
    ),
  );
}

/// Preço com âncora: o valor avulso riscado, o preço de agora e o selo do
/// desconto. Os números vêm calculados de quem chama.
class AncoraPreco extends StatelessWidget {
  const AncoraPreco({
    super.key,
    required this.antes,
    required this.agora,
    required this.desconto,
    this.claro = false,
  });
  final String antes, agora;
  final int desconto;

  /// Sobre fundo claro (cartão creme da loja).
  final bool claro;

  @override
  Widget build(BuildContext context) => Semantics(
    label:
        '${tr('De {antes} por {agora}', {'antes': antes, 'agora': agora})}'
        ' (-$desconto%)',
    excludeSemantics: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            antes,
            style: corpo(17, claro ? Cores.marrom : Cores.suave).copyWith(
              decoration: TextDecoration.lineThrough,
              decorationColor: Cores.vermelho,
              decorationThickness: 2.5,
              shadows: claro ? const [] : null,
            ),
          ),
          const SizedBox(width: 8),
          TextoContorno(agora, tamanho: 26, cor: Cores.ouro, maxLinhas: 1),
          const SizedBox(width: 8),
          SeloOferta('-$desconto%'),
        ],
      ),
    ),
  );
}

/// Bloco de oferta: chamada opcional, o botão de compra grande (ou o vídeo,
/// quando é ele o destaque), a segunda opção e "Não, obrigado" pequeno.
/// Usado na derrota e na pré-fase.
class PainelOferta extends StatelessWidget {
  const PainelOferta({
    super.key,
    required this.oferta,
    required this.preco,
    required this.aoEscolher,
    required this.aoRecusar,
    this.guardadas = 0,
    this.aguardando = false,
  });

  final Oferta oferta;
  final String? Function(Opcao) preco;
  final void Function(Opcao) aoEscolher;
  final VoidCallback aoRecusar;
  final int guardadas;

  /// Enquanto a loja ou o vídeo respondem, os botões ficam parados.
  final bool aguardando;

  bool _video(Opcao o) => o == Opcao.videoJogadas || o == Opcao.videoMartelo;

  String _texto(Opcao o) => switch (o) {
    Opcao.comprarJogadas => tr('+5 jogadas'),
    Opcao.usarGuardada => tr('Usar +5 jogadas'),
    Opcao.videoJogadas => tr('+2 jogadas'),
    Opcao.comprarMartelos => tr('3 martelos'),
    Opcao.videoMartelo => tr('1 martelo'),
  };

  String _detalhe(Opcao o) => switch (o) {
    Opcao.comprarJogadas => tr('Continue de onde parou'),
    Opcao.usarGuardada => tr('Você tem {n} guardadas', {'n': guardadas}),
    Opcao.videoJogadas || Opcao.videoMartelo => tr('Assista a um vídeo'),
    Opcao.comprarMartelos => tr('Cada um limpa uma linha inteira'),
  };

  /// Texto do botão menor da segunda opção.
  String _textoSecundario(Opcao o) {
    final p = preco(o);
    return switch (o) {
      Opcao.videoJogadas => tr('+2 jogadas com vídeo'),
      Opcao.videoMartelo => tr('1 martelo com vídeo'),
      _ => p == null ? _texto(o) : '${_texto(o)} · $p',
    };
  }

  Widget _icone(Opcao o, double t) => switch (o) {
    Opcao.comprarMartelos || Opcao.videoMartelo => medalhaMartelo(t),
    Opcao.videoJogadas => MedalhaJogadas(
      tamanho: t,
      jogadas: Ganchos.jogadasPorVideo,
    ),
    _ => MedalhaJogadas(tamanho: t),
  };

  @override
  Widget build(BuildContext context) {
    final p = oferta.principal;
    final s = oferta.secundaria;
    final toca = aguardando ? null : aoEscolher;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Entrada(
          atraso: const Duration(milliseconds: 250),
          de: const Offset(0, 18),
          child: BotaoCompra(
            texto: _texto(p),
            detalhe: _detalhe(p),
            preco: preco(p),
            icone: _icone(p, 52),
            estilo: _video(p) ? EstiloCompra.video : EstiloCompra.compra,
            rotulo: [_texto(p), _detalhe(p), ?preco(p)].join(', '),
            atrasoPulso: const Duration(milliseconds: 600),
            aoTocar: toca == null ? null : () => toca(p),
          ),
        ),
        if (s != null) ...[
          const SizedBox(height: 10),
          Entrada(
            atraso: const Duration(milliseconds: 380),
            child: BotaoCapi(
              texto: _textoSecundario(s),
              icone: _video(s) ? Icons.play_circle_fill_rounded : null,
              prefixo: _video(s) ? null : _icone(s, 26),
              estilo: _video(s) ? EstiloBotao.azul : EstiloBotao.ouro,
              altura: 48,
              tamanhoTexto: 19,
              aoTocar: toca == null ? null : () => toca(s),
            ),
          ),
        ],
        const SizedBox(height: 4),
        BotaoNaoObrigado(
          texto: tr('Não, obrigado'),
          aoTocar: aguardando ? null : aoRecusar,
        ),
      ],
    );
  }
}
