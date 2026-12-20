import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/idioma.dart';
import '../services/colecao.dart';
import '../ui/imagem_pilha.dart';
import '../ui/palette.dart';
import '../ui/pilha_capi.dart';
import 'rotas.dart';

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
  Widget build(BuildContext context) => Scaffold(
    body: Container(
      decoration: fundoJogo,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: _c,
          builder: (context, _) => Column(
            children: [
              _topo(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  children: [
                    SizedBox(
                      height: 300,
                      child: Semantics(
                        label: tr('Capi com {n} bichos na pilha', {
                          'n': _c.bichosGanhos,
                        }),
                        excludeSemantics: true,
                        child: PilhaCapi(colecao: _c),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _compartilhar(),
                    const SizedBox(height: 18),
                    Text(tr('Bichos da pilha'), style: titulo(22, Cores.ouro)),
                    const SizedBox(height: 4),
                    Text(_textoProximo(), style: corpo(15, Cores.suave)),
                    const SizedBox(height: 10),
                    _bichos(),
                    const SizedBox(height: 20),
                    Text(tr('Guarda-roupa'), style: titulo(22, Cores.ouro)),
                    const SizedBox(height: 4),
                    Text(
                      tr('Cada chapéu mostra como ganhar. Nada de sorteio.'),
                      style: corpo(15, Cores.suave),
                    ),
                    const SizedBox(height: 10),
                    _chapeus(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  String _textoProximo() {
    final p = _c.proximoBicho;
    if (p == null) return tr('Todos os bichos estão na pilha!');
    final n = _c.filhotesParaProximo;
    return n == 1
        ? tr('Falta 1 filhote para o próximo bicho: {b}', {
            'b': Colecao.nomeBicho(p),
          })
        : tr('Faltam {n} filhotes para o próximo bicho: {b}', {
            'n': n,
            'b': Colecao.nomeBicho(p),
          });
  }

  Widget _topo() => Padding(
    padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
    child: Row(
      children: [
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
        Expanded(
          child: Text(
            tr('Minha pilha'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: titulo(30),
          ),
        ),
      ],
    ),
  );

  Widget _compartilhar() {
    final texto = tr('Compartilhar minha pilha');
    return SizedBox(
      key: _chaveBotao,
      height: 54,
      child: Semantics(
        button: true,
        enabled: !_gerando,
        label: texto,
        excludeSemantics: true,
        child: FilledButton.icon(
          onPressed: _gerando ? null : _compartilha,
          style: FilledButton.styleFrom(
            backgroundColor: Cores.agua,
            foregroundColor: const Color(0xFF06262E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          icon: const Icon(Icons.ios_share_rounded),
          label: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(texto, style: titulo(20, const Color(0xFF06262E))),
          ),
        ),
      ),
    );
  }

  Widget _bichos() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (var i = 0; i < Colecao.bichos.length; i++)
        _CartaoBicho(
          id: Colecao.bichos[i],
          ganho: i < _c.bichosGanhos,
          filhotes: Colecao.filhotesDoBicho(i),
        ),
    ],
  );

  Widget _chapeus() => LayoutBuilder(
    builder: (_, box) {
      final colunas = box.maxWidth < 360 ? 2 : 3;
      final largura = (box.maxWidth - 8 * (colunas - 1)) / colunas;
      final usado = _c.chapeuUsado;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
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
      label: ganho
          ? tr('{b}, na pilha', {'b': nome})
          : tr('{b}: {d}', {'b': nome, 'd': detalhe}),
      excludeSemantics: true,
      child: Container(
        width: 74,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        decoration: BoxDecoration(
          color: ganho ? const Color(0xFF243A6E) : Cores.painel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ganho ? Cores.agua : Cores.borda),
        ),
        child: Column(
          children: [
            Opacity(
              opacity: ganho ? 1 : 0.45,
              child: ImagemBicho(id: id, tam: 44),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(nome, maxLines: 1, style: corpo(13)),
            ),
            if (!ganho)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  detalhe,
                  maxLines: 1,
                  style: corpo(12, Cores.suave),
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
    return Semantics(
      button: true,
      enabled: liberado,
      selected: emUso,
      label: '$nome. $detalhe',
      excludeSemantics: true,
      child: Material(
        color: emUso ? const Color(0xFF4A3A10) : Cores.painel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: emUso ? Cores.ouro : Cores.borda,
            width: emUso ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: liberado ? aoTocar : null,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                SizedBox(
                  height: 56,
                  child: asset == null
                      ? const Icon(
                          Icons.do_not_disturb_alt_rounded,
                          color: Cores.suave,
                          size: 36,
                        )
                      : Opacity(
                          opacity: liberado ? 1 : 0.55,
                          child: Image.asset(asset!, fit: BoxFit.contain),
                        ),
                ),
                const SizedBox(height: 4),
                Text(
                  nome,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: corpo(14).copyWith(height: 1.1),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (!liberado)
                      const Padding(
                        padding: EdgeInsets.only(right: 3),
                        child: Icon(
                          Icons.lock_rounded,
                          size: 12,
                          color: Cores.suave,
                        ),
                      ),
                    Flexible(
                      child: Text(
                        detalhe,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: corpo(
                          12.5,
                          emUso ? Cores.ouro : Cores.suave,
                        ).copyWith(height: 1.1),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
