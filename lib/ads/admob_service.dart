import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../l10n/textos_loja.dart';
import 'ad_config.dart';
import 'ad_service.dart';

AdService? criaAdMob() =>
    Platform.isAndroid || Platform.isIOS ? AdMobService() : null;

/// Anúncios reais pelo Google AdMob. Primeiro pede o consentimento onde a lei
/// exige (mensagem do UMP) e depois mantém um vídeo e um intersticial
/// carregados. Todo pedido sai como anúncio não personalizado.
class AdMobService implements AdService {
  /// Anúncios carregados vencem em uma hora.
  static const _validade = Duration(minutes: 55);

  /// Quanto o jogador espera por um vídeo ainda carregando.
  static const _esperaVideo = Duration(seconds: 8);

  static const _pedido = AdRequest(nonPersonalizedAds: true);

  bool _podePedir = false;
  bool _sdkIniciado = false;
  bool _pedeOpcoes = false;

  RewardedAd? _video;
  DateTime? _videoEm;
  Completer<void>? _carregandoVideo;

  InterstitialAd? _intersticial;
  DateTime? _intersticialEm;
  bool _carregandoIntersticial = false;

  /// Novas tentativas depois de uma falha: 15 s, 30 s, 1 min, 2 min e daí em
  /// diante a cada 4 min.
  int _falhasVideo = 0, _falhasIntersticial = 0;
  Timer? _deNovoVideo, _deNovoIntersticial;

  static Duration _espera(int falhas) =>
      Duration(seconds: 15 * (1 << (falhas - 1).clamp(0, 4)));

  @override
  bool get temVideo => true;

  @override
  bool get pedeOpcoesDePrivacidade => _pedeOpcoes;

  @override
  Future<void> inicia() async {
    // O consentimento de uma sessão anterior fica guardado: os anúncios já
    // podem carregar enquanto a informação atualiza.
    await _depoisDoConsentimento();
    final pronto = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired((_) {
        if (!pronto.isCompleted) pronto.complete();
      }),
      (_) {
        if (!pronto.isCompleted) pronto.complete();
      },
    );
    await pronto.future;
    await _depoisDoConsentimento();
  }

  Future<void> _depoisDoConsentimento() async {
    _pedeOpcoes =
        await ConsentInformation.instance
            .getPrivacyOptionsRequirementStatus() ==
        PrivacyOptionsRequirementStatus.required;
    _podePedir = await ConsentInformation.instance.canRequestAds();
    if (!_podePedir) return;
    if (!_sdkIniciado) {
      _sdkIniciado = true;
      // Jogo de público geral: só anúncios próprios para todas as idades.
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(maxAdContentRating: MaxAdContentRating.pg),
      );
      await MobileAds.instance.initialize();
    }
    _carregaVideo();
    _carregaIntersticial();
  }

  @override
  Future<void> mostraOpcoesDePrivacidade() async {
    final pronto = Completer<void>();
    await ConsentForm.showPrivacyOptionsForm((_) => pronto.complete());
    await pronto.future;
    await _depoisDoConsentimento();
  }

  static bool _valido(DateTime? em) =>
      em != null && DateTime.now().difference(em) < _validade;

  void _carregaVideo() {
    if (!_podePedir || _carregandoVideo != null) return;
    if (_video != null) {
      if (_valido(_videoEm)) return;
      _video!.dispose();
      _video = null;
    }
    final carregando = _carregandoVideo = Completer<void>();
    RewardedAd.load(
      adUnitId: AdConfig.video,
      request: _pedido,
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _falhasVideo = 0;
          _video = ad;
          _videoEm = DateTime.now();
          _carregandoVideo = null;
          carregando.complete();
        },
        onAdFailedToLoad: (_) {
          _carregandoVideo = null;
          carregando.complete();
          _deNovoVideo?.cancel();
          _deNovoVideo = Timer(_espera(++_falhasVideo), _carregaVideo);
        },
      ),
    );
  }

  void _carregaIntersticial() {
    if (!_podePedir || _carregandoIntersticial) return;
    if (_intersticial != null) {
      if (_valido(_intersticialEm)) return;
      _intersticial!.dispose();
      _intersticial = null;
    }
    _carregandoIntersticial = true;
    InterstitialAd.load(
      adUnitId: AdConfig.intersticial,
      request: _pedido,
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _falhasIntersticial = 0;
          _intersticial = ad;
          _intersticialEm = DateTime.now();
          _carregandoIntersticial = false;
        },
        onAdFailedToLoad: (_) {
          _carregandoIntersticial = false;
          _deNovoIntersticial?.cancel();
          _deNovoIntersticial = Timer(
            _espera(++_falhasIntersticial),
            _carregaIntersticial,
          );
        },
      ),
    );
  }

  @override
  Future<bool> mostraVideo(BuildContext context) async {
    _carregaVideo();
    final carregando = _carregandoVideo;
    if (carregando != null) await _aguardaVideo(context, carregando.future);
    final ad = _video;
    if (ad == null) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              trLoja(
                'Nenhum vídeo disponível agora. Tente de novo daqui a pouco.',
              ),
            ),
          ),
        );
      }
      return false;
    }
    _video = null;
    var ganhou = false;
    final fechou = Completer<bool>();
    void fim(RewardedAd ad) {
      ad.dispose();
      if (!fechou.isCompleted) fechou.complete(ganhou);
      _carregaVideo();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: fim,
      onAdFailedToShowFullScreenContent: (ad, _) => fim(ad),
    );
    await ad.show(onUserEarnedReward: (_, _) => ganhou = true);
    return fechou.future;
  }

  /// Um indicador sobre o jogo enquanto o vídeo termina de carregar.
  Future<void> _aguardaVideo(
    BuildContext context,
    Future<void> carregando,
  ) async {
    final nav = Navigator.of(context);
    var aberto = true;
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => Center(
          child: Semantics(
            label: trLoja('Carregando vídeo'),
            child: const CircularProgressIndicator(),
          ),
        ),
      ).whenComplete(() => aberto = false),
    );
    await carregando.timeout(_esperaVideo, onTimeout: () {});
    if (aberto) nav.pop();
  }

  @override
  Future<bool> mostraIntersticial(BuildContext context) async {
    final ad = _intersticial;
    if (ad == null || !_valido(_intersticialEm)) {
      // Não está pronto: melhor pular do que fazer o jogador esperar.
      _carregaIntersticial();
      return false;
    }
    _intersticial = null;
    final fechou = Completer<bool>();
    void fim(InterstitialAd ad, bool apareceu) {
      ad.dispose();
      if (!fechou.isCompleted) fechou.complete(apareceu);
      _carregaIntersticial();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) => fim(ad, true),
      onAdFailedToShowFullScreenContent: (ad, _) => fim(ad, false),
    );
    await ad.show();
    return fechou.future;
  }
}
