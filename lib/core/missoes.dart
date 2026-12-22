import 'lagoa.dart';
import 'rng.dart';

enum TipoMissao {
  vencerFases,
  limparFrutas,
  coletarFruta,
  criarEspeciais,
  fazerCombo,
  fazerPontos,
  salvarFilhotes,
}

class Missao {
  Missao(this.tipo, this.alvo, {this.fruta, this.progresso = 0});

  final TipoMissao tipo;
  final int alvo;

  /// Só em [TipoMissao.coletarFruta].
  final int? fruta;
  int progresso;

  bool get concluida => progresso >= alvo;

  List<Object> paraJson() => [tipo.name, alvo, fruta ?? -1, progresso];

  static Missao deJson(List<dynamic> j) => Missao(
    TipoMissao.values.byName(j[0] as String),
    j[1] as int,
    fruta: (j[2] as int) < 0 ? null : j[2] as int,
    progresso: j[3] as int,
  );
}

/// O que aconteceu numa jogada (ou numa vitória), do ponto de vista das
/// missões.
class EventoJogada {
  const EventoJogada({
    this.vitorias = 0,
    this.frutas = const [0, 0, 0, 0, 0],
    this.especiais = 0,
    this.nivelMax = 0,
    this.pontos = 0,
    this.filhotes = 0,
  });

  factory EventoJogada.de(Resultado r) {
    final frutas = List.filled(Lagoa.tipos, 0);
    var especiais = 0, filhotes = 0;
    for (final p in r.passos) {
      switch (p) {
        case Limpeza():
          for (final c in p.celas) {
            frutas[c.tipo]++;
          }
          especiais += p.criadas.length;
        case Resgate():
          filhotes += p.ids.length;
        case Subida() || Embaralhada() || Espalha():
          break;
      }
    }
    return EventoJogada(
      frutas: frutas,
      especiais: especiais,
      nivelMax: r.niveis,
      pontos: r.ganho,
      filhotes: filhotes,
    );
  }

  final int vitorias, especiais, nivelMax, pontos, filhotes;
  final List<int> frutas;
}

/// O que mudou depois de registrar um evento.
class ResumoMissoes {
  const ResumoMissoes(
    this.novas,
    this.diaCompleto,
    this.sequencia,
    this.estrelas,
  );
  final int novas, sequencia, estrelas;
  final bool diaCompleto;
}

/// Missões do dia e sequência de dias completos.
///
/// A recompensa vem de concluir as missões, nunca do tempo no app, e o dia
/// tem fim claro: feitas as 3, não há mais o que perseguir até amanhã.
class EstadoMissoes {
  EstadoMissoes({
    this.dia = -1,
    List<Missao>? lista,
    this.sequencia = 0,
    this.ultimoDia = -1,
    this.perdoes = 1,
    this.fechado = false,
  }) : lista = lista ?? [];

  static const qtd = 3, estrelasPorDia = 2;

  int dia, sequencia, ultimoDia, perdoes;
  List<Missao> lista;

  /// As 3 de hoje já foram concluídas.
  bool fechado;

  int get concluidas => lista.where((m) => m.concluida).length;

  /// Estrelas extras ao alcançar este número de dias seguidos.
  static int recompensaMarco(int seq) => switch (seq) {
    3 => 5,
    7 => 10,
    14 => 20,
    _ => seq > 0 && seq % 30 == 0 ? 40 : 0,
  };

  /// A sequência como o jogador a vê hoje: zera só depois de passar o
  /// perdão.
  int sequenciaEm(int hoje) {
    if (ultimoDia < 0) return 0;
    final faltou = hoje - ultimoDia;
    if (faltou <= 1 || (faltou == 2 && perdoes > 0)) return sequencia;
    return 0;
  }

