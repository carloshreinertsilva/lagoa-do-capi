import 'package:flutter/material.dart';

import '../l10n/idioma.dart';
import '../screens/jogo/hud_jogo.dart' show imagemFruta, nomesFruta;
import '../ui/kit.dart';
import '../ui/palette.dart';
import 'colheita.dart';
import 'retencao.dart';
import 'visual.dart';

/// Fichas da sequência e da Colheita da semana no topo do mapa. Abre o
/// painel de cada uma e avisa a entrega da virada da semana.
class FaixaRetencao extends StatefulWidget {
  const FaixaRetencao({super.key, required this.retencao});
  final Retencao retencao;

  @override
  State<FaixaRetencao> createState() => _FaixaRetencaoState();
}

class _FaixaRetencaoState extends State<FaixaRetencao> {
  Retencao get _r => widget.retencao;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _avisaEntrega());
  }

  /// A semana pode virar com o jogo aberto: o aviso aparece no mapa.
  Future<void> _avisaEntrega() async {
    if (!mounted) return;
    _r.confere();
    final e = _r.entregaPendente;
    if (e == null) return;
    await _r.marcaEntregaVista();
    if (mounted) await mostraEntregaDaSemana(context, e);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _r,
    builder: (context, _) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
      child: Row(
        children: [
          _fichaSequencia(),
          if (_r.colheitaLiberada) ...[
            const SizedBox(width: 8),
            Expanded(child: _fichaColheita()),
          ] else
            const Spacer(),
        ],
      ),
    ),
  );

  Widget _toque({
    required String rotulo,
    required VoidCallback aoTocar,
    required Widget child,
  }) => Semantics(
    button: true,
    excludeSemantics: true,
    label: rotulo,
    onTap: aoTocar,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: aoTocar,
      child: child,
    ),
  );

  Widget _fichaSequencia() {
    final n = _r.diasSeguidos;
    final hoje = _r.venceuHoje;
    return _toque(
      rotulo: tr('Dias seguidos: {n}', {'n': textoDiasSeguidos(n)}),
      aoTocar: () => mostraPainelSequencia(context, _r),
      child: PainelCapi(
        raio: 18,
        padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Chama(tamanho: 26, acesa: n > 0 && hoje),
            const SizedBox(width: 3),
            TextoContorno(
              '$n',
              tamanho: 20,
              cor: n > 0 ? Cores.ouro : Colors.white,
              maxLinhas: 1,
            ),
          ],
        ),
      ),
    );
  }

  Widget _fichaColheita() {
    final c = _r.colheita;
    final i = c.proximo;
    final meta = i == null
        ? Colheita.degraus.last.meta
        : Colheita.degraus[i].meta;
    final base = i == null || i == 0 ? 0 : Colheita.degraus[i - 1].meta;
    final fracao = i == null ? 1.0 : (c.cesto - base) / (meta - base);
    final resgate = c.temResgate;
    final nome = tr(nomesFruta[c.fruta]);
    return _toque(
      rotulo: tr('Colheita da semana: {n} de {m} {fruta}', {
        'n': c.cesto,
        'm': meta,
        'fruta': nome,
      }),
      aoTocar: () => mostraPainelColheita(context, _r),
      child: PainelCapi(
        raio: 18,
        padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
        child: Row(
          children: [
            Image.asset(
              imagemFruta(c.fruta),
              width: 28,
              height: 28,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    i == null
                        ? tr('Cesto cheio!')
                        : '${tr('Colheita')} ${c.cesto}/$meta',
                    style: corpo(13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  BarrinhaCesto(fracao: fracao, altura: 7),
                ],
              ),
            ),
            if (resgate) ...[
              const SizedBox(width: 6),
              const Icon(
                Icons.card_giftcard_rounded,
                color: Cores.ouro,
                size: 22,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Aviso discreto no fim da partida: o dia da sequência fechado (com o
/// prêmio) e as frutas que foram para o cesto. Não recebe toques e some
/// sozinho, sem atrasar o cartão de fim nem as ofertas.
class AvisoFimDePartida extends StatelessWidget {
  const AvisoFimDePartida({super.key, required this.fim});
  final FimDePartida fim;

  static const duracao = Duration(milliseconds: 3200);

  @override
  Widget build(BuildContext context) {
    final dia = fim.dia;
    final fichas = <Widget>[
      if (dia != null)
        _Ficha(
          rotulo: dia.premio.vazio
              ? tr('Dia {n} seguido!', {'n': dia.dia})
              : '${tr('Dia {n} seguido!', {'n': dia.dia})} '
                    '${textoPremio(dia.premio)}',
          children: [
            const Chama(tamanho: 24),
            const SizedBox(width: 4),
            TextoContorno(
              tr('Dia {n} seguido!', {'n': dia.dia}),
              tamanho: 17,
              maxLinhas: 1,
            ),
            if (!dia.premio.vazio) ...[
              const SizedBox(width: 6),
              LinhaPremio(dia.premio, tamanho: 26),
            ],
          ],
        ),
      if (fim.colhidas > 0)
        _Ficha(
          rotulo: tr('+{n} {fruta} no cesto da semana', {
            'n': fim.colhidas,
            'fruta': tr(nomesFruta[fim.fruta]),
          }),
          children: [
            TextoContorno(
              '+${fim.colhidas}',
              tamanho: 18,
              cor: Cores.ouro,
              maxLinhas: 1,
            ),
            const SizedBox(width: 4),
            Image.asset(
              imagemFruta(fim.fruta),
              width: 24,
              height: 24,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.shopping_basket_rounded,
              color: Cores.suave,
              size: 20,
            ),
          ],
        ),
    ];
    if (fichas.isEmpty) return const SizedBox.shrink();
    final anima = Kit.anima(context);
    return Positioned(
      left: 0,
      right: 0,
      top: 6,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: duracao,
          builder: (_, k, filho) {
            // Entra rápido, fica, e sobe sumindo "para o cesto".
            final entra = (k / 0.1).clamp(0.0, 1.0);
            final sai = ((k - 0.8) / 0.2).clamp(0.0, 1.0);
            return Opacity(
              opacity: (entra * (1 - sai)).clamp(0.0, 1.0),
              child: Transform.translate(
                offset: anima
                    ? Offset(0, 14 * (1 - entra) - 18 * sai)
                    : Offset.zero,
                child: filho,
              ),
            );
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final f in fichas)
                Padding(padding: const EdgeInsets.only(bottom: 6), child: f),
            ],
          ),
        ),
      ),
    );
  }
}

class _Ficha extends StatelessWidget {
  const _Ficha({required this.rotulo, required this.children});
  final String rotulo;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: rotulo,
    excludeSemantics: true,
    child: Center(
      child: PainelCapi(
        raio: 18,
        padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    ),
  );
}
