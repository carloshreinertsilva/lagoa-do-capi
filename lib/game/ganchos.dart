import 'package:flutter/widgets.dart' show BuildContext;

import '../analise/analise.dart';
import '../core/lagoa.dart' show Ferramenta;
import '../ofertas/motor_ofertas.dart';
import '../retencao/retencao.dart' show FimDePartida;

/// Pontos de ligação do jogo com anúncios, loja e registro. Com todos nulos,
/// o jogo funciona e o cartão de derrota só oferece "Tentar de novo".
///
/// Em modo (desafio, duelo) nenhum destes é chamado.
class Ganchos {
  const Ganchos({
    this.videoContinuar,
    this.comprarContinuar,
    this.aoSairDaFase,
    this.aoTentarDeNovo,
    this.desafiarAmigo,
    this.vendas,
    this.aoFimDaPartida,
    this.reforco,
  });

  /// O vídeo dá menos que a compra, de propósito.
  static const jogadasPorVideo = 2, jogadasPorPacote = 5;

  /// Mostra o vídeo; true se foi assistido até o fim. Dá [jogadasPorVideo]
  /// jogadas, uma vez por tentativa. Só vale sem [vendas].
  final Future<bool> Function()? videoContinuar;

  /// Gasta um uso guardado; true se deu certo. Dá [jogadasPorPacote]
  /// jogadas a cada uso. Só vale sem [vendas].
  final Future<bool> Function()? comprarContinuar;

  /// Chamado quando o jogador sai de uma fase terminada, antes de ir para a
  /// próxima ou para o mapa: é a vez do intersticial (ou de outra coisa
  /// depois de uma vitória).
  final Future<void> Function(int fase, {bool venceu})? aoSairDaFase;

  /// Chamado no "Tentar de novo", antes de a fase recomeçar.
  final Future<void> Function(int fase)? aoTentarDeNovo;

  /// "Desafiar um amigo" na vitória.
  final void Function()? desafiarAmigo;

  /// Ofertas e registro da campanha. Com ela, o cartão de derrota usa as
  /// ofertas do [MotorOfertas] no lugar de [videoContinuar] e
  /// [comprarContinuar].
  final VendasDoJogo? vendas;

  /// Abre a compra de uma ferramenta que acabou no meio da fase; true se o
  /// saldo mudou. Null: só o aviso de como ganhar mais.
  final Future<bool> Function(BuildContext context, Ferramenta f)? reforco;

  /// Fim de uma partida da campanha (vitória ou jogadas acabaram), com as
  /// frutas de cada cor que saíram desde o último fim desta tentativa. Conta
  /// a sequência de dias e a Colheita da semana; devolve o aviso discreto.
  final Future<FimDePartida?> Function({
    required bool venceu,
    required List<int> frutas,
  })?
  aoFimDaPartida;
}

/// Resultado de uma opção de oferta.
enum Pagamento { ok, pendente, falhou }

/// O que a tela de jogo precisa saber de ofertas e registro, sem conhecer a
/// loja, os anúncios nem o Firebase.
abstract class VendasDoJogo {
  Analise get analise;

  /// Começo de uma tentativa; devolve o número dela na fase.
  int iniciaFase(int fase);

  /// O tabuleiro terminou (vitória ou jogadas acabaram).
  void terminaFase(
    int fase, {
    required bool venceu,
    required int restantes,
    required int faltou,
    required int estrelas,
    required bool continuou,
  });

  /// Saiu no meio da partida.
  void desistiu(int fase, {required int restantes});

  /// Oferta do cartão de derrota, ou null.
  Oferta? ofertaDerrota(int fase, {required bool jaOfereceu});

  void exibiu(Oferta oferta, int fase);
  void recusou(Oferta oferta, int fase);

  /// Executa a opção (compra, vídeo, uso guardado). O [Pagamento.ok] das
  /// opções de jogadas já significa jogadas para usar agora: +5 na compra ou
  /// no uso guardado, +2 no vídeo.
  Future<Pagamento> executa(Opcao opcao, int fase);

  /// Preço da opção, como a loja mostra ("R$ 1,90"); null se não é compra.
  String? preco(Opcao opcao);

  /// Usos de +5 jogadas guardados.
  int get guardadas;

  /// Há como repor uma ferramenta agora (loja ou vídeo).
  bool get repoeFerramenta;
}
