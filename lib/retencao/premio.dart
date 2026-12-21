/// Um prêmio de retenção: ferramentas e usos de +5 jogadas. Nada se compra
/// com ele e nada nele é sorteado: o jogador sempre sabe o que vai ganhar.
class Premio {
  const Premio({
    this.martelo = 0,
    this.pa = 0,
    this.redemoinho = 0,
    this.jogadas = 0,
  });

  static const nada = Premio();

  final int martelo, pa, redemoinho;

  /// Usos de +5 jogadas.
  final int jogadas;

  bool get vazio => martelo + pa + redemoinho + jogadas == 0;

  Premio operator +(Premio o) => Premio(
    martelo: martelo + o.martelo,
    pa: pa + o.pa,
    redemoinho: redemoinho + o.redemoinho,
    jogadas: jogadas + o.jogadas,
  );

  /// Texto curto para as estatísticas ("martelo1_pa1", "nada").
  String get codigo {
    final partes = [
      if (martelo > 0) 'martelo$martelo',
      if (pa > 0) 'pa$pa',
      if (redemoinho > 0) 'redemoinho$redemoinho',
      if (jogadas > 0) 'jogadas$jogadas',
    ];
    return partes.isEmpty ? 'nada' : partes.join('_');
  }

  Map<String, int> paraJson() => {
    'm': martelo,
    'p': pa,
    'r': redemoinho,
    'j': jogadas,
  };

  static Premio deJson(Map<String, dynamic> j) => Premio(
    martelo: j['m'] as int? ?? 0,
    pa: j['p'] as int? ?? 0,
    redemoinho: j['r'] as int? ?? 0,
    jogadas: j['j'] as int? ?? 0,
  );

  @override
  bool operator ==(Object other) =>
      other is Premio &&
      other.martelo == martelo &&
      other.pa == pa &&
      other.redemoinho == redemoinho &&
      other.jogadas == jogadas;

  @override
  int get hashCode => Object.hash(martelo, pa, redemoinho, jogadas);

  @override
  String toString() => 'Premio($codigo)';
}
