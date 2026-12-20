/// Lembrete diário: no máximo um por dia, perto da hora em que a pessoa
/// costuma jogar. Esta parte é pura (dá para testar); quem agenda no
/// aparelho é `notificacoes.dart`.
abstract final class Lembrete {
  /// Sem histórico, o lembrete chega no começo da noite.
  static const horaPadrao = 19;

  /// Quantos dias ficam agendados de uma vez (refeitos a cada abertura).
  static const dias = 7;

  /// Mensagens em português (a chave do `tr`). Convite leve: sem culpa e sem
  /// prometer prêmio por abrir.
  static const mensagens = [
    'As frutas estão boiando bonitas hoje. Bora uma fase?',
    'O Capi arrumou um tabuleiro caprichado. Vem jogar!',
    'Que tal juntar umas frutas antes de seguir o dia?',
    'Um combo bem encaixado agora cairia bem. Bora?',
    'Os filhotes estão prontos para subir. Vamos ajudar?',
    'Pausa de cinco minutos na lagoa do Capi?',
    'Tem fase nova esperando por você na lagoa.',
    'O Capi está na boia, de olho no próximo combo.',
  ];

  /// Os horários dos próximos [dias] lembretes. Quem já jogou hoje só recebe
  /// a partir de amanhã; um horário que já passou também fica para amanhã.
  static List<DateTime> horarios(
    DateTime agora, {
    int? horaPreferida,
    bool jogouHoje = true,
  }) {
    final hora = (horaPreferida ?? horaPadrao).clamp(9, 21);
    var dia = DateTime(agora.year, agora.month, agora.day, hora);
    if (jogouHoje || !dia.isAfter(agora)) dia = _amanha(dia);
    return [
      for (var i = 0; i < dias; i++)
        DateTime(dia.year, dia.month, dia.day + i, hora),
    ];
  }

  static DateTime _amanha(DateTime d) =>
      DateTime(d.year, d.month, d.day + 1, d.hour);

  /// A mensagem de um dia: muda todo dia e não repete na semana.
  static String mensagemDo(DateTime dia) {
    final n = DateTime.utc(
      dia.year,
      dia.month,
      dia.day,
    ).difference(DateTime.utc(2026)).inDays;
    return mensagens[n % mensagens.length];
  }
}
