import 'dart:math';

import 'package:flutter/material.dart';

import '../core/passe.dart';
import '../l10n/textos_loja.dart';
import '../shop/carteira.dart';
import '../shop/dinheiro.dart';
import '../shop/produtos.dart';
import '../ui/kit.dart';
import '../ui/palette.dart';
import '../ui/tela_capi.dart';
import 'loja_screen.dart';
import 'rotas.dart';

const _roxo = Color(0xFF6A3FC8);
const _roxoEscuro = Color(0xFF3A1F7A);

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
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_d.loja, _c]),
    builder: (context, _) {
      final agora = _agora;
      return TelaCapi(
        titulo: trLoja('Passe do Capi'),
        escurecer: 0.3,
        direita: SaldoEstrelas(saldo: _c.saldo),
        corpo: ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 28),
          itemCount: PasseDoCapi.niveis + 2,
          itemBuilder: (_, i) {
            final Widget w = switch (i) {
              0 => _cabecalho(agora),
              1 => _titulosTrilhas(),
              _ => _linha(i - 1, agora),
            };
            return i < 10
                ? Entrada(
                    atraso: Duration(milliseconds: 40 * i),
                    child: w,
                  )
                : w;
          },
        ),
      );
    },
  );

  Widget _cabecalho(DateTime agora) {
    final nivel = PasseDoCapi.nivel(_c, agora);
    final pontos = PasseDoCapi.pontos(_c, agora);
    final premium = PasseDoCapi.premium(_c, agora);
    final preco = _d.loja.preco(Produto.passeCapi);
    final meta = PasseDoCapi.niveis * PasseDoCapi.pontosPorNivel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: PainelCapi(
        raio: 22,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              trLoja('Temporada {t}: faltam {n} dias', {
                't': PasseDoCapi.temporada(agora),
                'n': PasseDoCapi.diasRestantes(agora),
              }),
              style: corpo(14, Cores.suave),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                const Icon(
                  Icons.military_tech_rounded,
                  color: Cores.ouro,
                  size: 30,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: TextoContorno(
                      trLoja('Nível {n} de {t}', {
                        'n': nivel,
                        't': PasseDoCapi.niveis,
                      }),
                      tamanho: 24,
                      cor: Cores.ouro,
                      maxLinhas: 1,
                    ),
                  ),
                ),
                if (premium)
                  const Icon(
                    Icons.workspace_premium_rounded,
                    color: Color(0xFFD9B8FF),
                    size: 28,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _BarraProgresso(valor: (pontos / meta).clamp(0.0, 1.0)),
            const SizedBox(height: 6),
            Text(
              trLoja('Cada estrela ganha jogando vale 1 ponto. {p} de {m}.', {
                'p': pontos,
                'm': meta,
              }),
              style: corpo(13.5, Cores.suave),
            ),
            if (!premium) ...[
              const SizedBox(height: 12),
              Semantics(
                container: true,
                child: BotaoCapi(
                  texto: _comprando
                      ? trLoja('Abrindo…')
                      : trLoja('Liberar a trilha premium: {preco}', {
                          'preco': preco,
                        }),
                  rotulo: trLoja('Comprar {item} por {preco}', {
                    'item': Produto.passeCapi.nome,
                    'preco': preco,
                  }),
                  icone: Icons.workspace_premium_rounded,
                  estilo: EstiloBotao.ouro,
                  altura: 50,
                  tamanhoTexto: 18,
                  aoTocar: _comprando ? null : _comprar,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Rótulos das duas colunas.
  Widget _titulosTrilhas() {
    Widget rotulo(String t, Color cor) => Expanded(
      child: Container(
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: cor,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white.withValues(alpha: 0.7)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: TextoContorno(t.toUpperCase(), tamanho: 16, maxLinhas: 1),
        ),
      ),
    );
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            const SizedBox(width: 44),
            rotulo(trLoja('grátis'), Cores.painel2),
            const SizedBox(width: 8),
            rotulo(trLoja('premium'), _roxo),
          ],
        ),
      ),
    );
  }

  Widget _linha(int n, DateTime agora) {
    final nivel = PasseDoCapi.trilha[n - 1];
    final alcancado = n <= PasseDoCapi.nivel(_c, agora);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Center(
              child: ExcludeSemantics(
                child: Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: alcancado
                          ? const [Color(0xFFFFE58A), Cores.ouroEscuro]
                          : const [Cores.painel2, Cores.painel],
                    ),
                    border: Border.all(
                      color: alcancado
                          ? Colors.white
                          : Cores.borda.withValues(alpha: 0.5),
                      width: 2,
                    ),
                  ),
                  child: TextoContorno(
                    '$n',
                    tamanho: 17,
                    cor: alcancado ? Colors.white : Cores.suave,
                    maxLinhas: 1,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: _premio(n, nivel.gratis, premium: false, agora: agora),
          ),
          const SizedBox(width: 8),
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
      container: true,
      button: true,
      enabled: pode,
      label: trLoja('Nível {n}, {trilha}: {premio}. {estado}', {
        'n': n,
        'trilha': trilha,
        'premio': texto,
        'estado': estado,
      }),
      excludeSemantics: true,
      onTap: pode ? () => _pegar(n, premium: premium) : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: pode ? () => _pegar(n, premium: premium) : null,
        child: _FichaPremio(
          icone: _icone(r),
          texto: texto,
          premium: premium,
          estado: pegou
              ? _Estado.pego
              : (pode ? _Estado.disponivel : _Estado.bloqueado),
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
    if (r.ferramenta case final f?) {
      return Image.asset(imagemFerramentaLoja(f), fit: BoxFit.contain);
    }
    return const EstrelaCapi(tamanho: 34);
  }
}

