/// O que o jogo sabe do jeito de jogar de quem está no aparelho. Fica só no
/// aparelho (JSON nas preferências) e serve ao [MotorOfertas] e ao lembrete
/// diário. Puro Dart: nada de Flutter aqui.
class PerfilJogador {
  PerfilJogador();

  /// Chamado depois de cada mudança (quem guarda o perfil salva aqui).
  void Function()? aoMudar;

  int sessoes = 0;
  int vitorias = 0;
  int derrotas = 0;
  int derrotasSeguidas = 0;
  int desistencias = 0;

  /// Fase da última tentativa e quantas tentativas seguidas nela.
  int faseAtual = 0;
  int tentativasNaFase = 0;

  int videosVistos = 0;
  int videosIncompletos = 0;

  /// Vídeos vistos até o fim no dia [_diaVideos] (AAAAMMDD), por tipo.
  int _diaVideos = 0, _jogadasNoDia = 0, _ferramentasNoDia = 0;

  int compras = 0;
  int centavosGastos = 0;

  int ofertasExibidas = 0;
  int ofertasAceitas = 0;
  int ofertasRecusadas = 0;
  int recusasSeguidas = 0;

  /// Partidas terminadas desde a última oferta exibida. Zero = a oferta
  /// anterior foi agora há pouco e outra não pode aparecer.
  int partidasDesdeOferta = 1;

  bool boasVindasOferecida = false;
  bool permissaoLembretePedida = false;
  DateTime? ultimaPromo;

  /// Sessões por hora do dia (0 a 23), para o lembrete chegar perto da hora
  /// em que a pessoa costuma jogar.
  List<int> horas = List.filled(24, 0);

  // Registro.

  void novaSessao(DateTime agora) {
    sessoes++;
    horas[agora.hour]++;
    _mudou();
  }

  /// Começo de uma partida da campanha; devolve o número da tentativa.
  int iniciaFase(int fase) {
    if (fase == faseAtual) {
      tentativasNaFase++;
    } else {
      faseAtual = fase;
      tentativasNaFase = 1;
    }
    _mudou();
    return tentativasNaFase;
  }

  void terminaFase({required bool venceu}) {
    partidasDesdeOferta++;
    if (venceu) {
      vitorias++;
      derrotasSeguidas = 0;
      tentativasNaFase = 0;
    } else {
      derrotas++;
      derrotasSeguidas++;
    }
    _mudou();
  }

  void desistiu() {
    desistencias++;
    partidasDesdeOferta++;
    _mudou();
  }

  void video({required bool completo}) {
    completo ? videosVistos++ : videosIncompletos++;
    _mudou();
  }

  static int _dia(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  int videosDeJogadasHoje(DateTime agora) =>
      _diaVideos == _dia(agora) ? _jogadasNoDia : 0;

  int videosDeFerramentaHoje(DateTime agora) =>
      _diaVideos == _dia(agora) ? _ferramentasNoDia : 0;

  /// Conta um vídeo premiado no limite do dia.
  void contaVideoPremiado(DateTime agora, {required bool ferramenta}) {
    if (_diaVideos != _dia(agora)) {
      _diaVideos = _dia(agora);
      _jogadasNoDia = _ferramentasNoDia = 0;
    }
    ferramenta ? _ferramentasNoDia++ : _jogadasNoDia++;
    _mudou();
  }

  void comprou(int centavos) {
    compras++;
    centavosGastos += centavos;
    _mudou();
  }

  void ofertaExibida() {
    ofertasExibidas++;
    partidasDesdeOferta = 0;
    _mudou();
  }

  void ofertaAceita() {
    ofertasAceitas++;
    recusasSeguidas = 0;
    _mudou();
  }

  void ofertaRecusada() {
    ofertasRecusadas++;
    recusasSeguidas++;
    _mudou();
  }

  void marcaBoasVindas() {
    boasVindasOferecida = true;
    _mudou();
  }

  void marcaPermissaoPedida() {
    permissaoLembretePedida = true;
    _mudou();
  }

  void marcaPromo(DateTime agora) {
    ultimaPromo = agora;
    _mudou();
  }

  /// A hora do dia em que a pessoa mais joga; null sem dados.
  int? get horaPreferida {
    var melhor = -1, max = 0;
    for (var h = 0; h < 24; h++) {
      if (horas[h] > max) {
        max = horas[h];
        melhor = h;
      }
    }
    return melhor < 0 ? null : melhor;
  }

  void _mudou() => aoMudar?.call();

  // JSON.

  Map<String, Object?> paraJson() => {
    'sessoes': sessoes,
    'vitorias': vitorias,
    'derrotas': derrotas,
    'derrotasSeguidas': derrotasSeguidas,
    'desistencias': desistencias,
    'faseAtual': faseAtual,
    'tentativasNaFase': tentativasNaFase,
    'videosVistos': videosVistos,
    'videosIncompletos': videosIncompletos,
    'diaVideos': _diaVideos,
    'jogadasNoDia': _jogadasNoDia,
    'ferramentasNoDia': _ferramentasNoDia,
    'compras': compras,
    'centavosGastos': centavosGastos,
    'ofertasExibidas': ofertasExibidas,
    'ofertasAceitas': ofertasAceitas,
    'ofertasRecusadas': ofertasRecusadas,
    'recusasSeguidas': recusasSeguidas,
    'partidasDesdeOferta': partidasDesdeOferta,
    'boasVindasOferecida': boasVindasOferecida,
    'permissaoLembretePedida': permissaoLembretePedida,
    'ultimaPromo': ultimaPromo?.millisecondsSinceEpoch,
    'horas': horas,
  };

  static PerfilJogador deJson(Map<String, Object?> j) {
    // Valor estranho (arquivo mexido, versão antiga) vira o padrão.
    int? num0(Object? v) => v is num ? v.toInt() : null;
    int n(String k) => num0(j[k]) ?? 0;
    final p = PerfilJogador()
      ..sessoes = n('sessoes')
      ..vitorias = n('vitorias')
      ..derrotas = n('derrotas')
      ..derrotasSeguidas = n('derrotasSeguidas')
      ..desistencias = n('desistencias')
      ..faseAtual = n('faseAtual')
      ..tentativasNaFase = n('tentativasNaFase')
      ..videosVistos = n('videosVistos')
      ..videosIncompletos = n('videosIncompletos')
      .._diaVideos = n('diaVideos')
      .._jogadasNoDia = n('jogadasNoDia')
      .._ferramentasNoDia = n('ferramentasNoDia')
      ..compras = n('compras')
      ..centavosGastos = n('centavosGastos')
      ..ofertasExibidas = n('ofertasExibidas')
      ..ofertasAceitas = n('ofertasAceitas')
      ..ofertasRecusadas = n('ofertasRecusadas')
      ..recusasSeguidas = n('recusasSeguidas')
      ..partidasDesdeOferta = num0(j['partidasDesdeOferta']) ?? 1
      ..boasVindasOferecida = j['boasVindasOferecida'] == true
      ..permissaoLembretePedida = j['permissaoLembretePedida'] == true;
    final promo = num0(j['ultimaPromo']);
    if (promo != null) {
      p.ultimaPromo = DateTime.fromMillisecondsSinceEpoch(promo);
    }
    final h = j['horas'];
    if (h is List && h.length == 24) {
      p.horas = [for (final v in h) num0(v) ?? 0];
    }
    return p;
  }
}
