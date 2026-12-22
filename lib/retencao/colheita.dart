import '../core/lagoa.dart' show Lagoa;
import 'premio.dart';

/// Um degrau do cesto da semana.
class Degrau {
  const Degrau(this.meta, this.premio);
  final int meta;
  final Premio premio;
}

/// "Colheita da semana": toda semana (segunda 00:00 a domingo 23:59, hora
/// local) uma fruta é a da semana, e cada fruta dessa cor que sai do
/// tabuleiro nas fases do mapa vai para o cesto.
abstract final class Colheita {
  /// Os três degraus.
  ///
  /// Calibragem (`dart run tool/medir_colheita.dart 15 100 6`, robô de
  /// `lib/core/robo.dart` nas fases 15 a 100, 6 partidas por fase, vitórias e
  /// derrotas): sai em média 46,7 frutas de uma mesma cor por partida
  /// (mediana por fase 44,5; de 21 a 81). Contando uma folga de 15% para quem
  /// joga pior que o robô ou vence com menos jogadas (46,7 × 0,85 ≈ 40 por
  /// partida):
  /// - 150: umas 4 partidas (um ou dois dias de jogo);
  /// - 400: 10 partidas × 40 = 400, quem joga ~10 fases na semana chega;
  /// - 800: 20 partidas × 40 = 800, quem joga ~20 fases na semana chega.
  /// Pela média do robô, 10 partidas dão ~467 e 20 dão ~934.
  static const degraus = [
    Degrau(150, Premio(martelo: 1)),
    Degrau(400, Premio(pa: 1, redemoinho: 1)),
    Degrau(800, Premio(martelo: 1, pa: 1, redemoinho: 1, jogadas: 2)),
  ];

  /// Ano e semana ISO 8601 da data local [d] (a semana começa na segunda e
  /// pertence ao ano da sua quinta-feira).
  static (int, int) iso(DateTime d) {
    final dia = DateTime.utc(d.year, d.month, d.day);
    final quinta = dia.add(Duration(days: DateTime.thursday - dia.weekday));
    final ano = quinta.year;
    final semana = quinta.difference(DateTime.utc(ano)).inDays ~/ 7 + 1;
    return (ano, semana);
  }

  /// Identificador da semana: ano ISO × 100 + semana ISO (202652).
  static int semana(DateTime d) {
    final (a, s) = iso(d);
    return a * 100 + s;
  }

  /// A fruta da semana, pelo número da semana ISO. Semanas vizinhas nunca
  /// repetem a fruta, nem na virada do ano (a semana 52 ou 53 e a 1 seguinte
  /// distam 1 ou 2 posições na conta).
  static int fruta(int semana) =>
      ((semana ~/ 100) * 53 + semana % 100) % Lagoa.tipos;

  /// Quando a semana de [agora] acaba: segunda-feira seguinte, 00:00 local.
  static DateTime fim(DateTime agora) =>
      DateTime(agora.year, agora.month, agora.day + 8 - agora.weekday);
}

/// O cesto de uma semana.
class EstadoColheita {
  EstadoColheita({required this.semana, this.cesto = 0, this.resgatados = 0});

  final int semana;
  int cesto;

  /// Degraus já resgatados (um bit por degrau).
  int resgatados;

  int get fruta => Colheita.fruta(semana);

  bool atingiu(int i) => cesto >= Colheita.degraus[i].meta;
  bool resgatou(int i) => resgatados & (1 << i) != 0;
  bool podeResgatar(int i) => atingiu(i) && !resgatou(i);

  /// Quantos degraus o cesto já alcançou.
  int get atingidos => [
    for (var i = 0; i < Colheita.degraus.length; i++)
      if (atingiu(i)) i,
  ].length;

  /// O próximo degrau a alcançar, ou null se o cesto já passou de todos.
  int? get proximo {
    for (var i = 0; i < Colheita.degraus.length; i++) {
      if (!atingiu(i)) return i;
    }
    return null;
  }

  /// Algum degrau esperando o resgate.
  bool get temResgate =>
      [for (var i = 0; i < Colheita.degraus.length; i++) podeResgatar(i)]
          .any((x) => x);

  /// Soma do que está alcançado e ainda não foi resgatado.
  Premio get pendente {
    var p = Premio.nada;
    for (var i = 0; i < Colheita.degraus.length; i++) {
      if (podeResgatar(i)) p += Colheita.degraus[i].premio;
    }
    return p;
  }

  /// Põe [n] frutas no cesto; devolve os degraus alcançados agora.
  List<int> soma(int n) {
    if (n <= 0) return const [];
    final antes = atingidos;
    cesto += n;
    return [for (var i = antes; i < atingidos; i++) i];
  }

  /// Resgata o degrau [i]; [Premio.nada] se ele não está disponível.
  Premio resgata(int i) {
    if (!podeResgatar(i)) return Premio.nada;
    resgatados |= 1 << i;
    return Colheita.degraus[i].premio;
  }

  /// Resgata todos os alcançados (entrega automática na virada).
  Premio resgataTudo() {
    var p = Premio.nada;
    for (var i = 0; i < Colheita.degraus.length; i++) {
      p += resgata(i);
    }
    return p;
  }

  Map<String, int> paraJson() => {
    'semana': semana,
    'cesto': cesto,
    'resgatados': resgatados,
  };

  static EstadoColheita deJson(Map<String, dynamic> j) => EstadoColheita(
    semana: j['semana'] as int,
    cesto: j['cesto'] as int? ?? 0,
    resgatados: j['resgatados'] as int? ?? 0,
  );
}
