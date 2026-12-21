import 'dart:async';

import 'package:flutter/material.dart';

import '../analise/analise.dart';
import '../analise/analise_firebase.dart';
import '../desempenho/monitor_quadros.dart';
import '../lembretes/lembretes.dart';
import '../lembretes/notificacoes.dart';
import '../modos/desafio.dart';
import '../modos/duelo.dart';
import '../retencao/retencao.dart';
import '../services/ajustes.dart';
import '../services/colecao.dart';
import '../services/musica.dart';
import '../services/progresso.dart';
import '../services/sons.dart';
import '../services/vendas.dart';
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
    this.vendas,
    this.lembretes,
    this.retencao,
    Analise? analise,
  }) : analise = analise ?? const SemAnalise();

  final Progresso progresso;
  final Ajustes ajustes;
  final Colecao colecao;

  /// Ofertas e perfil do jogador. Null nos testes que não usam.
  final Vendas? vendas;

  /// Lembrete diário. Null nos testes e sem notificações.
  final Lembretes? lembretes;

  /// Registro de comportamento (Firebase quando configurado).
  final Analise analise;

  /// Sequência de dias e Colheita da semana. Null nos testes que não usam.
  final Retencao? retencao;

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
    // O Firebase inicia por trás; até lá os eventos esperam na fila.
    final analise = AnaliseEncaminhada(ligada: ajustes.estatisticas);
    unawaited(
      AnaliseFirebase.tenta(ligada: ajustes.estatisticas)
          .then((a) => analise.liga(a ?? const SemAnalise())),
    );
    final vendas = Vendas.carrega(prefs, analise: analise, dinheiro: dinheiro);
    final retencao = Retencao(
      prefs,
      carteira: dinheiro.carteira,
      analise: analise,
    );
    final lembretes = Lembretes(
      notificacoes: Notificacoes.daPlataforma(),
      ajustes: ajustes,
      perfil: vendas.perfil,
      analise: analise,
      sequenciaNoDia: retencao.sequenciaEsperando,
    );
    // O lembrete de amanhã fala da sequência que acabou de crescer.
    retencao.aoFecharDia = () =>
        unawaited(lembretes.reagenda().catchError((Object _) {}));
    vendas.lembretes = lembretes;
    _Sessoes(vendas, lembretes).comeca();
    unawaited(lembretes.inicia().catchError((Object _) {}));
    MonitorQuadros(analise: analise, prefs: prefs).inicia();
    return DadosApp(
      progresso: progresso,
      ajustes: ajustes,
      colecao: ColecaoLoja(progresso, prefs, dinheiro.carteira),
      dinheiro: dinheiro,
      convites: convitesDoAparelho,
      vendas: vendas,
      lembretes: lembretes,
      retencao: retencao,
      analise: analise,
    );
  }
}

/// Conta as sessões: a abertura e cada volta depois de 30 minutos fora.
class _Sessoes {
  _Sessoes(this.vendas, this.lembretes);

  static const pausaLonga = Duration(minutes: 30);
  static _Sessoes? _atual;

  final Vendas vendas;
  final Lembretes lembretes;
  DateTime? _saiu;
  AppLifecycleListener? _ouvinte;

  void comeca() {
    _atual?._ouvinte?.dispose();
    _atual = this;
    final p = vendas.perfil;
    vendas.analise.aberturaApp(primeira: p.sessoes == 0);
    _nova();
    _ouvinte = AppLifecycleListener(
      onHide: () => _saiu = DateTime.now(),
      onShow: () {
        final saiu = _saiu;
        _saiu = null;
        if (saiu != null && DateTime.now().difference(saiu) >= pausaLonga) {
          _nova();
          unawaited(lembretes.reagenda());
        }
      },
    );
  }

  void _nova() {
    final agora = DateTime.now();
    vendas.perfil.novaSessao(agora);
    vendas.analise.sessao(numero: vendas.perfil.sessoes, horaDoDia: agora.hour);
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
