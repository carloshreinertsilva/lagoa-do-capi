/// Registro de comportamento do jogo, sem depender de Flutter nem de
/// Firebase. As telas só falam com esta interface; quem envia (ou não) é a
/// implementação escolhida na abertura.
///
/// Os nomes seguem o padrão do Firebase: minúsculas e sublinhado, até 40
/// letras. Os valores são texto ou número (sim/não vira 1/0).
abstract class Analise {
  const Analise();

  /// Grava um evento. Nunca lança: falha de registro não atrapalha o jogo.
  void registra(String nome, [Map<String, Object> dados = const {}]);

  /// Liga ou desliga o envio (interruptor "Estatísticas de uso").
  void defineLigada(bool ligada) {}

  // Atalhos com os nomes e campos combinados em docs/firebase.md.

  void aberturaApp({required bool primeira}) =>
      registra(Eventos.aberturaApp, {'primeira': primeira ? 1 : 0});

  void sessao({required int numero, required int horaDoDia}) =>
      registra(Eventos.sessao, {'numero': numero, 'hora': horaDoDia});

  void faseInicio({required int fase, required int tentativa}) =>
      registra(Eventos.faseInicio, {'fase': fase, 'tentativa': tentativa});

  void faseFim({
    required int fase,
    required bool venceu,
    required int jogadasRestantes,
    required int faltou,
    required int estrelas,
    bool continuou = false,
  }) => registra(Eventos.faseFim, {
    'fase': fase,
    'resultado': venceu ? 'vitoria' : 'derrota',
    'jogadas_restantes': jogadasRestantes,
    'faltou': faltou,
    'estrelas': estrelas,
    'continuou': continuou ? 1 : 0,
  });

  void desistiu({required int fase, required int jogadasRestantes}) => registra(
    Eventos.desistiu,
    {'fase': fase, 'jogadas_restantes': jogadasRestantes},
  );

  void tentouDeNovo({required int fase, required int tentativa}) =>
      registra(Eventos.tentouDeNovo, {'fase': fase, 'tentativa': tentativa});

  void ofertaExibida(String tipo, int fase) =>
      registra(Eventos.ofertaExibida, {'tipo': tipo, 'fase': fase});

  void ofertaAceita(String tipo, int fase) =>
      registra(Eventos.ofertaAceita, {'tipo': tipo, 'fase': fase});

  void ofertaRecusada(String tipo, int fase) =>
      registra(Eventos.ofertaRecusada, {'tipo': tipo, 'fase': fase});

  /// [centavos] em reais (190 = R$ 1,90). O Firebase recebe também `value`
  /// e `currency`, que ele soma nos relatórios de receita.
  void compra({required String produto, required int centavos}) =>
      registra(Eventos.compra, {
        'produto': produto,
        'centavos': centavos,
        'value': centavos / 100,
        'currency': 'BRL',
      });

  /// Uma compra que não deu certo; [motivo] é o código da loja.
  void compraErro({required String produto, required String motivo}) =>
      registra(Eventos.compraErro, {'produto': produto, 'motivo': motivo});

  void anuncio({required String tipo, required bool completo}) =>
      registra(Eventos.anuncio, {'tipo': tipo, 'completo': completo ? 1 : 0});

  void notificacaoAberta(String mensagem) =>
      registra(Eventos.notificacaoAberta, {'mensagem': mensagem});

  void promoClicada(String jogo, String onde) =>
      registra(Eventos.promoClicada, {'jogo': jogo, 'onde': onde});

  void quadrosLentos({required double porcentagem, required String aparelho}) =>
      registra(Eventos.quadrosLentos, {
        'porcentagem': (porcentagem * 10).round() / 10,
        'aparelho': aparelho,
      });

  void qualidadeGrafica(String nivel, {required String motivo}) =>
      registra(Eventos.qualidadeGrafica, {'nivel': nivel, 'motivo': motivo});

  /// Fechou o dia [dia] da sequência e ganhou [premio] ("pa1", "nada").
  void sequenciaDia({required int dia, required String premio}) =>
      registra(Eventos.sequenciaDia, {'dia': dia, 'premio': premio});

  /// Faltou um dia: a sequência de [dias] voltou a zero.
  void sequenciaPerdida({required int dias}) =>
      registra(Eventos.sequenciaPerdida, {'dias': dias});

  /// O cesto da semana alcançou o [degrau] (1 a 3) com [frutas].
  void colheitaDegrau({required int degrau, required int frutas}) =>
      registra(Eventos.colheitaDegrau, {'degrau': degrau, 'frutas': frutas});

  /// Prêmio do [degrau] entregue: pelo botão ou, com [automatico], na
  /// virada da semana.
  void colheitaResgate({
    required int degrau,
    required String premio,
    required bool automatico,
  }) => registra(Eventos.colheitaResgate, {
    'degrau': degrau,
    'premio': premio,
    'automatico': automatico ? 1 : 0,
  });