enum _Estado { bloqueado, disponivel, pego }

/// Ficha de um prêmio da trilha: bloqueada (apagada, com cadeado),
/// disponível (dourada, brilhando) ou já pega (com o selo de ✓).
class _FichaPremio extends StatelessWidget {
  const _FichaPremio({
    required this.icone,
    required this.texto,
    required this.premium,
    required this.estado,
  });

  final Widget icone;
  final String texto;
  final bool premium;
  final _Estado estado;

  @override
  Widget build(BuildContext context) {
    final disponivel = estado == _Estado.disponivel;
    final pego = estado == _Estado.pego;
    final bloqueado = estado == _Estado.bloqueado;
    final cores = disponivel
        ? const [Color(0xFFFFE9A0), Cores.ouro]
        : premium
        ? const [_roxo, _roxoEscuro]
        : const [Cores.painel2, Cores.painel];
    Widget ficha = Container(
      height: 92,
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: cores,
        ),
        border: Border.all(
          color: disponivel
              ? Colors.white
              : (premium ? const Color(0xFFB79CFF) : Cores.borda).withValues(
                  alpha: 0.6,
                ),
          width: disponivel ? 2.5 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: disponivel
                ? Cores.ouro.withValues(alpha: 0.75)
                : Cores.contorno.withValues(alpha: 0.35),
            blurRadius: disponivel ? 14 : 5,
            spreadRadius: disponivel ? 1 : 0,
            offset: Offset(0, disponivel ? 0 : 3),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: Opacity(opacity: bloqueado ? 0.6 : 1, child: icone),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Center(
              child: Text(
                texto,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: disponivel
                    ? corpo(13, Cores.marrom).copyWith(
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        shadows: [],
                      )
                    : corpo(13).copyWith(height: 1.1),
              ),
            ),
          ),
        ],
      ),
    );
    if (pego) ficha = Opacity(opacity: 0.7, child: ficha);
    if (disponivel && Kit.anima(context)) ficha = _Pulso(child: ficha);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ficha,
        if (!disponivel)
          Positioned(
            right: -4,
            top: -6,
            child: pego ? const _SeloPego() : const _Cadeado(),
          ),
      ],
    );
  }
}

class _SeloPego extends StatelessWidget {
  const _SeloPego();

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Cores.verde,
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: [
        BoxShadow(color: Cores.contorno.withValues(alpha: 0.4), blurRadius: 3),
      ],
    ),
    child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
  );
}

class _Cadeado extends StatelessWidget {
  const _Cadeado();

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Cores.contorno,
      border: Border.all(color: Cores.borda.withValues(alpha: 0.7), width: 1.5),
    ),
    child: const Icon(Icons.lock_rounded, size: 13, color: Cores.suave),
  );
}

/// Respiro suave de escala no prêmio pronto para pegar.
class _Pulso extends StatefulWidget {
  const _Pulso({required this.child});
  final Widget child;

  @override
  State<_Pulso> createState() => _PulsoState();
}

class _PulsoState extends State<_Pulso> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, filho) => Transform.scale(
      scale: 1 + 0.035 * Curves.easeInOut.transform(_c.value),
      child: filho,
    ),
    child: widget.child,
  );
}

/// Barra de progresso dourada, com brilho no topo.
class _BarraProgresso extends StatelessWidget {
  const _BarraProgresso({required this.valor});
  final double valor;

  @override
  Widget build(BuildContext context) => Container(
    height: 18,
    padding: const EdgeInsets.all(2.5),
    decoration: BoxDecoration(
      color: Cores.contorno,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: Cores.borda.withValues(alpha: 0.6)),
    ),
    child: LayoutBuilder(
      builder: (_, c) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: valor <= 0 ? 0 : max(c.maxHeight, c.maxWidth * valor),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFF0A8), Cores.ouro, Cores.ouroEscuro],
            ),
          ),
        ),
      ),
    ),
  );
}
