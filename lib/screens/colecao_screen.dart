import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/idioma.dart';
import '../services/colecao.dart';
import '../ui/imagem_pilha.dart';
import '../ui/kit.dart';
import '../ui/palette.dart';
import '../ui/pilha_capi.dart';
import '../ui/tela_capi.dart';
import 'rotas.dart';

/// Tira ~80% da saturação (chapéu e bicho ainda não ganhos).
const _apagado = ColorFilter.matrix(<double>[
  0.45, 0.46, 0.09, 0, 0, //
  0.17, 0.74, 0.09, 0, 0, //
  0.17, 0.46, 0.37, 0, 0, //
  0, 0, 0, 1, 0, //
]);

/// A pilha de bichos, o guarda-roupa e o botão de compartilhar.
class ColecaoScreen extends StatefulWidget {
  const ColecaoScreen({super.key, required this.dados});
  final DadosApp dados;

  @override
  State<ColecaoScreen> createState() => _ColecaoScreenState();
}

class _ColecaoScreenState extends State<ColecaoScreen> {
  bool _gerando = false;
  final _chaveBotao = GlobalKey();

  Colecao get _c => widget.dados.colecao;

  Future<void> _compartilha() async {
    if (_gerando) return;
    setState(() => _gerando = true);
    final mensageiro = ScaffoldMessenger.of(context);
    final caixa = _chaveBotao.currentContext?.findRenderObject() as RenderBox?;
    final origem = caixa == null
        ? null
        : caixa.localToGlobal(Offset.zero) & caixa.size;
    try {
      final png = await geraImagemDaPilha(_c);
      await SharePlus.instance.share(
        ShareParams(
          text: tr('Olha a minha pilha no CapiMatch! Vem jogar comigo.'),
          files: [
            XFile.fromData(
              png,
              mimeType: 'image/png',
              name: 'minha-pilha-capimatch.png',
            ),
          ],
          fileNameOverrides: const ['minha-pilha-capimatch.png'],
          sharePositionOrigin: origem,
        ),
      );
    } catch (e) {
      debugPrint('Compartilhar: $e');
      mensageiro.showSnackBar(
        SnackBar(content: Text(tr('Não deu para compartilhar agora.'))),
      );
    } finally {
      if (mounted) setState(() => _gerando = false);
    }
  }