  /// A semana fechou com [frutas] no cesto e [degraus] alcançados.
  void colheitaFim({required int frutas, required int degraus}) =>
      registra(Eventos.colheitaFim, {'frutas': frutas, 'degraus': degraus});
}

/// Nomes dos eventos.
abstract final class Eventos {
  static const aberturaApp = 'abertura_app';
  static const sessao = 'sessao';
  static const faseInicio = 'fase_inicio';
  static const faseFim = 'fase_fim';
  static const desistiu = 'desistiu';
  static const tentouDeNovo = 'tentou_de_novo';
  static const ofertaExibida = 'oferta_exibida';
  static const ofertaAceita = 'oferta_aceita';
  static const ofertaRecusada = 'oferta_recusada';
  static const compra = 'compra';
  static const compraErro = 'compra_erro';
  static const anuncio = 'anuncio';
  static const notificacaoAberta = 'notificacao_aberta';
  static const promoClicada = 'promo_clicada';
  static const quadrosLentos = 'quadros_lentos';
  static const qualidadeGrafica = 'qualidade_grafica';
  static const sequenciaDia = 'sequencia_dia';
  static const sequenciaPerdida = 'sequencia_perdida';
  static const colheitaDegrau = 'colheita_degrau';
  static const colheitaResgate = 'colheita_resgate';
  static const colheitaFim = 'colheita_fim';

  static const todos = [
    aberturaApp,
    sessao,
    faseInicio,
    faseFim,
    desistiu,
    tentouDeNovo,
    ofertaExibida,
    ofertaAceita,
    ofertaRecusada,
    compra,
    compraErro,
    anuncio,
    notificacaoAberta,
    promoClicada,
    quadrosLentos,
    qualidadeGrafica,
    sequenciaDia,
    sequenciaPerdida,
    colheitaDegrau,
    colheitaResgate,
    colheitaFim,
  ];
}

/// Não envia nada: web publicada, Firebase sem configuração ou falha ao
/// iniciar.
class SemAnalise extends Analise {
  const SemAnalise();

  @override
  void registra(String nome, [Map<String, Object> dados = const {}]) {}
}

/// Guarda os eventos em memória, para os testes e a depuração.
class AnaliseMemoria extends Analise {
  AnaliseMemoria();

  final eventos = <({String nome, Map<String, Object> dados})>[];
  bool ligada = true;

  @override
  void registra(String nome, [Map<String, Object> dados = const {}]) {
    if (!ligada) return;
    eventos.add((nome: nome, dados: Map.unmodifiable(dados)));
  }

  @override
  void defineLigada(bool ligada) => this.ligada = ligada;

  Iterable<Map<String, Object>> de(String nome) =>
      eventos.where((e) => e.nome == nome).map((e) => e.dados);

  int conta(String nome) => de(nome).length;
}

/// A que as telas usam: guarda os eventos até o destino de verdade (Firebase
/// ou [SemAnalise]) ficar pronto, para a abertura não esperar o Firebase.
/// Com as estatísticas desligadas, nada é guardado nem enviado.
class AnaliseEncaminhada extends Analise {
  AnaliseEncaminhada({this.ligada = true});

  static const limiteDaFila = 100;

  bool ligada;
  Analise? _destino;
  final _fila = <(String, Map<String, Object>)>[];

  bool get pronta => _destino != null;

  /// Liga o destino e envia o que estava na fila.
  void liga(Analise destino) {
    _destino = destino;
    destino.defineLigada(ligada);
    for (final (n, d) in _fila) {
      destino.registra(n, d);
    }
    _fila.clear();
  }

  @override
  void registra(String nome, [Map<String, Object> dados = const {}]) {
    if (!ligada) return;
    final d = _destino;
    if (d != null) {
      d.registra(nome, dados);
    } else if (_fila.length < limiteDaFila) {
      _fila.add((nome, dados));
    }
  }

  @override
  void defineLigada(bool ligada) {
    this.ligada = ligada;
    if (!ligada) _fila.clear();
    _destino?.defineLigada(ligada);
  }
}

/// Repassa para várias (por exemplo, Firebase e memória na depuração).
class AnaliseMultipla extends Analise {
  const AnaliseMultipla(this.destinos);
  final List<Analise> destinos;

  @override
  void registra(String nome, [Map<String, Object> dados = const {}]) {
    for (final d in destinos) {
      try {
        d.registra(nome, dados);
      } catch (_) {}
    }
  }

  @override
  void defineLigada(bool ligada) {
    for (final d in destinos) {
      d.defineLigada(ligada);
    }
  }
}
