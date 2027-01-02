import 'dart:async';

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/lagoa.dart' show Ferramenta;
import '../core/passe.dart';
import '../game/cartao_fim.dart' show imagemFerramenta, nomeFerramenta;
import '../l10n/idioma.dart';
import '../l10n/textos_loja.dart';
import '../recursos.dart';
import '../services/colecao.dart';
import '../shop/carteira.dart';
import '../shop/dinheiro.dart';
import '../shop/loja_service.dart';
import '../shop/produtos.dart';
import '../ui/kit.dart';
import '../ui/painel_oferta.dart' show AncoraPreco, MedalhaJogadas, SeloOferta;
import '../ui/palette.dart';
import '../ui/tela_capi.dart';
import 'rotas.dart';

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

/// O saldo de estrelas, numa ficha.
class SaldoEstrelas extends StatelessWidget {
  const SaldoEstrelas({super.key, required this.saldo});
  final int saldo;

  @override
  Widget build(BuildContext context) => FichaSaldo(
    icone: const EstrelaCapi(tamanho: 24),
    valor: milhar(saldo),
    rotulo: trLoja('Você tem {n} estrelas', {'n': milhar(saldo)}),
  );
}

/// A imagem de uma ferramenta da loja (a mesma do jogo).
String imagemFerramentaLoja(FerramentaLoja f) =>
    imagemFerramenta(Ferramenta.values[f.index]);

String nomeFerramentaLoja(FerramentaLoja f) => switch (f) {
  FerramentaLoja.martelo => trLoja('Um martelo'),
  FerramentaLoja.pa => trLoja('Uma pá'),
  FerramentaLoja.redemoinho => trLoja('Um redemoinho'),
};

