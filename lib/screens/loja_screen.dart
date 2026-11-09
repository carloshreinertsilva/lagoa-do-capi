import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/passe.dart';
import '../l10n/idioma.dart';
import '../l10n/textos_loja.dart';
import '../services/colecao.dart';
import '../shop/carteira.dart';
import '../shop/dinheiro.dart';
import '../shop/loja_service.dart';
import '../shop/produtos.dart';
import '../ui/palette.dart';
import 'rotas.dart';

const _corBotao = Color(0xFF3A2200);

/// Compra na loja e avisa o jogador do resultado.
Future<void> comprarComAviso(
  BuildContext context,
  LojaService loja,
  Produto produto,
) async {
  final mensageiro = ScaffoldMessenger.maybeOf(context);
  final resultado = await loja.comprar(produto);
  final aviso = switch (resultado) {
    ResultadoCompra.ok => trLoja('Pronto! {produto} é seu.', {
      'produto': produto.nome,
    }),
    ResultadoCompra.pendente => trLoja(
      'Pagamento pendente. Assim que for aprovado, entregamos na hora.',
    ),
    ResultadoCompra.erro => trLoja('Não deu certo agora. Tente de novo.'),
    ResultadoCompra.indisponivel => trLoja(
      'A loja não está disponível agora. Tente mais tarde.',
    ),
    ResultadoCompra.cancelada => null,
  };
  if (aviso != null) {
    mensageiro?.showSnackBar(SnackBar(content: Text(aviso)));
  }
}

/// Título da tela com o botão de voltar.
class BarraTopo extends StatelessWidget {
  const BarraTopo({super.key, required this.titulo, this.direita});
  final String titulo;
  final Widget? direita;

  @override
  Widget build(BuildContext context) => Padding(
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
            titulo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _titulo(30),
          ),
        ),
        ?direita,
      ],
    ),
  );
}

TextStyle _titulo(double tam, [Color cor = Cores.texto]) => titulo(tam, cor);

/// O saldo de estrelas.
class SaldoEstrelas extends StatelessWidget {
  const SaldoEstrelas({super.key, required this.saldo});
  final int saldo;

  @override
  Widget build(BuildContext context) => Semantics(
    label: trLoja('Você tem {n} estrelas', {'n': milhar(saldo)}),
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, color: Cores.ouro, size: 22),
        const SizedBox(width: 3),
        Text(milhar(saldo), style: titulo(20, Cores.ouro)),
      ],
    ),
  );
}

/// A loja: tudo tem preço fixo e nada é sorteado.
class LojaScreen extends StatefulWidget {
  const LojaScreen({super.key, required this.dados, this.relogio});
  final DadosApp dados;

  /// Para os testes.
  final DateTime Function()? relogio;

  @override
  State<LojaScreen> createState() => _LojaScreenState();
}

class _LojaScreenState extends State<LojaScreen> {
  Produto? _comprando;

  Dinheiro get _d => widget.dados.dinheiro!;
  Carteira get _c => _d.carteira;
  LojaService get _loja => _d.loja;
  DateTime get _agora => (widget.relogio ?? DateTime.now)();

  Future<void> _comprar(Produto p) async {
    if (_comprando != null) return;
    setState(() => _comprando = p);
    await comprarComAviso(context, _loja, p);
    if (mounted) setState(() => _comprando = null);
  }

