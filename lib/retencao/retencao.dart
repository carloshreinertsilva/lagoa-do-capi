import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../analise/analise.dart';
import '../core/missoes.dart' show indiceDia;
import '../recursos.dart';
import '../services/progresso.dart';
import '../shop/carteira.dart';
import 'colheita.dart';
import 'premio.dart';
import 'sequencia.dart';

/// Um dia da sequência fechado agora, com o prêmio já entregue.
class DiaFechado {
  const DiaFechado(this.dia, this.premio);
  final int dia;
  final Premio premio;
}

/// O que uma partida do mapa rendeu para a sequência e para o cesto.
class FimDePartida {
  const FimDePartida({
    this.dia,
    this.colhidas = 0,
    this.fruta = 0,
    this.degraus = const [],
  });

  /// Dia da sequência fechado nesta vitória (null se hoje já contava).
  final DiaFechado? dia;

  /// Frutas da semana que foram para o cesto, e qual é a fruta.
  final int colhidas, fruta;

  /// Degraus do cesto alcançados agora.
  final List<int> degraus;

  bool get vazio => dia == null && colhidas == 0;
}

/// As frutas de uma tentativa que ainda não foram contadas: depois de
/// continuar (+5 jogadas), o próximo fim só conta o que saiu de novo.
class FrutasDaTentativa {
  List<int> _contadas = const [];

  void recomeca() => _contadas = const [];

  /// O que saiu desde a última contagem, e marca tudo como contado.
  List<int> novas(List<int> coletadas) {
    final novas = [
      for (var i = 0; i < coletadas.length; i++)
        coletadas[i] - (i < _contadas.length ? _contadas[i] : 0),
    ];
    _contadas = List.of(coletadas);
    return novas;
  }
}

/// Prêmios de uma semana que acabou sem resgate, entregues sozinhos.
class EntregaDaSemana {
  const EntregaDaSemana(
    this.premio, {
    required this.cesto,
    required this.fruta,
  });
  final Premio premio;
  final int cesto, fruta;

  Map<String, Object> paraJson() => {
    'premio': premio.paraJson(),
    'cesto': cesto,
    'fruta': fruta,
  };

  static EntregaDaSemana deJson(Map<String, dynamic> j) => EntregaDaSemana(
    Premio.deJson(j['premio'] as Map<String, dynamic>),
    cesto: j['cesto'] as int,
    fruta: j['fruta'] as int,
  );
}

/// Sequência de dias e Colheita da semana: guarda no aparelho, entrega os
/// prêmios (ferramentas e usos de +5 jogadas) e registra as estatísticas.
///
/// Só a campanha (mapa) passa por aqui; o Desafio do dia conta apenas para a
/// sequência e o duelo não conta para nada. O relógio é injetado para os
/// testes.
class Retencao extends ChangeNotifier {
  Retencao(
    this._p, {
    required this.carteira,
    this.analise = const SemAnalise(),
    this.relogio = DateTime.now,
  });

  final SharedPreferences _p;
  final Carteira carteira;
  final Analise analise;
  final DateTime Function() relogio;

  /// Chamado quando um dia da sequência fecha (para reagendar o lembrete).
  VoidCallback? aoFecharDia;

  static const _chaveSeq = 'retencao_sequencia',
      _chaveCesto = 'retencao_colheita',
      _chavePrimeiro = 'retencao_primeiro_dia',
      _chavePainel = 'retencao_painel_dia',
      _chaveEntrega = 'retencao_entrega';

  Progresso get progresso => carteira.progresso;

  int get hoje => indiceDia(relogio());

  // Sequência de dias.

  Sequencia? _seq;

  /// A sequência, já zerada (e registrada) se um dia faltou.
  Sequencia get _sequencia {
    final s = _seq ??= _carregaSeq();
    final perdida = s.zeraSePerdeu(hoje);
    if (perdida > 0) {
      analise.sequenciaPerdida(dias: perdida);
      _salvaSeq();
    }
    return s;
  }

  /// Confere a sequência e a semana (zera o que acabou, entrega o que ficou
  /// no cesto). As telas chamam ao abrir.
  void confere() {
    _sequencia;
    colheita;
  }

  Sequencia _carregaSeq() {
    try {
      final j = _p.getString(_chaveSeq);
      if (j != null) {
        return Sequencia.deJson(jsonDecode(j) as Map<String, dynamic>);
      }
    } catch (_) {}
    return Sequencia();
  }

  void _salvaSeq() =>
      unawaited(_p.setString(_chaveSeq, jsonEncode(_seq!.paraJson())));

  /// Dias seguidos como estão agora (0 sem sequência).
  int get diasSeguidos => _sequencia.atual(hoje);

  bool get venceuHoje => _sequencia.venceuHoje(hoje);

  /// O dia que fecha com uma vitória hoje (ou o que já fechou hoje).
  int get diaDeHoje => _sequencia.diaDeHoje(hoje);

  /// A sequência que espera o jogador no [dia] (para o lembrete): só existe
  /// se o dia anterior fechou a sequência.
  int sequenciaEsperando(DateTime dia) {
    final s = _sequencia;
    return s.dias > 0 && s.ultimoDia == indiceDia(dia) - 1 ? s.dias : 0;
  }