Chapeu _chapeu(String id) => Colecao.chapeus.firstWhere((c) => c.id == id);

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

  @override
  void initState() {
    super.initState();
    // Se a loja não respondeu na abertura do jogo, pergunta de novo.
    unawaited(_loja.iniciar());
  }

  bool get _mostraBoasVindas =>
      (widget.dados.vendas?.perfil.boasVindasOferecida ?? false) &&
      !_c.possui(Produto.pacoteBoasVindas.id);

  Future<void> _comprar(Produto p) async {
    if (_comprando != null) return;
    setState(() => _comprando = p);
    await comprarComAviso(context, _loja, p);
    if (mounted) setState(() => _comprando = null);
  }

  bool _vendoVideo = false;

  /// A ferramenta do vídeo grátis: a que o jogador tem menos.
  FerramentaLoja get _ferramentaDoVideo => FerramentaLoja.values.reduce(
    (a, b) => _c.ferramenta(b) < _c.ferramenta(a) ? b : a,
  );

  Future<void> _ferramentaPorVideo(FerramentaLoja f) async {
    final vendas = widget.dados.vendas;
    if (vendas == null || _vendoVideo) return;
    setState(() => _vendoVideo = true);
    final ok = await vendas.videoFerramenta(context, f);
    if (!mounted) return;
    setState(() => _vendoVideo = false);
    _avisa(
      ok
          ? trLoja('Pronto! {produto} é seu.', {
              'produto': nomeFerramentaLoja(f),
            })
          : tr('O vídeo não abriu agora. Tente de novo.'),
    );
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
    Future<bool> Function() compra, {
    required Widget imagem,
  }) async {
    final sim = await mostraCartao<bool>(
      context,
      construtor: (d) => CartaoCapi(
        titulo: item,
        estiloTitulo: EstiloBotao.ouro,
        filhos: [
          Flutuar(amplitude: 4, child: imagem),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const EstrelaCapi(tamanho: 26),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  trLoja('Gastar {n} estrelas?', {'n': preco}),
                  textAlign: TextAlign.center,
                  style: titulo(20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: BotaoCapi(
                  texto: trLoja('Agora não'),
                  estilo: EstiloBotao.azul,
                  altura: 48,
                  tamanhoTexto: 18,
                  aoTocar: () => Navigator.of(d).pop(false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BotaoCapi(
                  texto: trLoja('Comprar'),
                  altura: 48,
                  tamanhoTexto: 18,
                  aoTocar: () => Navigator.of(d).pop(true),
                ),
              ),
            ],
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
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_loja, _c]),
    builder: (context, _) => TelaCapi(
      titulo: trLoja('Loja do Capi'),
      escurecer: 0.32,
      direita: Recursos.compraComEstrelas
          ? SaldoEstrelas(saldo: _c.saldo)
          : null,
      corpo: _lista(),
    ),
  );

  Widget _lista() {
    final agora = _agora;
    var i = 0;
    Widget entra(Widget w) => Entrada(
      atraso: Duration(milliseconds: 45 * min(i++, 8)),
      child: w,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        entra(_saldos()),
        const SizedBox(height: 6),
        if (Entrega.mostraPacoteInicial(_c, agora))
          entra(
            _item(
              Produto.pacoteInicial,
              medalhao: Medalhao(
                cor: Cores.ouroEscuro,
                tamanho: 64,
                imagem: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Image.asset(
                    _chapeu('fundador').asset,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              etiqueta: _restante(agora),
              destaque: true,
            ),
          ),
        // O pacote de boas-vindas fica na loja depois de oferecido, até ser
        // comprado. Sem prazo.
        if (_mostraBoasVindas)
          entra(
            _item(
              Produto.pacoteBoasVindas,
              medalhao: Medalhao(
                cor: Cores.ouroEscuro,
                tamanho: 64,
                imagem: _trioFerramentas(),
              ),
              destaque: true,
              ancora: AncoraBoasVindas.valeCom(_loja.preco)
                  ? AncoraPreco(
                      antes: AncoraBoasVindas.texto,
                      agora: _loja.preco(Produto.pacoteBoasVindas),
                      desconto: AncoraBoasVindas.desconto,
                      claro: true,
                    )
                  : null,
            ),
          ),
        if (_c.semAnuncios)
          entra(
            FichaOpcao(
              icone: Icons.check_circle_rounded,
              cor: Cores.verde,
              titulo: trLoja('Sem anúncios entre fases'),
              detalhe: trLoja('Obrigado por apoiar o CapiMatch!'),
              botao: false,
            ),
          )
        else
          entra(
            _item(
              Produto.removerAnuncios,
              medalhao: const Medalhao(
                icone: Icons.block_rounded,
                cor: Cores.vermelho,
                tamanho: 56,
              ),
            ),
          ),
        if (Recursos.passe) entra(_linhaPasse(agora)),
        entra(TituloSecao(trLoja('Para levar à partida'))),
        if (widget.dados.vendas?.temVideoFerramenta ?? false)
          entra(
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: BotaoCapi(
                texto: tr('1 {f} com vídeo', {
                  'f': nomeFerramenta(
                    Ferramenta.values[_ferramentaDoVideo.index],
                  ).toLowerCase(),
                }),
                icone: Icons.play_circle_fill_rounded,
                estilo: EstiloBotao.azul,
                altura: 48,
                tamanhoTexto: 19,
                aoTocar: _vendoVideo
                    ? null
                    : () => _ferramentaPorVideo(_ferramentaDoVideo),
              ),
            ),
          ),
        entra(
          _item(
            Produto.jogadas5,
            medalhao: const Medalhao(
              cor: Cores.azulBotao,
              tamanho: 56,
              imagem: MedalhaJogadas(tamanho: 44),
            ),
            etiqueta: _c.continuacoes > 0
                ? trLoja('Você tem {n} usos guardados', {'n': _c.continuacoes})
                : null,
          ),
        ),
        entra(
          _item(
            Produto.martelos3,
            medalhao: Medalhao(
              cor: Cores.painel2,
              tamanho: 56,
              imagem: Padding(
                padding: const EdgeInsets.all(6),
                child: Image.asset(
                  imagemFerramentaLoja(FerramentaLoja.martelo),
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        ),
        entra(
          _item(
            Produto.miniKit,
            medalhao: Medalhao(
              cor: Cores.azulBotao,
              tamanho: 56,
              imagem: _trioFerramentas(),
            ),
          ),
        ),
        entra(
          _item(
            Produto.kitFerramentas,
            medalhao: Medalhao(
              cor: const Color(0xFF8E5BD8),
              tamanho: 56,
              imagem: _trioFerramentas(),
            ),
            selo: tr('Melhor valor'),
          ),
        ),
        if (Recursos.compraComEstrelas) ...[
          entra(TituloSecao(trLoja('Gaste suas estrelas'))),
          for (final f in FerramentaLoja.values) entra(_ferramenta(f)),
          for (final c in Colecao.chapeus)
            if (Economia.precoChapeu.containsKey(c.id) &&
                !widget.dados.colecao.liberado(c))
              entra(_chapeuAVenda(c)),
        ],
        if (Entrega.mostraPacotesDeEstrelas(_c, agora)) ...[
          entra(TituloSecao(trLoja('Estrelas'))),
          for (final (k, p) in [
            (0, Produto.estrelas150),
            (1, Produto.estrelas400),
            (2, Produto.estrelas1000),
          ])
            entra(
              _item(
                p,
                medalhao: Medalhao(
                  cor: Cores.ouroEscuro,
                  tamanho: 56,
                  imagem: _pilhaEstrelas(k + 1),
                ),
              ),
            ),
        ],
        const SizedBox(height: 14),
        if (!_loja.disponivel)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              trLoja('A loja não está disponível agora. Tente mais tarde.'),
              textAlign: TextAlign.center,
              style: corpo(14, Cores.suave),
            ),
          ),
        BotaoCapi(
          texto: tr('Restaurar compras'),
          icone: Icons.restore_rounded,
          estilo: EstiloBotao.azul,
          altura: 46,
          tamanhoTexto: 18,
          aoTocar: _restaurar,
        ),
        if (_d.anuncios.pedeOpcoesDePrivacidade) ...[
          const SizedBox(height: 10),
          BotaoCapi(
            texto: trLoja('Opções de privacidade dos anúncios'),
            icone: Icons.privacy_tip_rounded,
            estilo: EstiloBotao.neutro,
            altura: 46,
            tamanhoTexto: 17,
            aoTocar: _d.anuncios.mostraOpcoesDePrivacidade,
          ),
        ],
        const SizedBox(height: 14),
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

  /// Ferramentas e usos de +5 jogadas guardados, numa faixa só.
  Widget _saldos() {
    Widget ficha(Widget icone, int n, String rotulo) => Semantics(
      container: true,
      label: rotulo,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 28, height: 28, child: icone),
          const SizedBox(width: 3),
          TextoContorno('$n', tamanho: 18, maxLinhas: 1),
        ],
      ),
    );
    return Semantics(
      container: true,
      label: tr('Seu estoque'),
      child: PainelCapi(
        raio: 18,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Wrap(
          alignment: WrapAlignment.spaceEvenly,
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final f in FerramentaLoja.values)
              ficha(
                Image.asset(
                  imagemFerramentaLoja(f),
                  excludeFromSemantics: true,
                ),
                _c.ferramenta(f),
                '${nomeFerramentaLoja(f)}. '
                '${trLoja('Você tem {n}', {'n': _c.ferramenta(f)})}',
              ),
            ficha(
              const MedalhaJogadas(tamanho: 28),
              _c.continuacoes,
              '${tr('+5 jogadas')}. '
              '${trLoja('Você tem {n} usos guardados', {'n': _c.continuacoes})}',
            ),
          ],
        ),
      ),
    );
  }

  Widget _trioFerramentas() => Stack(
    alignment: Alignment.center,
    children: [
      for (final (k, f) in FerramentaLoja.values.indexed)
        Transform.translate(
          offset: Offset((k - 1) * 9.0, (k == 1 ? -4 : 3).toDouble()),
          child: Image.asset(
            imagemFerramentaLoja(f),
            width: 28,
            height: 28,
            excludeFromSemantics: true,
          ),
        ),
    ],
  );

  Widget _pilhaEstrelas(int n) => Stack(
    alignment: Alignment.center,
    children: [
      for (var k = 0; k < n; k++)
        Transform.translate(
          offset: Offset((k - (n - 1) / 2) * 9, k.isEven ? 2 : -4),
          child: EstrelaCapi(tamanho: 26 + 2.0 * n),
        ),
    ],
  );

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

  Widget _item(
    Produto p, {
    required Widget medalhao,
    String? etiqueta,
    bool destaque = false,
    Widget? ancora,
    String? selo,
  }) {
    final preco = _loja.preco(p);
    final comprando = _comprando == p;
    return _CartaoProduto(
      medalhao: medalhao,
      nome: p.nome,
      descricao: p.descricao,
      etiqueta: etiqueta,
      preco: comprando ? trLoja('Abrindo…') : preco,
      rotulo: trLoja('Comprar {item} por {preco}', {
        'item': p.nome,
        'preco': preco,
      }),
      destaque: destaque,
      ancora: ancora,
      selo: selo,
      aoTocar: comprando ? null : () => _comprar(p),
    );
  }

  Widget _ferramenta(FerramentaLoja f) {
    final preco = Economia.precoFerramenta[f]!;
    final nome = nomeFerramentaLoja(f);
    Widget img(double t) => Image.asset(
      imagemFerramentaLoja(f),
      width: t,
      height: t,
      excludeFromSemantics: true,
    );
    return _CartaoProduto(
      medalhao: Medalhao(
        cor: Cores.painel2,
        tamanho: 56,
        imagem: Padding(padding: const EdgeInsets.all(6), child: img(44)),
      ),
      nome: nome,
      descricao: trLoja('Você tem {n}', {'n': _c.ferramenta(f)}),
      preco: '$preco',
      estrelas: true,
      rotulo: trLoja('Comprar {item} por {n} estrelas', {
        'item': nome,
        'n': preco,
      }),
      aoTocar: () => _gastar(
        nome,
        preco,
        () => Economia.compraFerramenta(_c, f),
        imagem: img(72),
      ),
    );
  }

  Widget _chapeuAVenda(Chapeu c) {
    final preco = Economia.precoChapeu[c.id]!;
    Widget img(double t) => Image.asset(
      c.asset,
      width: t,
      height: t,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );
    return _CartaoProduto(
      medalhao: Medalhao(
        cor: const Color(0xFF2FA3A0),
        tamanho: 56,
        imagem: Padding(padding: const EdgeInsets.all(6), child: img(44)),
      ),
      nome: c.nome,
      descricao: c.marco,
      preco: '$preco',
      estrelas: true,
      rotulo: trLoja('Comprar {item} por {n} estrelas', {
        'item': c.nome,
        'n': preco,
      }),
      aoTocar: () => _gastar(
        c.nome,
        preco,
        () => Economia.compraChapeu(_c, c.id),
        imagem: img(84),
      ),
    );
  }

  Widget _linhaPasse(DateTime agora) {
    final premium = PasseDoCapi.premium(_c, agora);
    final prontas = PasseDoCapi.prontas(_c, agora);
    return FichaOpcao(
      icone: Icons.military_tech_rounded,
      cor: Cores.ouroEscuro,
      titulo: trLoja('Passe do Capi'),
      detalhe: prontas > 0
          ? trLoja('{n} prêmios para pegar. Toque para ver.', {'n': prontas})
          : premium
          ? trLoja('Premium liberado nesta temporada. Toque para ver.')
          : trLoja('Trilha premium da temporada: {preco}. Toque para ver.', {
              'preco': _loja.preco(Produto.passeCapi),
            }),
      rotulo: trLoja('Abrir o Passe do Capi'),
      brilho: prontas > 0,
      direita: prontas > 0
          ? _Selo(texto: '$prontas')
          : const Icon(Icons.chevron_right_rounded, color: Cores.suave),
      aoTocar: () => Rotas.abre(context, Rotas.passe, widget.dados).then((_) {
        if (mounted) setState(() {});
      }),
    );
  }
}

/// Bolinha vermelha com um número (prêmios prontos).
class _Selo extends StatelessWidget {
  const _Selo({required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 30),
    height: 30,
    padding: const EdgeInsets.symmetric(horizontal: 7),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Cores.vermelho,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: Colors.white, width: 2),
    ),
    child: TextoContorno(texto, tamanho: 16, maxLinhas: 1),
  );
}