  void _avisa(String texto) =>
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(texto)));

  Future<void> _restaurar() async {
    try {
      await _loja.restaurar();
      if (mounted) _avisa(trLoja('Pronto! Suas compras foram verificadas.'));
    } catch (_) {
      if (mounted) _avisa(trLoja('Não deu certo agora. Tente de novo.'));
    }
  }

  /// Gastar estrelas sempre passa por uma confirmação.
  Future<void> _gastar(
    String item,
    int preco,
    Future<bool> Function() compra,
  ) async {
    final sim = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: Cores.painel2,
        title: Text(item, style: titulo(22)),
        content: Text(
          trLoja('Gastar {n} estrelas?', {'n': preco}),
          style: corpo(17),
        ),
        actions: [
          Semantics(
            button: true,
            label: trLoja('Agora não'),
            excludeSemantics: true,
            child: TextButton(
              onPressed: () => Navigator.of(d).pop(false),
              child: Text(trLoja('Agora não'), style: corpo(16, Cores.suave)),
            ),
          ),
          Semantics(
            button: true,
            label: trLoja('Comprar'),
            excludeSemantics: true,
            child: TextButton(
              onPressed: () => Navigator.of(d).pop(true),
              child: Text(trLoja('Comprar'), style: corpo(16, Cores.ouro)),
            ),
          ),
        ],
      ),
    );
    if (sim != true) return;
    final ok = await compra();
    if (mounted) {
      _avisa(
        ok
            ? trLoja('Pronto! {produto} é seu.', {'produto': item})
            : trLoja('Faltam estrelas para esta compra.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Container(
      decoration: fundoJogo,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_loja, _c]),
          builder: (context, _) => Column(
            children: [
              BarraTopo(
                titulo: trLoja('Loja do Capi'),
                direita: SaldoEstrelas(saldo: _c.saldo),
              ),
              Expanded(child: _lista()),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _lista() {
    final agora = _agora;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (Entrega.mostraPacoteInicial(_c, agora)) ...[
          _item(
            Produto.pacoteInicial,
            icone: Icons.card_giftcard_rounded,
            etiqueta: _restante(agora),
            destaque: true,
          ),
        ],
        if (_c.semAnuncios)
          _Linha(
            icone: Icons.check_circle_rounded,
            titulo: trLoja('Sem anúncios entre fases'),
            texto: trLoja('Obrigado por apoiar o CapiMatch!'),
          )
        else
          _item(Produto.removerAnuncios, icone: Icons.block_rounded),
        _linhaPasse(agora),
        _secao(trLoja('Para levar à partida')),
        _item(
          Produto.continuacoes5,
          icone: Icons.more_time_rounded,
          etiqueta: trLoja('Você tem {n} usos guardados', {
            'n': _c.continuacoes,
          }),
        ),
        _item(Produto.kitFerramentas, icone: Icons.handyman_rounded),
        _secao(trLoja('Gaste suas estrelas')),
        for (final f in FerramentaLoja.values) _ferramenta(f),
        for (final c in Colecao.chapeus)
          if (Economia.precoChapeu.containsKey(c.id) &&
              !widget.dados.colecao.liberado(c))
            _chapeu(c),
        if (Entrega.mostraPacotesDeEstrelas(_c, agora)) ...[
          _secao(trLoja('Estrelas')),
          for (final p in [
            Produto.estrelas150,
            Produto.estrelas400,
            Produto.estrelas1000,
          ])
            _item(p, icone: Icons.star_rounded),
        ],
        const SizedBox(height: 8),
        if (!_loja.disponivel)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              trLoja('A loja não está disponível agora. Tente mais tarde.'),
              textAlign: TextAlign.center,
              style: corpo(14, Cores.suave),
            ),
          ),
        _botaoTexto(tr('Restaurar compras'), _restaurar),
        if (_d.anuncios.pedeOpcoesDePrivacidade)
          _botaoTexto(
            trLoja('Opções de privacidade dos anúncios'),
            _d.anuncios.mostraOpcoesDePrivacidade,
          ),
        Text(
          defaultTargetPlatform == TargetPlatform.iOS
              ? trLoja(
                  'O pagamento é feito pela App Store. Nada aqui é sorteio: você sempre sabe o que está comprando.',
                )
              : trLoja(
                  'O pagamento é feito pelo Google Play. Nada aqui é sorteio: você sempre sabe o que está comprando.',
                ),
          textAlign: TextAlign.center,
          style: corpo(13, Cores.suave),
        ),
      ],
    );
  }

  String _restante(DateTime agora) {
    final inicio = _c.primeiraAbertura ?? agora;
    final horas = inicio.add(ofertaPacoteInicial).difference(agora).inHours;
    return horas >= 24
        ? trLoja('Oferta de boas-vindas: acaba em {n} dias', {
            'n': (horas / 24).ceil(),
          })
        : trLoja('Oferta de boas-vindas: acaba em {n} h', {
            'n': horas < 1 ? 1 : horas,
          });
  }

  Widget _secao(String texto) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 8),
    child: Text(texto, style: titulo(22, Cores.ouro)),
  );

  Widget _item(
    Produto p, {
    required IconData icone,
    String? etiqueta,
    bool destaque = false,
  }) {
    final preco = _loja.preco(p);
    final comprando = _comprando == p;
    return _Cartao(
      icone: icone,
      nome: p.nome,
      descricao: p.descricao,
      etiqueta: etiqueta,
      preco: comprando ? trLoja('Abrindo…') : preco,
      rotulo: trLoja('Comprar {item} por {preco}', {
        'item': p.nome,
        'preco': preco,
      }),
      destaque: destaque,
      aoTocar: comprando ? null : () => _comprar(p),
    );
  }

  Widget _ferramenta(FerramentaLoja f) {
    final preco = Economia.precoFerramenta[f]!;
    final nome = switch (f) {
      FerramentaLoja.martelo => trLoja('Um martelo'),
      FerramentaLoja.pa => trLoja('Uma pá'),
      FerramentaLoja.redemoinho => trLoja('Um redemoinho'),
    };
    return _Cartao(
      icone: Icons.construction_rounded,
      nome: nome,
      descricao: trLoja('Você tem {n}', {'n': _c.ferramenta(f)}),
      preco: _precoEstrelas(preco),
      rotulo: trLoja('Comprar {item} por {n} estrelas', {
        'item': nome,
        'n': preco,
      }),
      aoTocar: () =>
          _gastar(nome, preco, () => Economia.compraFerramenta(_c, f)),
    );
  }

  Widget _chapeu(Chapeu c) {
    final preco = Economia.precoChapeu[c.id]!;
    return _Cartao(
      imagem: c.asset,
      nome: c.nome,
      descricao: c.marco,
      preco: _precoEstrelas(preco),
      rotulo: trLoja('Comprar {item} por {n} estrelas', {
        'item': c.nome,
        'n': preco,
      }),
      aoTocar: () =>
          _gastar(c.nome, preco, () => Economia.compraChapeu(_c, c.id)),
    );
  }

  static String _precoEstrelas(int n) => '$n ★';

  Widget _linhaPasse(DateTime agora) {
    final premium = PasseDoCapi.premium(_c, agora);
    final prontas = PasseDoCapi.prontas(_c, agora);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        label: trLoja('Abrir o Passe do Capi'),
        excludeSemantics: true,
        child: Material(
          color: Cores.painel,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () =>
                Rotas.abre(context, Rotas.passe, widget.dados).then((_) {
                  if (mounted) setState(() {});
                }),
            child: _Linha(
              icone: Icons.military_tech_rounded,
              titulo: trLoja('Passe do Capi'),
              texto: prontas > 0
                  ? trLoja('{n} prêmios para pegar. Toque para ver.', {
                      'n': prontas,
                    })
                  : premium
                  ? trLoja('Premium liberado nesta temporada. Toque para ver.')
                  : trLoja(
                      'Trilha premium da temporada: {preco}. Toque para ver.',
                      {'preco': _loja.preco(Produto.passeCapi)},
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _botaoTexto(String texto, VoidCallback aoTocar) => Semantics(
    button: true,
    label: texto,
    excludeSemantics: true,
    child: TextButton(
      onPressed: aoTocar,
      child: Text(
        texto,
        textAlign: TextAlign.center,
        style: titulo(17, Cores.suave),
      ),
    ),
  );
}

class _Linha extends StatelessWidget {
  const _Linha({
    required this.icone,
    required this.titulo,
    required this.texto,
  });
  final IconData icone;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    margin: EdgeInsets.zero,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Cores.borda),
    ),
    child: Row(
      children: [
        Icon(icone, color: Cores.ouro, size: 30),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: _titulo(18)),
              Text(texto, style: corpo(14, Cores.suave)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Uma linha da loja, com a pílula de preço.
class _Cartao extends StatelessWidget {
  const _Cartao({
    required this.nome,
    required this.descricao,
    required this.preco,
    required this.rotulo,
    required this.aoTocar,
    this.icone,
    this.imagem,
    this.etiqueta,
    this.destaque = false,
  });

  final IconData? icone;
  final String? imagem;
  final String nome;
  final String descricao;
  final String? etiqueta;
  final String preco;
  final String rotulo;
  final bool destaque;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Semantics(
      button: true,
      enabled: aoTocar != null,
      label: rotulo,
      excludeSemantics: true,
      child: Material(
        color: destaque ? const Color(0xFF3B2A7A) : Cores.painel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: destaque ? Cores.ouro : Cores.borda),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: aoTocar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 42,
                  height: 42,
                  child: imagem != null
                      ? Image.asset(imagem!, fit: BoxFit.contain)
                      : Icon(icone, color: Cores.ouro, size: 32),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (etiqueta != null)
                        Text(etiqueta!, style: corpo(13, Cores.ouro)),
                      Text(nome, style: titulo(18)),
                      if (descricao.isNotEmpty)
                        Text(descricao, style: corpo(14, Cores.suave)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Cores.ouro,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(preco, style: titulo(15, _corBotao)),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
