import 'package:flutter/material.dart';

import '../ads/ganchos_do_app.dart';
import '../promo/mais_jogos.dart';
import '../ui/kit.dart';
import '../ui/palette.dart';
import 'jogo_screen.dart';
import 'menu_screen.dart';
import 'ofertas_telas.dart';
import 'rotas.dart';

/// Telas de conferência das ofertas, só no build de demonstração
/// (`--dart-define=CAPI_DEMO=true`, rota `#/demo/<cena>`). Nenhum botão do
/// jogo leva até elas.
///
/// Cenas: `menu`, `mapa`, `derrota`, `vitoria`, `boas-vindas`, `mais-jogos`,
/// `loja`, `ajustes`.
class TelaDemonstracao extends StatefulWidget {
  const TelaDemonstracao({super.key, required this.cena});
  final String cena;

  @override
  State<TelaDemonstracao> createState() => _TelaDemonstracaoState();
}

class _TelaDemonstracaoState extends State<TelaDemonstracao> {
  DadosApp? _dados;

  /// Fase atual da demonstração: a 17 é difícil.
  static const _faseAtual = 17;

  @override
  void initState() {
    super.initState();
    _prepara();
  }

  Future<void> _prepara() async {
    final d = await DadosApp.carrega();
    final p = d.progresso;
    for (var n = p.liberada; n < _faseAtual; n++) {
      await p.venceu(n, n % 4 == 0 ? 2 : 3);
    }
    if (!mounted) return;
    setState(() => _dados = d);
    WidgetsBinding.instance.addPostFrameCallback((_) => _abre(d));
  }

  void _abre(DadosApp d) {
    final nav = Navigator.of(context);
    switch (widget.cena) {
      case 'mapa' || 'prefase':
        Rotas.abre(context, Rotas.mapa, d);
      case 'derrota' || 'vitoria':
        final venceu = widget.cena == 'vitoria';
        nav.push(Rotas.rota(Rotas.mapa, d));
        nav.push(
          rotaCapi<void>(
            (_) => JogoScreen(
              numero: venceu ? 6 : 12,
              progresso: d.progresso,
              ganchos: ganchosDoApp(context, d),
              fimDeDemonstracao: venceu,
            ),
          ),
        );
      case 'boas-vindas':
        mostraBoasVindas(context, d.vendas!);
      case 'mais-jogos':
        mostraMaisJogos(context, d.analise);
      case 'loja':
        d.vendas?.perfil.marcaBoasVindas();
        Rotas.abre(context, Rotas.loja, d);
      case 'ajustes':
        Rotas.abre(context, Rotas.ajustes, d);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _dados;
    if (d == null) {
      return const Scaffold(backgroundColor: Cores.fundoBase);
    }
    return MenuScreen(dados: d);
  }
}