  static List<Missao> sorteia(int dia, int liberada) {
    final s = SorteioSeed(dia * 6151 + 29);
    final tipos = [
      TipoMissao.limparFrutas,
      TipoMissao.coletarFruta,
      TipoMissao.criarEspeciais,
      TipoMissao.fazerCombo,
      TipoMissao.fazerPontos,
      if (liberada >= 8) TipoMissao.salvarFilhotes,
    ];
    for (var i = tipos.length - 1; i > 0; i--) {
      final j = s.ate(i + 1);
      final x = tipos[i];
      tipos[i] = tipos[j];
      tipos[j] = x;
    }
    Missao cria(TipoMissao t) => switch (t) {
      TipoMissao.vencerFases => Missao(t, 2),
      TipoMissao.limparFrutas => Missao(t, 60 + s.ate(5) * 15),
      TipoMissao.coletarFruta => Missao(
        t,
        18 + s.ate(4) * 4,
        fruta: s.ate(Lagoa.tipos),
      ),
      TipoMissao.criarEspeciais => Missao(t, 2 + s.ate(3)),
      TipoMissao.fazerCombo => Missao(t, 3 + s.ate(2)),
      TipoMissao.fazerPontos => Missao(t, 3000 + s.ate(4) * 1000),
      TipoMissao.salvarFilhotes => Missao(t, 2),
    };
    return [cria(TipoMissao.vencerFases), cria(tipos[0]), cria(tipos[1])];
  }

  /// Troca as missões quando vira o dia.
  void garanteDia(int hoje, int liberada) {
    if (hoje == dia && lista.isNotEmpty) return;
    dia = hoje;
    lista = sorteia(hoje, liberada);
    fechado = false;
  }

  ResumoMissoes aplica(EventoJogada e, int hoje) {
    var novas = 0;
    for (final m in lista) {
      final antes = m.concluida;
      switch (m.tipo) {
        case TipoMissao.vencerFases:
          m.progresso += e.vitorias;
        case TipoMissao.limparFrutas:
          m.progresso += e.frutas.fold(0, (a, b) => a + b);
        case TipoMissao.coletarFruta:
          m.progresso += e.frutas[m.fruta!];
        case TipoMissao.criarEspeciais:
          m.progresso += e.especiais;
        case TipoMissao.fazerCombo:
          if (e.nivelMax > m.progresso) m.progresso = e.nivelMax;
        case TipoMissao.fazerPontos:
          m.progresso += e.pontos;
        case TipoMissao.salvarFilhotes:
          m.progresso += e.filhotes;
      }
      if (!antes && m.concluida) novas++;
    }
    if (fechado || concluidas < lista.length) {
      return ResumoMissoes(novas, false, sequencia, 0);
    }
    fechado = true;
    _somaDia(hoje);
    return ResumoMissoes(
      novas,
      true,
      sequencia,
      estrelasPorDia + recompensaMarco(sequencia),
    );
  }

  void _somaDia(int hoje) {
    final faltou = hoje - ultimoDia;
    if (ultimoDia >= 0 && faltou == 1) {
      sequencia++;
    } else if (ultimoDia >= 0 && faltou == 2 && perdoes > 0) {
      perdoes = 0;
      sequencia++;
    } else {
      sequencia = 1;
      perdoes = 1;
    }
    ultimoDia = hoje;
    if (sequencia % 7 == 0) perdoes = 1;
  }

  Map<String, Object> paraJson() => {
    'dia': dia,
    'sequencia': sequencia,
    'ultimo': ultimoDia,
    'perdoes': perdoes,
    'fechado': fechado,
    'lista': [for (final m in lista) m.paraJson()],
  };

  static EstadoMissoes deJson(Map<String, dynamic> j) => EstadoMissoes(
    dia: j['dia'] as int,
    sequencia: j['sequencia'] as int,
    ultimoDia: j['ultimo'] as int,
    perdoes: j['perdoes'] as int,
    fechado: j['fechado'] as bool,
    lista: [
      for (final m in j['lista'] as List) Missao.deJson(m as List<dynamic>),
    ],
  );
}

/// Número do dia pelo calendário do aparelho, imune a horário de verão.
int indiceDia(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(2026)).inDays;
