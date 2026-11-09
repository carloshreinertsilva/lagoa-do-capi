import 'package:flutter/widgets.dart';

import '../game/ganchos.dart';
import '../screens/rotas.dart';
import '../shop/carteira.dart';
import 'ad_service.dart';

/// Os [Ganchos] do jogo com a política de anúncios e os pacotes. O [context]
/// é o da tela que abre o `JogoScreen` (mapa ou menu), que fica montada por
/// baixo da partida.
///
/// Modos competitivos não passam por aqui: o jogo não chama ganchos neles.
Ganchos ganchosDoApp(BuildContext context, DadosApp dados) {
  final d = dados.dinheiro;
  if (d == null) return const Ganchos();
  return montaGanchos(context, anuncios: d.anuncios, carteira: d.carteira);
}

/// A montagem em si, sem depender das telas, para os testes.
Ganchos montaGanchos(
  BuildContext context, {
  required Anuncios anuncios,
  required Carteira carteira,
}) => Ganchos(
  videoContinuar: anuncios.temVideo
      ? () async {
          if (!context.mounted) return false;
          return anuncios.video(context);
        }
      : null,
  // Sem pacote guardado não há botão: a compra é feita antes da partida.
  comprarContinuar: carteira.continuacoes > 0 ? carteira.usaContinuacao : null,
  aoSairDaFase: (fase) async {
    if (!context.mounted) return;
    await anuncios.entreFases(context, fase);
  },
);
