import 'package:flutter/material.dart';

import '../core/missoes.dart';
import '../l10n/idioma.dart';
import '../services/progresso.dart';
import '../ui/kit.dart';
import '../ui/palette.dart';

const _nomesFruta = ['acerolas', 'cajus', 'jabuticabas', 'limões', 'cocos'];

/// Laranja do fogo da sequência de dias.
const corFogo = Color(0xFFFF8A3D);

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

/// Abre a folha de missões de hoje (menu e mapa usam a mesma).
Future<void> mostraMissoes(BuildContext context, Progresso p) =>
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Cores.painel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (_) =>
          MissoesSheet(estado: p.missoes(), hoje: indiceDia(DateTime.now())),
    );

/// Ícone de fogo com sombra curta, para fichas e cabeçalhos.
class IconeFogo extends StatelessWidget {
  const IconeFogo({super.key, this.tamanho = 26});
  final double tamanho;

  @override
  Widget build(BuildContext context) => Icon(
    Icons.local_fire_department_rounded,
    color: corFogo,
    size: tamanho,
    shadows: [
      Shadow(
        color: Cores.contorno.withValues(alpha: 0.8),
        offset: Offset(0, tamanho * 0.07),
        blurRadius: tamanho * 0.06,
      ),
    ],
  );
}

/// Missões de hoje, sequência de dias e prêmios já visíveis.
class MissoesSheet extends StatelessWidget {
  const MissoesSheet({super.key, required this.estado, required this.hoje});
  final EstadoMissoes estado;
  final int hoje;

  @override
  Widget build(BuildContext context) {
    final seq = estado.sequenciaEm(hoje);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Cores.painel2, Cores.painel],
          stops: [0, 0.45],
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 46,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextoContorno(
                      tr('Missões de hoje'),
                      tamanho: 26,
                      cor: Cores.ouro,
                      maxLinhas: 1,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _fichaSequencia(seq),
                ],
              ),
              const SizedBox(height: 14),
              for (final m in estado.lista) _linha(m),
              const SizedBox(height: 4),
              Text(
                estado.fechado
                    ? tr('Tudo feito por hoje. Volte amanhã!')
                    : tr(
                        'Complete as 3 para somar um dia e ganhar {e} estrelas.',
                        {'e': EstadoMissoes.estrelasPorDia},
                      ),
                style: corpo(15, Cores.texto),
              ),
              const SizedBox(height: 18),
              TextoContorno(tr('Prêmios da sequência'), tamanho: 19),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final (i, d) in const [3, 7, 14, 30].indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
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
      ),
    );
  }

  Widget _fichaSequencia(int seq) => PainelCapi(
    raio: 20,
    padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const IconeFogo(tamanho: 26),
        const SizedBox(width: 4),
        TextoContorno(textoDias(seq), tamanho: 18, maxLinhas: 1),
      ],
    ),
  );

  Widget _linha(Missao m) {
    final feito = m.concluida;
    final atual = feito ? m.alvo : m.progresso;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        label: '${textoMissao(m)}: $atual / ${m.alvo}',
        excludeSemantics: true,
        child: PainelCapi(
          raio: 18,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Row(
            children: [
              _marcador(feito),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(textoMissao(m), style: corpo(16))),
                        const SizedBox(width: 6),
                        Text(
                          '${milhar(atual)} / ${milhar(m.alvo)}',
                          style: corpo(14, feito ? Cores.ouro : Cores.suave),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    BarraGordinha(valor: atual / m.alvo),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _marcador(bool feito) => Container(
    width: 32,
    height: 32,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: feito
          ? const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF9BF06A), Cores.verdeEscuro],
            )
          : null,
      color: feito ? null : Cores.contorno.withValues(alpha: 0.45),
      border: Border.all(
        color: feito ? Colors.white : Cores.borda.withValues(alpha: 0.6),
        width: 2,
      ),
    ),
    child: feito
        ? const Icon(Icons.check_rounded, color: Colors.white, size: 22)
        : null,
  );

  Widget _marco(int dias, int seq) {
    final feito = seq >= dias;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: feito
              ? const [Color(0xFFFFE58A), Cores.ouroEscuro]
              : [Cores.painel2, Cores.painel],
        ),
        border: Border.all(
          color: feito ? Colors.white : Cores.borda.withValues(alpha: 0.7),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              textoDias(dias),
              style: corpo(13, feito ? Cores.marrom : Cores.suave),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const EstrelaCapi(tamanho: 22),
                const SizedBox(width: 2),
                TextoContorno(
                  '+${EstadoMissoes.recompensaMarco(dias)}',
                  tamanho: 17,
                  maxLinhas: 1,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra de progresso gordinha: trilho azul-escuro e enchimento ouro com
/// brilho em cima.
class BarraGordinha extends StatelessWidget {
  const BarraGordinha({
    super.key,
    required this.valor,
    this.altura = 12,
    this.cheia = false,
  });

  final double valor, altura;

  /// Concluída: o enchimento fica verde.
  final bool cheia;

  @override
  Widget build(BuildContext context) {
    final v = valor.clamp(0.0, 1.0);
    final r = BorderRadius.circular(altura / 2);
    return Container(
      height: altura,
      decoration: BoxDecoration(
        color: Cores.contorno.withValues(alpha: 0.75),
        borderRadius: r,
        border: Border.all(color: Cores.contorno, width: 1.2),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: v,
          heightFactor: 1,
          child: v == 0
              ? const SizedBox.shrink()
              : DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: r,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: cheia
                          ? const [Color(0xFF9BF06A), Cores.verde]
                          : const [Color(0xFFFFE58A), Cores.ouro],
                    ),
                  ),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: FractionallySizedBox(
                      widthFactor: 1,
                      heightFactor: 0.4,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: altura / 3),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.5),
                            borderRadius: r,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
