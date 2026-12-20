import 'package:flutter/material.dart';

import '../core/missoes.dart';
import '../l10n/idioma.dart';
import '../ui/palette.dart';

const _nomesFruta = ['acerolas', 'cajus', 'jabuticabas', 'limões', 'cocos'];

String textoMissao(Missao m) => switch (m.tipo) {
  TipoMissao.vencerFases => tr('Vença {n} fases', {'n': m.alvo}),
  TipoMissao.limparFrutas => tr('Limpe {n} frutas', {'n': m.alvo}),
  TipoMissao.coletarFruta => tr('Colete {n} {fruta}', {
    'n': m.alvo,
    'fruta': tr(_nomesFruta[m.fruta!]),
  }),
  TipoMissao.criarEspeciais => tr('Crie {n} especiais', {'n': m.alvo}),
  TipoMissao.fazerCombo => tr('Faça um combo x{n}', {'n': m.alvo}),
  TipoMissao.fazerPontos => tr('Faça {n} pontos', {'n': milhar(m.alvo)}),
  TipoMissao.salvarFilhotes => tr('Salve {n} filhotes', {'n': m.alvo}),
};

String textoDias(int n) =>
    n == 1 ? tr('{n} dia', {'n': n}) : tr('{n} dias', {'n': n});

/// Missões de hoje, sequência de dias e prêmios já visíveis.
class MissoesSheet extends StatelessWidget {
  const MissoesSheet({super.key, required this.estado, required this.hoje});
  final EstadoMissoes estado;
  final int hoje;

  @override
  Widget build(BuildContext context) {
    final seq = estado.sequenciaEm(hoje);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('Missões de hoje'),
                    style: titulo(26, Cores.ouro),
                  ),
                ),
                const Icon(
                  Icons.local_fire_department_rounded,
                  color: Color(0xFFFF8A3D),
                  size: 28,
                ),
                const SizedBox(width: 4),
                Text(textoDias(seq), style: titulo(20)),
              ],
            ),
            const SizedBox(height: 14),
            for (final m in estado.lista) _linha(m),
            const SizedBox(height: 6),
            Text(
              estado.fechado
                  ? tr('Tudo feito por hoje. Volte amanhã!')
                  : tr(
                      'Complete as 3 para somar um dia e ganhar {e} estrelas.',
                      {'e': EstadoMissoes.estrelasPorDia},
                    ),
              style: corpo(15, Cores.texto),
            ),
            const SizedBox(height: 16),
            Text(tr('Prêmios da sequência'), style: titulo(18)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final (i, d) in const [3, 7, 14, 30].indexed) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(child: _marco(d, seq)),
                ],
              ],
            ),
            const SizedBox(height: 14),
            Text(
              estado.perdoes > 0
                  ? tr('Faltou um dia? O Capi guarda sua sequência uma vez.')
                  : tr('Perdão usado. Ele volta a cada 7 dias seguidos.'),
              style: corpo(14, Cores.suave),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linha(Missao m) {
    final feito = m.concluida;
    final atual = feito ? m.alvo : m.progresso;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        label: '${textoMissao(m)}: $atual / ${m.alvo}',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  feito
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: feito ? Cores.ouro : Cores.suave,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(textoMissao(m), style: corpo(16))),
                Text(
                  '${milhar(atual)} / ${milhar(m.alvo)}',
                  style: corpo(14, Cores.suave),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: atual / m.alvo,
                minHeight: 7,
                backgroundColor: Cores.painel2,
                color: feito ? Cores.ouro : Cores.agua,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _marco(int dias, int seq) {
    final feito = seq >= dias;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: feito ? const Color(0xFF4A3A10) : Cores.painel2,
        border: Border.all(color: feito ? Cores.ouro : Cores.borda),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(textoDias(dias), style: corpo(13, Cores.suave)),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.star_rounded, color: Cores.ouro, size: 16),
                Text(
                  '+${EstadoMissoes.recompensaMarco(dias)}',
                  style: titulo(17),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