  @override
  Widget build(BuildContext context) => TelaCapi(
    titulo: tr('Minha pilha'),
    escurecer: 0.18,
    corpo: ListenableBuilder(
      listenable: _c,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Entrada(child: _palco()),
          const SizedBox(height: 12),
          Entrada(
            atraso: const Duration(milliseconds: 80),
            child: _compartilhar(),
          ),
          Entrada(
            atraso: const Duration(milliseconds: 140),
            child: TituloSecao(tr('Bichos da pilha')),
          ),
          Entrada(atraso: const Duration(milliseconds: 180), child: _proximo()),
          const SizedBox(height: 12),
          Entrada(atraso: const Duration(milliseconds: 220), child: _bichos()),
          Entrada(
            atraso: const Duration(milliseconds: 260),
            child: TituloSecao(tr('Guarda-roupa')),
          ),
          Text(
            tr('Cada chapéu mostra como ganhar. Nada de sorteio.'),
            style: corpo(15, Cores.suave),
          ),
          const SizedBox(height: 12),
          Entrada(atraso: const Duration(milliseconds: 300), child: _chapeus()),
        ],
      ),
    ),
  );

  /// O Capi com a pilha, num palco com luz por trás.
  Widget _palco() => SizedBox(
    height: 290,
    child: Stack(
      alignment: Alignment.bottomCenter,
      children: [
        // Luz e sombra no chão.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, 0.2),
                radius: 0.8,
                colors: [
                  const Color(0xFFFFF3CF).withValues(alpha: 0.55),
                  const Color(0xFFFFF3CF).withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 4,
          child: Container(
            width: 170,
            height: 22,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(Radius.elliptical(85, 11)),
              color: Cores.contorno.withValues(alpha: 0.35),
            ),
          ),
        ),
        Positioned.fill(
          bottom: 12,
          child: Semantics(
            container: true,
            label: tr('Capi com {n} bichos na pilha', {'n': _c.bichosGanhos}),
            excludeSemantics: true,
            child: Flutuar(
              amplitude: 4,
              respiro: 0.012,
              child: PilhaCapi(colecao: _c),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _compartilhar() => KeyedSubtree(
    key: _chaveBotao,
    child: BotaoCapi(
      texto: tr('Compartilhar minha pilha'),
      icone: Icons.ios_share_rounded,
      altura: 54,
      tamanhoTexto: 20,
      aoTocar: _gerando ? null : _compartilha,
    ),
  );

  Widget _proximo() {
    final p = _c.proximoBicho;
    final String texto;
    if (p == null) {
      texto = tr('Todos os bichos estão na pilha!');
    } else {
      final n = _c.filhotesParaProximo;
      texto = n == 1
          ? tr('Falta 1 filhote para o próximo bicho: {b}', {
              'b': Colecao.nomeBicho(p),
            })
          : tr('Faltam {n} filhotes para o próximo bicho: {b}', {
              'n': n,
              'b': Colecao.nomeBicho(p),
            });
    }
    final feitos = p == null
        ? Colecao.filhotesPorBicho
        : Colecao.filhotesPorBicho - _c.filhotesParaProximo;
    return PainelCapi(
      raio: 18,
      padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
      child: Row(
        children: [
          if (p != null)
            Opacity(opacity: 0.85, child: ImagemBicho(id: p, tam: 44))
          else
            const EstrelaCapi(tamanho: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(texto, style: corpo(14.5)),
                const SizedBox(height: 6),
                ExcludeSemantics(
                  child: Row(
                    children: [
                      for (var i = 0; i < Colecao.filhotesPorBicho; i++) ...[
                        if (i > 0) const SizedBox(width: 4),
                        Expanded(
                          child: Container(
                            height: 10,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(5),
                              color: i < feitos ? Cores.verde : Cores.contorno,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bichos() => LayoutBuilder(
    builder: (_, box) {
      final colunas = box.maxWidth < 360 ? 3 : 4;
      final largura = (box.maxWidth - 8 * (colunas - 1)) / colunas;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < Colecao.bichos.length; i++)
            SizedBox(
              width: largura,
              child: _CartaoBicho(
                id: Colecao.bichos[i],
                ganho: i < _c.bichosGanhos,
                filhotes: Colecao.filhotesDoBicho(i),
              ),
            ),
        ],
      );
    },
  );

  Widget _chapeus() => LayoutBuilder(
    builder: (_, box) {
      final colunas = box.maxWidth < 360 ? 2 : 3;
      final largura = (box.maxWidth - 10 * (colunas - 1)) / colunas;
      final usado = _c.chapeuUsado;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          SizedBox(
            width: largura,
            child: _CartaoChapeu(
              nome: tr('Sem chapéu'),
              detalhe: usado == null ? tr('Em uso') : tr('Usar'),
              liberado: true,
              emUso: usado == null,
              aoTocar: () => _c.usa(null),
            ),
          ),
          for (final c in Colecao.chapeus)
            SizedBox(
              width: largura,
              child: _CartaoChapeu(
                nome: c.nome,
                asset: c.asset,
                detalhe: !_c.liberado(c)
                    ? c.marco
                    : (usado == c ? tr('Em uso') : tr('Usar')),
                liberado: _c.liberado(c),
                emUso: usado == c,
                aoTocar: () => _c.usa(c),
              ),
            ),
        ],
      );
    },
  );
}

class _CartaoBicho extends StatelessWidget {
  const _CartaoBicho({
    required this.id,
    required this.ganho,
    required this.filhotes,
  });
  final String id;
  final bool ganho;
  final int filhotes;

  @override
  Widget build(BuildContext context) {
    final nome = Colecao.nomeBicho(id);
    final detalhe = tr('{n} filhotes', {'n': filhotes});
    return Semantics(
      container: true,
      label: ganho
          ? tr('{b}, na pilha', {'b': nome})
          : tr('{b}: {d}', {'b': nome, 'd': detalhe}),
      excludeSemantics: true,
      child: Container(
        height: 98,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: ganho
                ? const [Color(0xFF5FD4E6), Cores.agua]
                : const [Cores.painel2, Cores.painel],
          ),
          border: Border.all(
            color: ganho ? Colors.white : Cores.borda.withValues(alpha: 0.5),
            width: ganho ? 2 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Cores.contorno.withValues(alpha: 0.35),
              blurRadius: 5,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Expanded(
              child: ganho
                  ? ImagemBicho(id: id, tam: 50)
                  : Opacity(
                      opacity: 0.45,
                      child: ColorFiltered(
                        colorFilter: _apagado,
                        child: ImagemBicho(id: id, tam: 46),
                      ),
                    ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: TextoContorno(nome, tamanho: 14, maxLinhas: 1),
            ),
            if (!ganho)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  detalhe,
                  maxLines: 1,
                  style: corpo(11.5, Cores.suave),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CartaoChapeu extends StatelessWidget {
  const _CartaoChapeu({
    required this.nome,
    required this.detalhe,
    required this.liberado,
    required this.emUso,
    required this.aoTocar,
    this.asset,
  });
  final String nome;
  final String detalhe;
  final bool liberado;
  final bool emUso;
  final VoidCallback aoTocar;
  final String? asset;

  @override
  Widget build(BuildContext context) {
    final cores = emUso
        ? const [Color(0xFFFFE9A0), Cores.ouro]
        : liberado
        ? const [Color(0xFF3D86D6), Cores.painel2]
        : const [Color(0xFF123B73), Color(0xFF0A2A5A)];
    final Widget imagem = asset == null
        ? Icon(
            Icons.do_not_disturb_alt_rounded,
            color: emUso ? Cores.marrom : Cores.suave,
            size: 44,
          )
        : liberado
        ? Image.asset(asset!, fit: BoxFit.contain)
        : Opacity(
            opacity: 0.5,
            child: ColorFiltered(
              colorFilter: _apagado,
              child: Image.asset(asset!, fit: BoxFit.contain),
            ),
          );
    final corTexto = emUso ? Cores.marrom : Cores.texto;
    final ficha = Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: cores,
        ),
        border: Border.all(
          color: emUso
              ? Colors.white
              : Cores.borda.withValues(alpha: liberado ? 0.7 : 0.35),
          width: emUso ? 3 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: emUso
                ? Cores.ouro.withValues(alpha: 0.7)
                : Cores.contorno.withValues(alpha: 0.4),
            blurRadius: emUso ? 14 : 5,
            spreadRadius: emUso ? 1 : 0,
            offset: Offset(0, emUso ? 0 : 3),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(height: 70, child: Center(child: imagem)),
          const SizedBox(height: 6),
          Text(
            nome,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: emUso
                ? titulo(15, Cores.marrom).copyWith(shadows: [])
                : titulo(15).copyWith(height: 1.1),
          ),
          const SizedBox(height: 4),
          Text(
            detalhe,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: corpo(
              12.5,
              liberado ? corTexto : Cores.ouro,
            ).copyWith(height: 1.1, shadows: emUso ? [] : null),
          ),
        ],
      ),
    );
    return Semantics(
      container: true,
      button: true,
      enabled: liberado,
      selected: emUso,
      label: '$nome. $detalhe',
      excludeSemantics: true,
      onTap: liberado ? aoTocar : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: liberado ? aoTocar : null,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ficha,
            if (emUso)
              const Positioned(right: -4, top: -6, child: _SeloEmUso()),
            if (!liberado)
              Positioned(
                right: 6,
                top: 6,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Cores.contorno,
                    border: Border.all(color: Cores.ouro, width: 1.5),
                  ),
                  child: const Icon(
                    Icons.lock_rounded,
                    size: 14,
                    color: Cores.ouro,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SeloEmUso extends StatelessWidget {
  const _SeloEmUso();

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Cores.verde,
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: [
        BoxShadow(color: Cores.contorno.withValues(alpha: 0.4), blurRadius: 3),
      ],
    ),
    child: const Icon(Icons.check_rounded, size: 17, color: Colors.white),
  );
}
