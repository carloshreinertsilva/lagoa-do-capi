import 'package:flutter/material.dart';

import '../l10n/textos_loja.dart';
import '../shop/carteira.dart';
import 'ad_policy.dart';

/// Mostra anúncios: AdMob no Android e no iOS (`admob_service.dart`),
/// [SemAnuncios] na web publicada, [AnunciosDeTeste] em depuração e nos
/// testes.
abstract class AdService {
  /// Se o vídeo com recompensa existe. Sem ele, o jogo não oferece vídeo.
  bool get temVideo;

  /// Se a lei da região obriga a oferecer um jeito de mudar o consentimento.
  bool get pedeOpcoesDePrivacidade;

  /// Pede o consentimento onde a lei exige e deixa os anúncios carregados.
  Future<void> inicia();

  Future<void> mostraOpcoesDePrivacidade();

  /// True quando o jogador assistiu até o fim e ganhou a recompensa.
  Future<bool> mostraVideo(BuildContext context);

  /// True quando um anúncio apareceu de verdade.
  Future<bool> mostraIntersticial(BuildContext context);
}

/// Sem anúncios e sem oferta de vídeo.
class SemAnuncios implements AdService {
  @override
  bool get temVideo => false;

  @override
  bool get pedeOpcoesDePrivacidade => false;

  @override
  Future<void> inicia() async {}

  @override
  Future<void> mostraOpcoesDePrivacidade() async {}

  @override
  Future<bool> mostraVideo(BuildContext context) => Future.value(false);

  @override
  Future<bool> mostraIntersticial(BuildContext context) => Future.value(false);
}

/// Depuração: uma tela preta faz o papel do anúncio, sem tocar no SDK.
class AnunciosDeTeste implements AdService {
  @override
  bool get temVideo => true;

  @override
  bool get pedeOpcoesDePrivacidade => false;

  @override
  Future<void> inicia() async {}

  @override
  Future<void> mostraOpcoesDePrivacidade() async {}

  @override
  Future<bool> mostraVideo(BuildContext context) =>
      _mostra(context, trLoja('Anúncio com recompensa (teste)'));

  @override
  Future<bool> mostraIntersticial(BuildContext context) =>
      _mostra(context, trLoja('Anúncio entre fases (teste)'));

  Future<bool> _mostra(BuildContext context, String texto) async {
    final r = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false,
      pageBuilder: (context, _, _) => _AnuncioFalso(texto: texto),
    );
    return r ?? false;
  }
}

class _AnuncioFalso extends StatefulWidget {
  const _AnuncioFalso({required this.texto});
  final String texto;

  @override
  State<_AnuncioFalso> createState() => _AnuncioFalsoState();
}

class _AnuncioFalsoState extends State<_AnuncioFalso> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) Navigator.of(context).pop(true);
    });
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.black,
    child: Center(
      child: Text(
        widget.texto,
        style: const TextStyle(color: Colors.white70, fontSize: 18),
      ),
    ),
  );
}

/// Aplica a [AdPolicy] e lembra do último anúncio de tela cheia, mesmo depois
/// de fechar o jogo.
class Anuncios {
  Anuncios(
    this.servico,
    this.carteira, {
    this.politica = const AdPolicy(),
    DateTime? inicioDaSessao,
  }) : inicioDaSessao = inicioDaSessao ?? DateTime.now();

  final AdService servico;
  final Carteira carteira;
  final AdPolicy politica;
  final DateTime inicioDaSessao;

  bool get temVideo => servico.temVideo;
  bool get pedeOpcoesDePrivacidade => servico.pedeOpcoesDePrivacidade;

  Future<void> inicia() => servico.inicia();
  Future<void> mostraOpcoesDePrivacidade() =>
      servico.mostraOpcoesDePrivacidade();

  Future<bool> video(BuildContext context) async {
    final ok = await servico.mostraVideo(context);
    await carteira.marcaTelaCheia(DateTime.now());
    return ok;
  }

  /// A [AdPolicy] deixa mostrar um intersticial agora, ao sair da [fase]?
  bool podeEntreFases(int fase, {DateTime? agora, bool tentarDeNovo = false}) =>
      politica.podeIntersticial(
        agora: agora ?? DateTime.now(),
        faseConcluida: fase,
        inicioDaSessao: inicioDaSessao,
        ultimoTelaCheia: carteira.ultimoTelaCheia,
        semAnuncios: carteira.semAnuncios,
        tentarDeNovo: tentarDeNovo,
      );

  /// Mostra o intersticial sem perguntar de novo à política (quem chama já
  /// conferiu com [podeEntreFases]).
  /// Devolve true se ele apareceu.
  Future<bool> mostraIntersticial(
    BuildContext context, {
    DateTime? agora,
  }) async {
    if (!await servico.mostraIntersticial(context)) return false;
    await carteira.marcaTelaCheia(agora ?? DateTime.now());
    return true;
  }

  /// Chamado ao sair de uma fase terminada ou no "Tentar de novo", nunca
  /// durante a partida. Devolve true se o anúncio apareceu.
  Future<bool> entreFases(
    BuildContext context,
    int fase, {
    DateTime? agora,
    bool tentarDeNovo = false,
  }) async {
    final quando = agora ?? DateTime.now();
    if (!podeEntreFases(fase, agora: quando, tentarDeNovo: tentarDeNovo)) {
      return false;
    }
    return mostraIntersticial(context, agora: quando);
  }
}
