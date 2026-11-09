import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../ads/ganchos_do_app.dart';
import '../core/fases.dart';
import '../core/missoes.dart';
import '../l10n/idioma.dart';
import '../modos/duelo.dart';
import '../ui/fundo_lagoa.dart';
import '../ui/logo_capimatch.dart';
import '../ui/palette.dart';
import '../ui/pilha_capi.dart';
import 'jogo_screen.dart';
import 'missoes_sheet.dart';
import 'rotas.dart';

/// A tela inicial: Capi com a pilha no centro, Jogar e os atalhos.
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, required this.dados});
  final DadosApp dados;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  DadosApp get _d => widget.dados;
  StreamSubscription<DueloConvite>? _convites;

  @override
  void initState() {
    super.initState();
    _convites = _d.convites?.call().listen(
      _abreConvite,
      onError: (Object e) => debugPrint('Link de duelo: $e'),
    );
  }

  @override
  void dispose() {
    _convites?.cancel();
    super.dispose();
  }

  void _abreConvite(DueloConvite c) {
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: Rotas.duelo),
        builder: (_) => DueloScreen(dados: _d, convite: c),
      ),
    );
  }

  void _atualiza() {
    if (mounted) setState(() {});
  }

  void _abre(String rota) => Rotas.abre(context, rota, _d).then((_) {
    _atualiza();
  });

  /// O mapa fica por baixo da partida: é para onde o jogo volta ao terminar.
  void _joga(int fase) {
    final nav = Navigator.of(context);
    nav.push(Rotas.rota(Rotas.mapa, _d)).then((_) => _atualiza());
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => JogoScreen(
          numero: fase,
          progresso: _d.progresso,
          ganchos: ganchosDoApp(context, _d),
        ),
      ),
    );
  }

  void _abreMissoes() {
    if (!_d.progresso.missoesLiberadas) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(tr('As missões chegam depois da fase 3.'))),
        );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Cores.painel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => MissoesSheet(
        estado: _d.progresso.missoes(),
        hoje: indiceDia(DateTime.now()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Cores.fundoBase,
    body: ListenableBuilder(
      listenable: Listenable.merge([_d.progresso, _d.ajustes, _d.colecao]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, tela) {
          final seguro = MediaQuery.paddingOf(context);
          return _conteudo(tela.maxHeight - seguro.vertical, seguro);
        },
      ),
    ),
  );

  Widget _conteudo(double altura, EdgeInsets seguro) {
    final baixa = altura < 600;
    final muitoBaixa = altura < 500;
    final logoAlt = muitoBaixa
        ? 40.0
        : (baixa ? 54.0 : min(altura * 0.13, 104.0));
    final atalhoAlt = muitoBaixa ? 52.0 : (baixa ? 62.0 : 78.0);
    final jogarAlt = muitoBaixa ? 54.0 : 66.0;
    const respiro = 8.0;
    final controles = jogarAlt + respiro * 3 + atalhoAlt * 2 + 8;

    return FundoLagoa(
      alturaAgua: controles + seguro.bottom + 14,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, respiro),
          child: Column(
            children: [
              if (baixa)
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: LogoCapiMatch(altura: logoAlt),
                      ),
                    ),
                    _estrelas(),
                  ],
                )
              else ...[
                Align(alignment: Alignment.centerRight, child: _estrelas()),
                LogoCapiMatch(altura: logoAlt),
              ],
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Semantics(
                    label: tr('Capi com {n} bichos na pilha', {
                      'n': _d.colecao.bichosGanhos,
                    }),
                    excludeSemantics: true,
                    child: PilhaCapi(colecao: _d.colecao),
                  ),
                ),
              ),
              _botaoJogar(jogarAlt),
              const SizedBox(height: respiro),
              _gradeAtalhos(atalhoAlt, muitoBaixa),
            ],
          ),
        ),
      ),
    );
  }

  Widget _estrelas() {
    final total = _d.progresso.totalEstrelas;
    return Semantics(
      label: tr('{n} estrelas', {'n': total}),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: Cores.painel,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Cores.borda),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded, color: Cores.ouro, size: 22),
            const SizedBox(width: 4),
            Text(milhar(total), style: titulo(19)),
          ],
        ),
      ),
    );
  }

  Widget _botaoJogar(double altura) {
    final fase = min(_d.progresso.liberada, Fases.total);
    final texto = '${tr('Jogar')} · ${tr('Fase {n}', {'n': fase})}';
    const corTexto = Color(0xFF3A2300);
    return SizedBox(
      width: double.infinity,
      height: altura,
      child: Semantics(
        button: true,
        label: texto,
        excludeSemantics: true,
        child: FilledButton(
          onPressed: () => _joga(fase),
          style: FilledButton.styleFrom(
            backgroundColor: Cores.ouro,
            foregroundColor: corTexto,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(texto, maxLines: 1, style: titulo(28, corTexto)),
          ),
        ),
      ),
    );
  }

  Widget _gradeAtalhos(double altura, bool compacto) {
    final e = _d.progresso.missoes();
    final seq = _d.progresso.missoesLiberadas
        ? e.sequenciaEm(indiceDia(DateTime.now()))
        : 0;
    final itens = <Widget>[
      _atalho(
        Icons.today_rounded,
        tr('Desafio do dia'),
        altura,
        compacto,
        () => _abre(Rotas.desafio),
      ),
      _atalho(
        Icons.sports_kabaddi_rounded,
        tr('Duelo'),
        altura,
        compacto,
        () => _abre(Rotas.duelo),
      ),
      _atalho(
        Icons.local_fire_department_rounded,
        tr('Missões'),
        altura,
        compacto,
        _abreMissoes,
        selo: seq > 0 ? '$seq' : null,
        rotulo: seq > 0
            ? tr('Missões. Sequência: {n}', {'n': textoDias(seq)})
            : null,
      ),
      _atalho(
        Icons.storefront_rounded,
        tr('Loja'),
        altura,
        compacto,
        () => _abre(Rotas.loja),
      ),
      _atalho(
        Icons.checkroom_rounded,
        tr('Guarda-roupa'),
        altura,
        compacto,
        () => _abre(Rotas.colecao),
      ),
      _atalho(
        Icons.settings_rounded,
        tr('Ajustes'),
        altura,
        compacto,
        () => _abre(Rotas.ajustes),
      ),
    ];
    Widget linha(int de) => Row(
      children: [
        Expanded(child: itens[de]),
        const SizedBox(width: 8),
        Expanded(child: itens[de + 1]),
        const SizedBox(width: 8),
        Expanded(child: itens[de + 2]),
      ],
    );
    return Column(children: [linha(0), const SizedBox(height: 8), linha(3)]);
  }

  Widget _atalho(
    IconData icone,
    String texto,
    double altura,
    bool compacto,
    VoidCallback aoTocar, {
    String? selo,
    String? rotulo,
  }) => Semantics(
    button: true,
    label: rotulo ?? texto,
    excludeSemantics: true,
    child: SizedBox(
      height: altura,
      child: Material(
        color: Cores.painel.withValues(alpha: 0.9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Cores.borda),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: aoTocar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icone, color: Cores.ouro, size: compacto ? 20 : 26),
                    if (selo != null) ...[
                      const SizedBox(width: 3),
                      Text(selo, style: titulo(15)),
                    ],
                  ],
                ),
                Flexible(
                  child: Text(
                    texto,
                    textAlign: TextAlign.center,
                    maxLines: compacto ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: corpo(compacto ? 12 : 13.5).copyWith(height: 1.1),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
