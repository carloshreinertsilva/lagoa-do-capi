import 'premio.dart';

/// "Dias seguidos": dias de calendário locais seguidos em que o jogador
/// venceu pelo menos uma fase do mapa (ou jogou o Desafio do dia).
///
/// Os dias são índices de [indiceDia] (`lib/core/missoes.dart`), imunes a
/// horário de verão. Diferente da sequência das missões, aqui não há perdão:
/// faltou um dia, a sequência volta a zero. E nada se compra para protegê-la.
class Sequencia {
  Sequencia({this.dias = 0, this.ultimoDia = -1});

  /// Tamanho do ciclo de prêmios: o dia 8 recomeça no prêmio do dia 1.
  static const ciclo = 7;

  /// Dias seguidos fechados, o último deles em [ultimoDia].
  int dias;
  int ultimoDia;

  /// A sequência como o jogador a vê [hoje]: vale até o fim do dia seguinte
  /// ao último fechado.
  int atual(int hoje) {
    if (ultimoDia < 0) return 0;
    return hoje - ultimoDia <= 1 ? dias : 0;
  }

  bool venceuHoje(int hoje) => ultimoDia == hoje;

  /// Tamanho da sequência que se perdeu (0 se nada se perdeu).
  int perdida(int hoje) =>
      ultimoDia >= 0 && dias > 0 && hoje - ultimoDia > 1 ? dias : 0;

  /// O dia que o jogador fecha se vencer [hoje] (ou o que já fechou).
  int diaDeHoje(int hoje) => venceuHoje(hoje) ? dias : atual(hoje) + 1;

  /// Conta uma vitória [hoje]. Devolve o dia fechado (1, 2, 3...) ou null se
  /// hoje já tinha contado (ou o relógio voltou para trás).
  int? vence(int hoje) {
    if (ultimoDia >= 0 && hoje <= ultimoDia) return null;
    dias = atual(hoje) + 1;
    ultimoDia = hoje;
    return dias;
  }

  /// Zera uma sequência que já se perdeu; devolve o tamanho dela.
  int zeraSePerdeu(int hoje) {
    final p = perdida(hoje);
    if (p > 0) dias = 0;
    return p;
  }

  /// Posição no ciclo de 7 (1 a 7) do dia [dia] da sequência.
  static int noCiclo(int dia) => (dia - 1) % ciclo + 1;

  /// Prêmio ao fechar o dia [dia] da sequência.
  static Premio premio(int dia) => premios[noCiclo(dia) - 1];

  static const premios = [
    Premio.nada,
    Premio(pa: 1),
    Premio(martelo: 1),
    Premio(redemoinho: 1),
    Premio(jogadas: 1),
    Premio(martelo: 1, pa: 1),
    Premio(martelo: 1, pa: 1, redemoinho: 1, jogadas: 1),
  ];

  Map<String, int> paraJson() => {'dias': dias, 'ultimo': ultimoDia};

  static Sequencia deJson(Map<String, dynamic> j) =>
      Sequencia(dias: j['dias'] as int? ?? 0, ultimoDia: j['ultimo'] as int);
}
