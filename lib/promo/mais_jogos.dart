import 'package:flutter/material.dart';

import '../analise/analise.dart';
import '../l10n/idioma.dart';
import '../ui/abrir_link.dart';
import '../ui/kit.dart';
import '../ui/palette.dart';

/// Um jogo do Capi na Play Store.
class JogoCapi {
  const JogoCapi(this.id, this.nome, this.pacote, this.frase);

  /// Nome curto para o registro e para o ícone em `assets/promo/`.
  final String id;
  final String nome;
  final String pacote;

  /// Chamada em português (chave do `tr`).
  final String frase;

  String get icone => 'assets/promo/$id.webp';

  /// Ficha da Play com a origem marcada, para saber quantos vieram daqui.
  String get link =>
      'https://play.google.com/store/apps/details?id=$pacote'
      '&referrer=utm_source%3Dcapimatch%26utm_medium%3Dpromo';
}

const jogosDoCapi = [
  JogoCapi(
    'capiblocks',
    'CapiBlocks',
    'com.capiblocks.app',
    'Encaixe blocos e faça combos',
  ),
  JogoCapi(
    'capiwisp',
    'CapiWisp!',
    'br.dev.chstech.wisp',
    'Guie o Capi pelo rio',
  ),
  JogoCapi(
    'capifind',
    'CapiFind!',
    'com.capifind.app',
    'Ache as capivaras escondidas',
  ),
];

Future<void> abreJogo(
  BuildContext context,
  JogoCapi j,
  Analise analise,
  String onde,
) async {
  analise.promoClicada(j.id, onde);
  final ok = await abrirLink(j.link);
  if (!ok && context.mounted) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(tr('Procure {n} na Play Store.', {'n': j.nome}))),
    );
  }
}

/// Cartão "Mais jogos do Capi": os três jogos lado a lado, cada um com o
/// ícone quicando e o botão "Ver". [compacto] para o menu.
class CartaoMaisJogos extends StatelessWidget {
  const CartaoMaisJogos({
    super.key,
    required this.analise,
    required this.onde,
    this.compacto = false,
  });

  final Analise analise;

  /// De onde veio o toque (`menu`, `vitoria`, `vitrine`).
  final String onde;
  final bool compacto;

  @override
  Widget build(BuildContext context) {
    final icone = compacto ? 54.0 : 72.0;
    return PainelCapi(
      raio: 22,
      padding: EdgeInsets.fromLTRB(10, compacto ? 8 : 12, 10, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextoContorno(
            tr('Mais jogos do Capi'),
            tamanho: compacto ? 18 : 22,
            cor: const Color(0xFFFFF3CF),
            maxLinhas: 1,
          ),
          SizedBox(height: compacto ? 6 : 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, j) in jogosDoCapi.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _JogoNoCartao(
                    jogo: j,
                    icone: icone,
                    compacto: compacto,
                    indice: i,
                    aoTocar: () => abreJogo(context, j, analise, onde),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _JogoNoCartao extends StatelessWidget {
  const _JogoNoCartao({
    required this.jogo,
    required this.icone,
    required this.compacto,
    required this.indice,
    required this.aoTocar,
  });

  final JogoCapi jogo;
  final double icone;
  final bool compacto;
  final int indice;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final imagem = Container(
      width: icone,
      height: icone,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(icone * 0.24),
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: Kit.sombrasLigadas
            ? const [BoxShadow(color: Color(0x660B2A5C), offset: Offset(0, 3))]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(icone * 0.2),
        child: Image.asset(jogo.icone, fit: BoxFit.cover),
      ),
    );
    return Semantics(
      button: true,
      label: tr('Ver {n} na Play Store', {'n': jogo.nome}),
      excludeSemantics: true,
      onTap: aoTocar,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: aoTocar,
        child: Column(
          children: [
            Flutuar(
              amplitude: 3,
              periodo: Duration(milliseconds: 2400 + indice * 300),
              child: imagem,
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: TextoContorno(jogo.nome, tamanho: 15, maxLinhas: 1),
            ),
            if (!compacto)
              Text(
                tr(jogo.frase),
                textAlign: TextAlign.center,
                maxLines: 2,
                style: corpo(12, Cores.suave),
              ),
            const SizedBox(height: 4),
            BotaoCapi(
              texto: tr('Ver'),
              estilo: EstiloBotao.azul,
              altura: compacto ? 30 : 34,
              tamanhoTexto: compacto ? 14 : 16,
              rotulo: tr('Ver {n} na Play Store', {'n': jogo.nome}),
              aoTocar: aoTocar,
            ),
          ],
        ),
      ),
    );
  }
}

/// A propaganda depois de uma vitória: cartão por cima de tudo, fecha com
/// "Agora não".
Future<void> mostraMaisJogos(BuildContext context, Analise analise) =>
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: tr('Fechar'),
      barrierColor: const Color(0xB30B2A5C),
      transitionDuration: const Duration(milliseconds: 260),
      transitionBuilder: (_, a, _, filho) => ScaleTransition(
        scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
        child: FadeTransition(opacity: a, child: filho),
      ),
      pageBuilder: (d, _, _) => Center(
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CartaoMaisJogos(analise: analise, onde: 'vitoria'),
                  const SizedBox(height: 10),
                  BotaoCapi(
                    texto: tr('Agora não'),
                    estilo: EstiloBotao.neutro,
                    altura: 44,
                    tamanhoTexto: 17,
                    aoTocar: () => Navigator.of(d).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
