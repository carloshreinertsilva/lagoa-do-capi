import 'package:flutter/material.dart';

import '../core/passe.dart';
import '../l10n/textos_loja.dart';
import '../shop/carteira.dart';
import '../shop/dinheiro.dart';
import '../shop/produtos.dart';
import '../ui/palette.dart';
import 'loja_screen.dart';
import 'rotas.dart';

/// O Passe do Capi: a trilha grátis e a premium lado a lado, com todos os
/// prêmios à vista desde o início.
class PasseScreen extends StatefulWidget {
  const PasseScreen({super.key, required this.dados, this.relogio});
  final DadosApp dados;

  /// Para os testes.
  final DateTime Function()? relogio;

  @override
  State<PasseScreen> createState() => _PasseScreenState();
}

class _PasseScreenState extends State<PasseScreen> {
  bool _comprando = false;

  Dinheiro get _d => widget.dados.dinheiro!;
  Carteira get _c => _d.carteira;
  DateTime get _agora => (widget.relogio ?? DateTime.now)();

  Future<void> _comprar() async {
    if (_comprando) return;
    setState(() => _comprando = true);
    await comprarComAviso(context, _d.loja, Produto.passeCapi);
    if (mounted) setState(() => _comprando = false);
  }

  Future<void> _pegar(int n, {required bool premium}) => PasseDoCapi.pegar(
    _c,
    widget.dados.colecao,
    _agora,
    n,
    trilhaPremium: premium,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Container(
      decoration: fundoJogo,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_d.loja, _c]),
          builder: (context, _) {
            final agora = _agora;
            return Column(
              children: [
                BarraTopo(
                  titulo: trLoja('Passe do Capi'),
                  direita: SaldoEstrelas(saldo: _c.saldo),
                ),
                _cabecalho(agora),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
                    itemCount: PasseDoCapi.niveis,
                    itemBuilder: (_, i) => _linha(i + 1, agora),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );

  Widget _cabecalho(DateTime agora) {
    final nivel = PasseDoCapi.nivel(_c, agora);
    final pontos = PasseDoCapi.pontos(_c, agora);
    final premium = PasseDoCapi.premium(_c, agora);
    final preco = _d.loja.preco(Produto.passeCapi);
    final meta = PasseDoCapi.niveis * PasseDoCapi.pontosPorNivel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            trLoja('Temporada {t}: faltam {n} dias', {
              't': PasseDoCapi.temporada(agora),
              'n': PasseDoCapi.diasRestantes(agora),
            }),
            style: corpo(15, Cores.suave),
          ),
          const SizedBox(height: 4),
          Text(
            trLoja('Nível {n} de {t}', {'n': nivel, 't': PasseDoCapi.niveis}),
            style: titulo(22, Cores.ouro),
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (pontos / meta).clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: Cores.painel,
              color: Cores.ouro,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            trLoja('Cada estrela ganha jogando vale 1 ponto. {p} de {m}.', {
              'p': pontos,
              'm': meta,
            }),
            style: corpo(14, Cores.suave),
          ),
          if (!premium) ...[
            const SizedBox(height: 8),
            Semantics(
              button: true,
              enabled: !_comprando,
              label: trLoja('Comprar {item} por {preco}', {
                'item': Produto.passeCapi.nome,
                'preco': preco,
              }),
              excludeSemantics: true,
              child: FilledButton(
                onPressed: _comprando ? null : _comprar,
                style: FilledButton.styleFrom(
                  backgroundColor: Cores.ouro,
                  foregroundColor: const Color(0xFF3A2200),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _comprando
                        ? trLoja('Abrindo…')
                        : trLoja('Liberar a trilha premium: {preco}', {
                            'preco': preco,
                          }),
                    style: titulo(18, const Color(0xFF3A2200)),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _linha(int n, DateTime agora) {
    final nivel = PasseDoCapi.trilha[n - 1];
    final alcancado = n <= PasseDoCapi.nivel(_c, agora);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '$n',
              textAlign: TextAlign.center,
              style: titulo(20, alcancado ? Cores.ouro : Cores.suave),
            ),
          ),
          Expanded(
            child: _premio(n, nivel.gratis, premium: false, agora: agora),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _premio(n, nivel.premium, premium: true, agora: agora),
          ),
        ],
      ),
    );
  }

  Widget _premio(
    int n,
    Recompensa r, {
    required bool premium,
    required DateTime agora,
  }) {
    final t = PasseDoCapi.temporada(agora);
    final pegou = _c.passePegou(t, n, premium: premium);
    final pode = PasseDoCapi.podePegar(_c, agora, n, trilhaPremium: premium);
    final trilha = premium ? trLoja('premium') : trLoja('grátis');
    final texto = pegou ? r.texto : _textoDoPremio(r);
    final estado = pegou
        ? trLoja('já pego')
        : (pode ? trLoja('Toque para pegar') : trLoja('bloqueado'));
    return Semantics(
      button: true,
      enabled: pode,
      label: trLoja('Nível {n}, {trilha}: {premio}. {estado}', {
        'n': n,
        'trilha': trilha,
        'premio': texto,
        'estado': estado,
      }),
      excludeSemantics: true,
      child: Material(
        color: premium ? const Color(0xFF3B2A7A) : Cores.painel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: pode ? Cores.ouro : Cores.borda),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: pode ? () => _pegar(n, premium: premium) : null,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Row(
              children: [
                SizedBox(width: 34, height: 34, child: _icone(r)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    texto,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: corpo(14).copyWith(height: 1.1),
                  ),
                ),
                if (pegou)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Cores.agua,
                    size: 20,
                  )
                else if (!pode)
                  const Icon(Icons.lock_rounded, color: Cores.suave, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// O que o jogador vai receber de fato: um chapéu que ele já tem aparece
  /// como as estrelas que vêm no lugar.
  String _textoDoPremio(Recompensa r) {
    final c = r.chapeuDoCatalogo;
    if (c == null || !widget.dados.colecao.liberado(c)) return r.texto;
    return trLoja('{n} estrelas (você já tem {c})', {
      'n': PasseDoCapi.estrelasPorChapeuRepetido,
      'c': c.nome,
    });
  }

  Widget _icone(Recompensa r) {
    if (r.chapeuDoCatalogo case final c?) {
      return Image.asset(c.asset, fit: BoxFit.contain);
    }
    return Icon(
      r.ferramenta == null ? Icons.star_rounded : Icons.construction_rounded,
      color: Cores.ouro,
      size: 26,
    );
  }
}
