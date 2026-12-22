import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ads/ad_service.dart';
import '../ads/admob.dart';
import '../core/passe.dart';
import '../services/progresso.dart';
import 'carteira.dart';
import 'loja_service.dart';

/// Build de demonstração (`--dart-define=CAPI_DEMO=true`): a web usa a loja
/// simulada e o anúncio de teste, para conferir as ofertas no navegador.
const demonstracao = bool.fromEnvironment('CAPI_DEMO');

/// Anúncios, loja e carteira, prontos para as telas.
class Dinheiro {
  Dinheiro({
    required this.carteira,
    required this.loja,
    required this.anuncios,
  });

  final Carteira carteira;
  final LojaService loja;
  final Anuncios anuncios;

  /// Escolhe a loja e os anúncios da plataforma. Em testes e na web nunca
  /// chega perto dos SDKs.
  static Dinheiro monta(Progresso progresso, SharedPreferences prefs) {
    final carteira = Carteira(progresso, prefs);
    unawaited(carteira.registraPrimeiraAbertura());
    // Guarda o ponto de partida dos pontos da temporada.
    PasseDoCapi.pontos(carteira, DateTime.now());
    final simula = kDebugMode || demonstracao;
    final loja =
        LojaService.daPlataforma(carteira) ??
        (simula ? LojaSimulada(carteira) : SemLoja(carteira));
    final servico = criaAdMob() ?? (simula ? AnunciosDeTeste() : SemAnuncios());
    return Dinheiro(
      carteira: carteira,
      loja: loja,
      anuncios: Anuncios(servico, carteira),
    );
  }

  /// Liga a loja e os anúncios sem atrasar a abertura. Falha aqui nunca
  /// derruba o jogo.
  void inicia() {
    unawaited(loja.iniciar().catchError(_registra));
    unawaited(anuncios.inicia().catchError(_registra));
  }

  static void _registra(Object e) => debugPrint('Dinheiro: $e');
}