/// Cartão de produto: medalhão grande, nome, o que vem e o preço no botão.
/// O botão fica à direita em telas largas e embaixo nas estreitas.
class _CartaoProduto extends StatelessWidget {
  const _CartaoProduto({
    required this.medalhao,
    required this.nome,
    required this.descricao,
    required this.preco,
    required this.rotulo,
    required this.aoTocar,
    this.etiqueta,
    this.destaque = false,
    this.estrelas = false,
    this.ancora,
    this.selo,
  });

  /// Preço antigo riscado e desconto (pacote de boas-vindas).
  final Widget? ancora;

  /// Selo no canto ("Melhor valor").
  final String? selo;

  final Widget medalhao;
  final String nome;
  final String descricao;
  final String? etiqueta;
  final String preco;
  final String rotulo;
  final bool destaque;

  /// Preço em estrelas (botão dourado com a estrela) em vez de dinheiro.
  final bool estrelas;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final corDetalhe = destaque ? Cores.marrom : Cores.suave;
    // Nó próprio: sem o container, o rótulo do botão se juntaria aos textos
    // do cartão.
    final botao = Semantics(
      container: true,
      child: estrelas
          ? BotaoCapi(
              texto: preco,
              rotulo: rotulo,
              estilo: EstiloBotao.ouro,
              prefixo: const EstrelaCapi(tamanho: 22),
              altura: 46,
              tamanhoTexto: 19,
              pulsar: destaque,
              aoTocar: aoTocar,
            )
          // Dinheiro de verdade: o mesmo botão de compra das ofertas. Só o
          // destaque pulsa, para a lista não virar um pisca-pisca.
          : BotaoCompra(
              texto: preco,
              rotulo: rotulo,
              altura: 50,
              pulsa: destaque,
              aoTocar: aoTocar,
            ),
    );
    final info = Row(
      children: [
        medalhao,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (etiqueta != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: destaque ? Cores.vermelho : Cores.ouro,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    etiqueta!,
                    style: corpo(
                      12.5,
                      destaque ? Colors.white : Cores.marrom,
                    ).copyWith(fontWeight: FontWeight.w700, shadows: []),
                  ),
                ),
              TextoContorno(nome, tamanho: 20, maxLinhas: 2),
              if (descricao.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  descricao,
                  style: corpo(
                    14,
                    corDetalhe,
                  ).copyWith(shadows: destaque ? [] : null),
                ),
              ],
              if (ancora != null) ...[const SizedBox(height: 6), ancora!],
            ],
          ),
        ),
      ],
    );
    final painel = PainelCapi(
      claro: destaque,
      raio: 20,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: LayoutBuilder(
        builder: (_, c) => c.maxWidth >= 380
            ? Row(
                children: [
                  Expanded(child: info),
                  const SizedBox(width: 10),
                  SizedBox(width: 122, child: botao),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [info, const SizedBox(height: 10), botao],
              ),
      ),
    );
    final caixa = destaque
        ? DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Cores.ouro.withValues(alpha: 0.6),
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: painel,
          )
        : painel;
    return Padding(
      padding: EdgeInsets.only(bottom: 12, top: selo == null ? 0 : 8),
      child: selo == null
          ? caixa
          : Stack(
              clipBehavior: Clip.none,
              children: [
                caixa,
                Positioned(
                  top: -10,
                  right: 10,
                  child: SeloOferta(selo!, cor: const Color(0xFF2FA84F)),
                ),
              ],
            ),
    );
  }
}