  /// Conta uma vitória do mapa ou o Desafio do dia. Fecha o dia na primeira
  /// vez de cada dia e entrega o prêmio dele.
  Future<DiaFechado?> venceu() async {
    final s = _sequencia;
    final dia = s.vence(hoje);
    if (dia == null) return null;
    _salvaSeq();
    final premio = Sequencia.premio(dia);
    await _credita(premio);
    analise.sequenciaDia(dia: dia, premio: premio.codigo);
    aoFecharDia?.call();
    notifyListeners();
    return DiaFechado(dia, premio);
  }

  // Colheita da semana.

  bool get colheitaLiberada => progresso.liberada >= Recursos.faseColheita;

  EstadoColheita? _cesto;

  /// O cesto desta semana. Na virada, entrega o que ficou sem resgate.
  EstadoColheita get colheita {
    final semana = Colheita.semana(relogio());
    final c = _cesto ??= _carregaCesto(semana);
    if (c.semana == semana) return c;
    _viraSemana(c);
    final novo = _cesto = EstadoColheita(semana: semana);
    _salvaCesto();
    return novo;
  }

  EstadoColheita _carregaCesto(int semana) {
    try {
      final j = _p.getString(_chaveCesto);
      if (j != null) {
        return EstadoColheita.deJson(jsonDecode(j) as Map<String, dynamic>);
      }
    } catch (_) {}
    return EstadoColheita(semana: semana);
  }

  void _salvaCesto() =>
      unawaited(_p.setString(_chaveCesto, jsonEncode(_cesto!.paraJson())));

  void _viraSemana(EstadoColheita velho) {
    if (velho.cesto > 0) {
      analise.colheitaFim(frutas: velho.cesto, degraus: velho.atingidos);
    }
    final pendentes = [
      for (var i = 0; i < Colheita.degraus.length; i++)
        if (velho.podeResgatar(i)) i,
    ];
    final premio = velho.resgataTudo();
    if (premio.vazio) return;
    for (final i in pendentes) {
      analise.colheitaResgate(
        degrau: i + 1,
        premio: Colheita.degraus[i].premio.codigo,
        automatico: true,
      );
    }
    unawaited(_credita(premio));
    // Soma com uma entrega anterior ainda não vista.
    final antes = entregaPendente;
    final entrega = EntregaDaSemana(
      antes == null ? premio : antes.premio + premio,
      cesto: velho.cesto,
      fruta: velho.fruta,
    );
    unawaited(_p.setString(_chaveEntrega, jsonEncode(entrega.paraJson())));
  }

  /// Prêmios entregues sozinhos na virada, esperando o aviso.
  EntregaDaSemana? get entregaPendente {
    final j = _p.getString(_chaveEntrega);
    if (j == null) return null;
    try {
      return EntregaDaSemana.deJson(jsonDecode(j) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> marcaEntregaVista() => _p.remove(_chaveEntrega);

  /// Resgata o degrau [i] (0 a 2) e entrega o prêmio.
  Future<Premio> resgata(int i) async {
    final c = colheita;
    final premio = c.resgata(i);
    if (premio.vazio) return premio;
    _salvaCesto();
    await _credita(premio);
    analise.colheitaResgate(
      degrau: i + 1,
      premio: premio.codigo,
      automatico: false,
    );
    notifyListeners();
    return premio;
  }

  // Partidas.

  /// Fim de uma partida do mapa: [frutas] são as frutas de cada cor que
  /// saíram desde o último aviso desta tentativa. Só a campanha chama.
  Future<FimDePartida> fimDePartida({
    required bool venceu,
    required List<int> frutas,
  }) async {
    final dia = venceu ? await this.venceu() : null;
    var colhidas = 0, fruta = 0;
    var degraus = const <int>[];
    if (colheitaLiberada) {
      final c = colheita;
      fruta = c.fruta;
      colhidas = fruta < frutas.length ? frutas[fruta] : 0;
      if (colhidas > 0) {
        degraus = c.soma(colhidas);
        _salvaCesto();
        for (final i in degraus) {
          analise.colheitaDegrau(degrau: i + 1, frutas: c.cesto);
        }
        notifyListeners();
      }
    }
    return FimDePartida(
      dia: dia,
      colhidas: colhidas,
      fruta: fruta,
      degraus: degraus,
    );
  }

  // Abertura.

  /// O painel da sequência aparece uma vez por dia, a partir do segundo dia
  /// de jogo. Marca como visto ao devolver true.
  bool mostraPainelHoje() {
    final d = hoje;
    final primeiro = _p.getInt(_chavePrimeiro);
    if (primeiro == null) {
      unawaited(_p.setInt(_chavePrimeiro, d));
      return false;
    }
    if (d <= primeiro || _p.getInt(_chavePainel) == d) return false;
    unawaited(_p.setInt(_chavePainel, d));
    return true;
  }

  Future<void> _credita(Premio p) async {
    if (p.martelo > 0) {
      await carteira.somaFerramenta(FerramentaLoja.martelo, p.martelo);
    }
    if (p.pa > 0) await carteira.somaFerramenta(FerramentaLoja.pa, p.pa);
    if (p.redemoinho > 0) {
      await carteira.somaFerramenta(FerramentaLoja.redemoinho, p.redemoinho);
    }
    if (p.jogadas > 0) await carteira.somaContinuacoes(p.jogadas);
  }
}
