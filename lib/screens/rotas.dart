import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/idioma.dart';
import '../services/ajustes.dart';
import '../services/colecao.dart';
import '../services/progresso.dart';
import '../services/sons.dart';
import '../shop/colecao_loja.dart';
import '../shop/dinheiro.dart';
import '../shop/loja_service.dart';
import '../ui/palette.dart';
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
  });

  final Progresso progresso;
  final Ajustes ajustes;
  final Colecao colecao;

  /// Anúncios, loja e carteira. Null onde a loja não foi ligada.
  final Dinheiro? dinheiro;

  /// Nunca falha: sem armazenamento, o jogo segue com dados em memória.
  static Future<DadosApp> carrega() async {
    final prefs = await obtemPreferencias();
    final ajustes = Ajustes(prefs);
    final progresso = Progresso(prefs);
    if (ajustes.som) unawaited(Sons.carrega());
    final dinheiro = Dinheiro.monta(progresso, prefs)..inicia();
    if (dinheiro.loja is! SemLoja) {
      Rotas.restaurarCompras = dinheiro.loja.restaurar;
    }
    return DadosApp(
      progresso: progresso,
      ajustes: ajustes,
      colecao: ColecaoLoja(progresso, prefs, dinheiro.carteira),
      dinheiro: dinheiro,
    );
  }
}

typedef ConstrutorTela = Widget Function(BuildContext context, DadosApp dados);

/// Nomes de rota e construtores. Os agentes de modos e loja trocam a entrada
/// da sua tela em [construtores], sem mexer no menu.
abstract final class Rotas {
  static const mapa = '/mapa';
  static const colecao = '/colecao';
  static const ajustes = '/ajustes';
  static const desafio = '/desafio';
  static const duelo = '/duelo';
  static const loja = '/loja';
  static const passe = '/passe';

  static final construtores = <String, ConstrutorTela>{
    mapa: (_, d) => MapaScreen(progresso: d.progresso),
    colecao: (_, d) => ColecaoScreen(dados: d),
    ajustes: (_, d) => AjustesScreen(dados: d),
    desafio: (_, d) => EmBreveScreen(nome: tr('Desafio do dia')),
    duelo: (_, d) => EmBreveScreen(nome: tr('Duelo')),
    loja: (_, d) => d.dinheiro == null
        ? EmBreveScreen(nome: tr('Loja'))
        : LojaScreen(dados: d),
    passe: (_, d) => d.dinheiro == null
        ? EmBreveScreen(nome: tr('Loja'))
        : PasseScreen(dados: d),
  };

  /// Restaurar compras. Null até a loja existir.
  static Future<void> Function()? restaurarCompras;

  static Route<void> rota(String nome, DadosApp dados) =>
      MaterialPageRoute<void>(
        settings: RouteSettings(name: nome),
        builder: (c) => construtores[nome]!(c, dados),
      );

  static Future<void> abre(BuildContext context, String nome, DadosApp dados) =>
      Navigator.of(context).push(rota(nome, dados));
}

/// Tela provisória de quem ainda não chegou.
class EmBreveScreen extends StatelessWidget {
  const EmBreveScreen({super.key, required this.nome});
  final String nome;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Container(
      decoration: fundoJogo,
      child: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                button: true,
                label: tr('Voltar'),
                excludeSemantics: true,
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: Cores.texto,
                    size: 28,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        nome,
                        textAlign: TextAlign.center,
                        style: titulo(30, Cores.ouro),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        tr('Em breve na lagoa!'),
                        textAlign: TextAlign.center,
                        style: corpo(18, Cores.suave),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
