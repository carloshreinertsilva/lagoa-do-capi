import 'dart:math';

import 'package:flutter/material.dart';

import '../core/fases.dart';
import '../core/missoes.dart';
import '../ads/ganchos_do_app.dart';
import '../l10n/idioma.dart';
import '../services/progresso.dart';
import '../ui/palette.dart';
import 'jogo_screen.dart';
import 'missoes_sheet.dart';
import 'rotas.dart';

/// O caminho das fases: de baixo para cima, como o resto da lagoa.
class MapaScreen extends StatefulWidget {
  const MapaScreen({super.key, required this.dados});
  final DadosApp dados;

  @override
  State<MapaScreen> createState() => _MapaScreenState();
}

class _MapaScreenState extends State<MapaScreen> {
  static const _alturaItem = 104.0;
  late final ScrollController _rolagem;

  Progresso get _p => widget.dados.progresso;

  @override
  void initState() {
    super.initState();
    final atual = min(_p.liberada, Fases.total);
    _rolagem = ScrollController(
      initialScrollOffset: max(0, (atual - 3) * _alturaItem),
    );
  }

  @override
  void dispose() {
    _rolagem.dispose();
    super.dispose();
  }

  void _abre(int n) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => JogoScreen(
              numero: n,
              progresso: _p,
              ganchos: ganchosDoApp(context, widget.dados),
            ),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  void _abreMissoes() {
    final hoje = indiceDia(DateTime.now());
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Cores.painel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => MissoesSheet(estado: _p.missoes(), hoje: hoje),
    );
  }

  Widget _botaoMissoes() {
    final e = _p.missoes();
    final seq = e.sequenciaEm(indiceDia(DateTime.now()));
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Semantics(
        button: true,
        excludeSemantics: true,
        label: tr('Missões de hoje: {a} de 3. Sequência: {n}', {
          'a': e.concluidas,
          'n': textoDias(seq),
        }),
        child: Material(
          color: Cores.painel2,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _abreMissoes,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  const Icon(
                    Icons.local_fire_department_rounded,
                    color: Color(0xFFFF8A3D),
                  ),
                  const SizedBox(width: 6),
                  Text(textoDias(seq), style: titulo(18)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${tr('Missões de hoje')} ${e.concluidas}/3',
                      style: corpo(15, Cores.texto),
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded, color: Cores.suave),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final atual = min(_p.liberada, Fases.total);
    return Scaffold(
      body: Container(
        decoration: fundoJogo,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(
                  children: [
                    if (Navigator.of(context).canPop()) ...[
                      Semantics(
                        button: true,
                        label: tr('Voltar'),
                        excludeSemantics: true,
                        child: IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Cores.texto,
                            size: 28,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        'CapiMatch!',
                        style: titulo(34, const Color(0xFFFFF3CF)),
                      ),
                    ),
                    const Icon(Icons.star_rounded, color: Cores.ouro, size: 28),
                    const SizedBox(width: 4),
                    Text('${_p.totalEstrelas}', style: titulo(22)),
                  ],
                ),
              ),
              if (_p.missoesLiberadas) _botaoMissoes(),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, cons) => ListView.builder(
                    controller: _rolagem,
                    reverse: true,
                    itemExtent: _alturaItem,
                    itemCount: Fases.total,
                    itemBuilder: (_, i) => _no(i + 1, atual, cons.maxWidth),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 62,
                  child: Semantics(
                    button: true,
                    label: '${tr('Jogar')} ${tr('Fase {n}', {'n': atual})}',
                    excludeSemantics: true,
                    child: FilledButton(
                      onPressed: () => _abre(atual),
                      style: FilledButton.styleFrom(
                        backgroundColor: Cores.ouro,
                        foregroundColor: const Color(0xFF3A2300),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      child: Text(
                        '${tr('Jogar')} · ${tr('Fase {n}', {'n': atual})}',
                        style: titulo(24, const Color(0xFF3A2300)),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _no(int n, int atual, double largura) {
    final bloqueada = n > _p.liberada;
    final eAtual = n == atual;
    final est = _p.estrelas(n);
    final x = largura / 2 + sin(n * 0.9) * (largura / 2 - 80) - 40;
    final tam = eAtual ? 92.0 : 76.0;
    final cor = bloqueada ? Cores.painel2 : (eAtual ? Cores.ouro : Cores.agua);
    return Stack(
      children: [
        Positioned(
          left: x + (80 - tam) / 2,
          top: (104 - tam) / 2,
          child: Semantics(
            button: true,
            enabled: !bloqueada,
            excludeSemantics: true,
            label: bloqueada
                ? tr('Fase {n}, bloqueada', {'n': n})
                : tr('Fase {n}, {e} de 3 estrelas', {'n': n, 'e': est}),
            child: GestureDetector(
              onTap: bloqueada ? null : () => _abre(n),
              child: Container(
                width: tam,
                height: tam,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: cor,
                  border: Border.all(
                    color: bloqueada ? Cores.borda : const Color(0x88FFFFFF),
                    width: 3,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$n',
                      style: titulo(
                        eAtual ? 34 : 28,
                        eAtual
                            ? const Color(0xFF3A2300)
                            : (bloqueada ? Cores.suave : Colors.white),
                      ),
                    ),
                    if (!bloqueada && !eAtual)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < 3; i++)
                            Icon(
                              Icons.star_rounded,
                              size: 13,
                              color: i < est
                                  ? Cores.ouro
                                  : const Color(0x55FFFFFF),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
