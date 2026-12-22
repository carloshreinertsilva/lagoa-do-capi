import 'perfil.dart';

/// O que pode ser oferecido. O texto da tela nunca diz por que uma oferta
/// apareceu; este motor é só do código.
enum Opcao {
  /// Comprar +5 jogadas e usar na hora.
  comprarJogadas,

  /// Gastar um uso de +5 jogadas já comprado.
  usarGuardada,

  /// +5 jogadas por um vídeo.
  videoJogadas,

  /// Comprar 3 martelos antes de uma fase difícil.
  comprarMartelos,

  /// 1 martelo por um vídeo, antes de uma fase difícil.
  videoMartelo,
}

/// Uma oferta montada: a opção de destaque (botão grande) e, se houver, a
/// segunda opção. "Não, obrigado" está sempre presente na tela.
class Oferta {
  const Oferta(this.tipo, this.principal, [this.secundaria]);

  /// Nome curto para o registro (`derrota`, `pre_fase`).
  final String tipo;
  final Opcao principal;
  final Opcao? secundaria;

  List<Opcao> get opcoes => [principal, ?secundaria];

  @override
  bool operator ==(Object other) =>
      other is Oferta &&
      other.tipo == tipo &&
      other.principal == principal &&
      other.secundaria == secundaria;

  @override
  int get hashCode => Object.hash(tipo, principal, secundaria);

  @override
  String toString() => 'Oferta($tipo, $principal, $secundaria)';
}

/// O que acontece ao sair de uma fase vencida (no máximo uma coisa).
enum AposVitoria { boasVindas, maisJogos, pedirLembrete, intersticial, nada }

/// O que está ao alcance agora.
class Disponivel {
  const Disponivel({
    this.loja = false,
    this.video = false,
    this.guardadas = 0,
    this.martelos = 0,
  });

  /// A loja respondeu e vende.
  final bool loja;

  /// Há vídeo com recompensa.
  final bool video;

  /// Usos de +5 jogadas já comprados.
  final int guardadas;

  /// Martelos no estoque.
  final int martelos;
}

/// Decide qual oferta mostrar a partir do [PerfilJogador]. Puro e
/// determinístico, para dar para testar.
///
/// Regras fixas, iguais para todos:
/// * nada antes da fase [faseMinima];
/// * no máximo uma oferta de derrota por tentativa;
/// * nunca duas ofertas seguidas sem uma partida entre elas;
/// * a dificuldade não passa por aqui (o banco de sementes só olha derrotas).
///
/// O que muda com o perfil é a ordem: quem já comprou vê a compra primeiro;
/// quem só assiste vídeo vê o vídeo primeiro.
abstract final class MotorOfertas {
  static const faseMinima = 5;

  /// Vitórias antes do pacote de boas-vindas.
  static const vitoriasBoasVindas = 8;

  /// Intervalo mínimo da propaganda dos outros jogos.
  static const intervaloPromo = Duration(days: 3);

  /// Vitórias antes da primeira propaganda dos outros jogos.
  static const vitoriasPromo = 3;

  /// Sessões antes de pedir a permissão do lembrete.
  static const sessoesLembrete = 3;

  /// Recusas seguidas que fazem quem nunca comprou ver o vídeo primeiro.
  static const recusasParaVideo = 3;

  static bool _podeOfertar(PerfilJogador p, int fase) =>
      fase >= faseMinima && p.partidasDesdeOferta > 0;

  /// Quem prefere vídeo: já assistiu e nunca comprou, ou recusou a compra
  /// muitas vezes seguidas.
  static bool prefereVideo(PerfilJogador p) =>
      p.compras == 0 &&
      (p.videosVistos >= 2 || p.recusasSeguidas >= recusasParaVideo);

  /// Oferta do cartão de derrota.
  static Oferta? derrota(
    PerfilJogador p, {
    required int fase,
    required bool jaOfereceuNaTentativa,
    required Disponivel d,
  }) {
    if (jaOfereceuNaTentativa || !_podeOfertar(p, fase)) return null;
    final pago = d.guardadas > 0
        ? Opcao.usarGuardada
        : (d.loja ? Opcao.comprarJogadas : null);
    final video = d.video ? Opcao.videoJogadas : null;
    return _monta('derrota', pago, video, p, guardada: d.guardadas > 0);
  }

  /// Oferta do cartão de pré-fase, só nas fases difíceis.
  static Oferta? preFase(
    PerfilJogador p, {
    required int fase,
    required bool dificil,
    required Disponivel d,
  }) {
    if (!dificil || !_podeOfertar(p, fase)) return null;
    // Quem já tem um bom estoque não precisa de reforço.
    if (d.martelos >= 3) return null;
    final pago = d.loja ? Opcao.comprarMartelos : null;
    final video = d.video ? Opcao.videoMartelo : null;
    return _monta('pre_fase', pago, video, p);
  }

  static Oferta? _monta(
    String tipo,
    Opcao? pago,
    Opcao? video,
    PerfilJogador p, {
    bool guardada = false,
  }) {
    if (pago == null && video == null) return null;
    if (pago == null) return Oferta(tipo, video!);
    if (video == null) return Oferta(tipo, pago);
    // O que o jogador já comprou e guardou vem sempre primeiro.
    if (!guardada && prefereVideo(p)) return Oferta(tipo, video, pago);
    return Oferta(tipo, pago, video);
  }

  /// Faltou pouco de verdade: até [poucoUnidades] do objetivo ou até 20% do
  /// total. Só aí a derrota diz "Quase!" e "Faltaram só…".
  static const poucoUnidades = 3;

  static bool faltouPouco({required int faltou, required int meta}) =>
      faltou > 0 && (faltou <= poucoUnidades || faltou * 5 <= meta);

  /// O que mostrar ao sair de uma fase vencida. Ordem: pacote de boas-vindas,
  /// pedido do lembrete, outros jogos do Capi e, por último, o intersticial.
  static AposVitoria aposVitoria(
    PerfilJogador p, {
    required DateTime agora,
    required bool lojaDisponivel,
    required bool jaTemBoasVindas,
    required bool lembreteDisponivel,
    bool intersticial = false,
  }) {
    // O intersticial é o último da fila e já passou pela AdPolicy.
    final resto = intersticial ? AposVitoria.intersticial : AposVitoria.nada;
    if (p.partidasDesdeOferta <= 0) return resto;
    if (lojaDisponivel &&
        !jaTemBoasVindas &&
        !p.boasVindasOferecida &&
        p.vitorias >= vitoriasBoasVindas) {
      return AposVitoria.boasVindas;
    }
    if (lembreteDisponivel &&
        !p.permissaoLembretePedida &&
        p.sessoes >= sessoesLembrete) {
      return AposVitoria.pedirLembrete;
    }
    final ultima = p.ultimaPromo;
    if (p.vitorias >= vitoriasPromo &&
        (ultima == null || agora.difference(ultima) >= intervaloPromo)) {
      return AposVitoria.maisJogos;
    }
    return resto;
  }
}
