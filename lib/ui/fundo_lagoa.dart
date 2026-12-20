import 'package:flutter/widgets.dart';

import 'kit.dart';

/// Lagoa de dia: delega para o cenário ilustrado [FundoCena] ([Cena.lagoa]).
/// Mantida para compatibilidade; [alturaAgua] não é mais usado, porque a
/// água já faz parte da ilustração.
class FundoLagoa extends StatelessWidget {
  const FundoLagoa({super.key, required this.alturaAgua, required this.child});

  /// Sem efeito desde o cenário ilustrado; mantido para não quebrar chamadas.
  final double alturaAgua;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      FundoCena(cena: Cena.lagoa, child: child);
}
