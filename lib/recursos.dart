/// Partes do jogo que existem no código mas estão desligadas nesta versão.
/// Nada foi apagado: para trazer uma de volta, basta ligar a constante (e
/// rever os testes que conferem que ela some).
abstract final class Recursos {
  /// Missões do dia e sequência de dias (ficha no menu e no mapa).
  static const missoes = false;

  /// Guarda-roupa do Capi e pilha de bichos.
  static const guardaRoupa = false;

  /// Passe do Capi (trilha da temporada).
  static const passe = false;

  /// Chapéus e ferramentas comprados com estrelas na loja.
  static const compraComEstrelas = false;

  /// Menu antigo com seis atalhos (desafio, duelo, missões, loja,
  /// guarda-roupa, ajustes) e a ficha de estrelas. Desligado: o menu tem só
  /// Jogar, Ajustes e os outros jogos do Capi.
  static const menuCompleto = false;

  /// Desafio do dia aparece no mapa a partir desta fase liberada.
  static const faseDesafio = 10;

  /// "Desafiar um amigo" na vitória a partir desta fase.
  static const faseDuelo = 4;

  /// Até esta fase, parar por alguns segundos mostra uma jogada possível.
  /// Depois dela não há dica (nem nos modos).
  static const faseDica = 10;

  /// A Colheita da semana (`lib/retencao/`) começa com esta fase liberada.
  static const faseColheita = 15;
}
