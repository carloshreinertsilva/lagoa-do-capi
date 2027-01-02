import 'package:flutter/widgets.dart';

import '../game/ganchos.dart';
import '../ofertas/motor_ofertas.dart';
import '../promo/mais_jogos.dart';
import '../retencao/retencao.dart';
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
    retencao: dados.retencao,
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
  Retencao? retencao,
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
    if (!venceu) {
      _registra(vendas, await anuncios.entreFases(context, fase));
      return;
    }
    // Depois de uma vitória, no máximo um aviso. Quem decide a ordem é
    // [avisoAposVitoria]; o intersticial ainda passa pela AdPolicy.
    final aviso = avisoAposVitoria(
      vendas,
      intersticial: anuncios.podeEntreFases(fase),
    );
    await _mostra(context, aviso, vendas, anuncios);
  },
  aoTentarDeNovo: (fase) async {
    if (!context.mounted) return;
    _registra(
      vendas,
      await anuncios.entreFases(context, fase, tentarDeNovo: true),
    );
  },
  desafiarAmigo: desafiarAmigo,
  vendas: vendas,
  aoFimDaPartida: retencao?.fimDePartida,
  reforco: vendas == null
      ? null
      : (context, f) => mostraReforco(context, vendas, f),
);

void _registra(Vendas? vendas, bool apareceu) {
  if (apareceu) {
    vendas?.analise.anuncio(tipo: 'intersticial', completo: true);
  }
}

/// O único aviso depois de uma vitória. Sem vendas (testes, web sem loja),
/// só o intersticial disputa a vez.
AposVitoria avisoAposVitoria(Vendas? vendas, {required bool intersticial}) {
  if (vendas != null) return vendas.aposVitoria(intersticial: intersticial);
  return intersticial ? AposVitoria.intersticial : AposVitoria.nada;
}

Future<void> _mostra(
  BuildContext context,
  AposVitoria aviso,
  Vendas? vendas,
  Anuncios anuncios,
) async {
  switch (aviso) {
    case AposVitoria.boasVindas:
      await mostraBoasVindas(context, vendas!);
    case AposVitoria.pedirLembrete:
      final lembretes = vendas!.lembretes;
      if (lembretes == null) return;
      vendas.perfil.marcaPermissaoPedida();
      if (await mostraConviteLembrete(context)) {
        await lembretes.pede();
      } else {
        await lembretes.ajustes.defineLembrete(false);
      }
    case AposVitoria.maisJogos:
      vendas!.perfil.marcaPromo(vendas.relogio());
      vendas.perfil.ofertaExibida();
      vendas.analise.ofertaExibida('mais_jogos', vendas.perfil.faseAtual);
      await mostraMaisJogos(context, vendas.analise);
    case AposVitoria.intersticial:
      _registra(vendas, await anuncios.mostraIntersticial(context));
    case AposVitoria.nada:
      return;
  }
}
