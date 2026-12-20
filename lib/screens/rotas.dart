import 'dart:async';

import 'package:flutter/material.dart';

import '../modos/desafio.dart';
import '../modos/duelo.dart';
import '../services/ajustes.dart';
import '../services/colecao.dart';
import '../services/musica.dart';
import '../services/progresso.dart';
import '../services/sons.dart';
import '../shop/colecao_loja.dart';
import '../shop/dinheiro.dart';
import '../shop/loja_service.dart';
import '../ui/kit.dart';
import 'ajustes_screen.dart';
import 'colecao_screen.dart';
import 'loja_screen.dart';
import 'mapa_screen.dart';
import 'passe_screen.dart';

/// O que as telas compartilham, carregado na abertura.
class DadosApp {
  const DadosApp({
    required this.progresso,
    required this.ajustes,
    required this.colecao,
    this.dinheiro,
    this.convites,
  });

  final Progresso progresso;
  final Ajustes ajustes;
  final Colecao colecao;

  /// Anúncios, loja e carteira. [carrega] sempre preenche; só testes deixam
  /// nulo.
  final Dinheiro? dinheiro;

  /// Convites de duelo vindos de links. Null nos testes.
  final Stream<DueloConvite> Function()? convites;

  /// Nunca falha: sem armazenamento, o jogo segue com dados em memória.
  static Future<DadosApp> carrega() async {
    final prefs = await obtemPreferencias();
    final ajustes = Ajustes(prefs);
    final progresso = Progresso(prefs);
    if (ajustes.som) unawaited(Sons.carrega());
    unawaited(Musica.inicia());
    final dinheiro = Dinheiro.monta(progresso, prefs)..inicia();
    if (dinheiro.loja is! SemLoja) {
      Rotas.restaurarCompras = dinheiro.loja.restaurar;
    }
    return DadosApp(
      progresso: progresso,
      ajustes: ajustes,
      colecao: ColecaoLoja(progresso, prefs, dinheiro.carteira),
      dinheiro: dinheiro,
      convites: convitesDoAparelho,
    );
  }
}

typedef ConstrutorTela = Widget Function(BuildContext context, DadosApp dados);

/// Nomes de rota e construtores das telas do menu.
abstract final class Rotas {
  static const mapa = '/mapa';
  static const colecao = '/colecao';
  static const ajustes = '/ajustes';
  static const desafio = '/desafio';
  static const duelo = '/duelo';
  static const loja = '/loja';
  static const passe = '/passe';

  static final construtores = <String, ConstrutorTela>{
    mapa: (_, d) => MapaScreen(dados: d),
    colecao: (_, d) => ColecaoScreen(dados: d),
    ajustes: (_, d) => AjustesScreen(dados: d),
    desafio: (_, d) => DesafioScreen(dados: d),
    duelo: (_, d) => DueloScreen(dados: d),
    loja: (_, d) => LojaScreen(dados: d),
    passe: (_, d) => PasseScreen(dados: d),
  };

  /// Restaurar compras. Null até a loja existir.
  static Future<void> Function()? restaurarCompras;

  static Route<void> rota(String nome, DadosApp dados) => rotaCapi<void>(
    (c) => construtores[nome]!(c, dados),
    settings: RouteSettings(name: nome),
  );

  static Future<void> abre(BuildContext context, String nome, DadosApp dados) =>
      Navigator.of(context).push(rota(nome, dados));
}
