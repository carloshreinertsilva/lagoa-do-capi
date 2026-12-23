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
/// Cenas: `menu`, `mapa`, `derrota`, `derrota-perto`, `vitoria`, `boas-vindas`, `mais-jogos`,
/// `loja`, `ajustes`, `sem-ferramentas` (fase 17 com tudo zerado) e
/// `fase-<n>` (abre a fase n).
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
      // Quem chegou até aqui já viu as novidades das fases.
      final nov = novidade(n);
      if (nov != null) await p.marcaVisto(nov.$1);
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
      case 'derrota' || 'derrota-perto' || 'vitoria':
        final venceu = widget.cena == 'vitoria';
        final perto = widget.cena == 'derrota-perto';
        nav.push(Rotas.rota(Rotas.mapa, d));
        nav.push(
          rotaCapi<void>(
            (_) => JogoScreen(
              // 5: coletar frutas; 12: limpar o lodo; 6: pontos.
              numero: venceu ? 6 : (perto ? 5 : 12),
              progresso: d.progresso,
              ganchos: ganchosDoApp(context, d),
              fimDeDemonstracao: venceu,
              preparaDemonstracao: (f, l) {
                if (venceu) l.pontos = f.metaPontos ?? 0;
                final tipo = f.coletarTipo;
                if (perto && tipo != null) {
                  l.coletadas[tipo] = f.coletarQtd! - 2;
                }
              },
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
      case 'sem-ferramentas':
        d.progresso.marcaVisto('ferramentas_iniciais');
        nav.push(Rotas.rota(Rotas.mapa, d));
        nav.push(
          rotaCapi<void>(
            (_) => JogoScreen(
              numero: _faseAtual,
              progresso: d.progresso,
              ganchos: ganchosDoApp(context, d),
            ),
          ),
        );
      case final c when c.startsWith('fase-'):
        // `fase-151`: abre a fase direto (conferir troncos e aguapé).
        final n = int.tryParse(c.substring(5)) ?? _faseAtual;
        nav.push(Rotas.rota(Rotas.mapa, d));
        nav.push(
          rotaCapi<void>(
            (_) => JogoScreen(
              numero: n,
              progresso: d.progresso,
              ganchos: ganchosDoApp(context, d),
            ),
          ),
        );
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
