import 'package:flutter/widgets.dart';

import '../game/ganchos.dart';
import '../ofertas/motor_ofertas.dart';
import '../promo/mais_jogos.dart';
import '../screens/ofertas_telas.dart';
import '../screens/rotas.dart';
import '../services/vendas.dart';
import '../shop/carteira.dart';
import 'ad_service.dart';

/// Os [Ganchos] do jogo com a política de anúncios, as ofertas e o registro.
/// O [context] é o da tela que abre o `JogoScreen` (mapa ou menu), que fica
/// montada por baixo da partida.
///
/// Modos competitivos não passam por aqui: o jogo não chama ganchos neles.
Ganchos ganchosDoApp(BuildContext context, DadosApp dados) {
  final d = dados.dinheiro;
  if (d == null) return const Ganchos();
  final vendas = dados.vendas;
  vendas?.contexto = () => context.mounted ? context : null;
  return montaGanchos(
    context,
    anuncios: d.anuncios,
    carteira: d.carteira,
    vendas: vendas,
    desafiarAmigo: () {
      if (context.mounted) Rotas.abre(context, Rotas.duelo, dados);
    },
  );
}

/// A montagem em si, sem depender das telas, para os testes.
Ganchos montaGanchos(
  BuildContext context, {
  required Anuncios anuncios,
  required Carteira carteira,
  Vendas? vendas,
  void Function()? desafiarAmigo,
}) => Ganchos(
  videoContinuar: anuncios.temVideo
      ? () async {
          if (!context.mounted) return false;
          return anuncios.video(context);
        }
      : null,
  // Sem pacote guardado não há botão: a compra é feita antes da partida.
  comprarContinuar: carteira.continuacoes > 0 ? carteira.usaContinuacao : null,
  aoSairDaFase: (fase, {venceu = false}) async {
    if (!context.mounted) return;
    // Depois de uma vitória, no máximo uma coisa: o pacote, o pedido do
    // lembrete ou a propaganda dos outros jogos. Aí não há intersticial.
    if (venceu && vendas != null && await _aposVitoria(context, vendas)) {
      return;
    }
    if (!context.mounted) return;
    await anuncios.entreFases(context, fase);
  },
  desafiarAmigo: desafiarAmigo,
  vendas: vendas,
);

Future<bool> _aposVitoria(BuildContext context, Vendas vendas) async {
  switch (vendas.aposVitoria()) {
    case AposVitoria.boasVindas:
      await mostraBoasVindas(context, vendas);
      return true;
    case AposVitoria.pedirLembrete:
      final lembretes = vendas.lembretes;
      if (lembretes == null) return false;
      vendas.perfil.marcaPermissaoPedida();
      if (await mostraConviteLembrete(context)) {
        await lembretes.pede();
      } else {
        await lembretes.ajustes.defineLembrete(false);
      }
      return true;
    case AposVitoria.maisJogos:
      vendas.perfil.marcaPromo(vendas.relogio());
      vendas.perfil.ofertaExibida();
      vendas.analise.ofertaExibida('mais_jogos', vendas.perfil.faseAtual);
      await mostraMaisJogos(context, vendas.analise);
      return true;
    case AposVitoria.nada:
      return false;
  }
}
