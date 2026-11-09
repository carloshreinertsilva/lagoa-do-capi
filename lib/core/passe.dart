import 'dart:math';

import '../l10n/textos_loja.dart';
import '../services/colecao.dart';
import '../shop/carteira.dart';
import 'missoes.dart' show indiceDia;

/// Um prêmio da trilha: estrelas, ferramenta ou chapéu. Aparece desde o
/// início; nada é sorteado.
class Recompensa {
  const Recompensa.estrelas(this.quantidade) : ferramenta = null, chapeu = null;
  const Recompensa.ferramenta(FerramentaLoja this.ferramenta, this.quantidade)
    : chapeu = null;
  const Recompensa.chapeu(String this.chapeu)
    : ferramenta = null,
      quantidade = 1;

  final int quantidade;
  final FerramentaLoja? ferramenta;

  /// ID de um chapéu do catálogo de `Colecao`.
  final String? chapeu;

  Chapeu? get chapeuDoCatalogo {
    for (final c in Colecao.chapeus) {
      if (c.id == chapeu) return c;
    }
    return null;
  }

  String get texto {
    final c = chapeuDoCatalogo;
    if (c != null) return c.nome;
    final n = quantidade;
    final d = {'n': n};
    return switch (ferramenta) {
      FerramentaLoja.martelo =>
        n == 1 ? trLoja('{n} martelo', d) : trLoja('{n} martelos', d),
      FerramentaLoja.pa => n == 1 ? trLoja('{n} pá', d) : trLoja('{n} pás', d),
      FerramentaLoja.redemoinho =>
        n == 1 ? trLoja('{n} redemoinho', d) : trLoja('{n} redemoinhos', d),
      null => n == 1 ? trLoja('{n} estrela', d) : trLoja('{n} estrelas', d),
    };
  }
}

/// Um nível: um prêmio para todos e um premium.
class NivelPasse {
  const NivelPasse(this.gratis, this.premium);
  final Recompensa gratis;
  final Recompensa premium;
}

/// O Passe do Capi: temporadas de 30 dias desde 01/11/2026, 30 níveis. As
/// estrelas ganhas jogando são os pontos; estrelas compradas ou vindas do
/// próprio passe não contam. A trilha premium é um produto único por
/// temporada, sem assinatura.
abstract final class PasseDoCapi {
  static final inicio = DateTime(2026, 11, 1);
  static const diasPorTemporada = 30;
  static const niveis = 30;
  static const pontosPorNivel = 10;

  /// Estrelas no lugar de um chapéu que o jogador já tem.
  static const estrelasPorChapeuRepetido = 30;

  /// Os chapéus da trilha premium.
  static const chapeusDoPasse = {10: 'pirate', 20: 'wizard', 30: 'vip'};

  static final trilha = List<NivelPasse>.generate(
    niveis,
    (i) => _nivel(i + 1),
    growable: false,
  );

  static NivelPasse _nivel(int n) {
    final premiumChapeu = chapeusDoPasse[n];
    final Recompensa gratis, premium;
    if (n.isOdd) {
      gratis = Recompensa.estrelas(
        n == 15 ? 10 : (n <= 10 ? 3 : (n <= 20 ? 4 : 5)),
      );
      premium = Recompensa.estrelas(n % 10 == 5 ? 15 : 8);
    } else {
      final f = FerramentaLoja.values[(n ~/ 2 - 1) % 3];
      gratis = n == niveis
          ? const Recompensa.estrelas(15)
          : Recompensa.ferramenta(f, 1);
      premium = Recompensa.ferramenta(f, 2);
    }
    return NivelPasse(
      gratis,
      premiumChapeu == null ? premium : Recompensa.chapeu(premiumChapeu),
    );
  }

  static int temporada(DateTime agora) =>
      max(1, (indiceDia(agora) - indiceDia(inicio)) ~/ diasPorTemporada + 1);

  /// O primeiro dia depois da temporada [t].
  static DateTime fim(int t) =>
      DateTime(inicio.year, inicio.month, inicio.day + diasPorTemporada * t);

  static int diasRestantes(DateTime agora) =>
      max(1, indiceDia(fim(temporada(agora))) - indiceDia(agora));

  static int pontos(Carteira c, DateTime agora) =>
      c.pontosDoPasse(temporada(agora));

  /// Níveis alcançados (0 a [niveis]).
  static int nivel(Carteira c, DateTime agora) =>
      min(niveis, pontos(c, agora) ~/ pontosPorNivel);

  static bool premium(Carteira c, DateTime agora) =>
      c.passePremium(temporada(agora));

  /// Se o nível [n] (a partir de 1) daquela trilha pode ser pego agora.
  static bool podePegar(
    Carteira c,
    DateTime agora,
    int n, {
    required bool trilhaPremium,
  }) {
    final t = temporada(agora);
    if (n > nivel(c, agora)) return false;
    if (trilhaPremium && !c.passePremium(t)) return false;
    return !c.passePegou(t, n, premium: trilhaPremium);
  }

  /// Prêmios prontos para pegar.
  static int prontas(Carteira c, DateTime agora) {
    var total = 0;
    for (var n = 1; n <= nivel(c, agora); n++) {
      if (podePegar(c, agora, n, trilhaPremium: false)) total++;
      if (podePegar(c, agora, n, trilhaPremium: true)) total++;
    }
    return total;
  }

  /// Entrega o prêmio uma única vez. Um chapéu que o jogador já tem (outra
  /// temporada ou marco) vira [estrelasPorChapeuRepetido] estrelas.
  static Future<bool> pegar(
    Carteira c,
    Colecao colecao,
    DateTime agora,
    int n, {
    required bool trilhaPremium,
  }) async {
    if (!podePegar(c, agora, n, trilhaPremium: trilhaPremium)) return false;
    await c.marcaPassePegou(temporada(agora), n, premium: trilhaPremium);
    final nivel = trilha[n - 1];
    final r = trilhaPremium ? nivel.premium : nivel.gratis;
    final chapeu = r.chapeuDoCatalogo;
    if (chapeu != null) {
      if (colecao.liberado(chapeu)) {
        await c.somaEstrelas(estrelasPorChapeuRepetido);
      } else {
        await c.ganhaChapeu(chapeu.id);
      }
    } else if (r.ferramenta case final f?) {
      await c.somaFerramenta(f, r.quantidade);
    } else {
      await c.somaEstrelas(r.quantidade);
    }
    return true;
  }
}
