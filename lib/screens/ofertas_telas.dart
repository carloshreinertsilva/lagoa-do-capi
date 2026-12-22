import 'package:flutter/material.dart';

import '../game/cartao_fim.dart' show imagemFerramenta, nomeFerramenta;
import '../core/lagoa.dart' show Ferramenta;
import '../game/ganchos.dart' show Pagamento;
import '../l10n/idioma.dart';
import '../ofertas/motor_ofertas.dart';
import '../services/vendas.dart';
import '../shop/carteira.dart' show FerramentaLoja;
import '../shop/loja_service.dart';
import '../shop/produtos.dart';
import '../ui/ambiente.dart' show Pulsando;
import '../ui/kit.dart';
import '../ui/painel_oferta.dart';
import '../ui/palette.dart';

/// O resultado de uma compra em palavras; null se o jogador só desistiu.
String? textoDaCompra(ResultadoCompra r, String nome) => switch (r) {
  ResultadoCompra.ok => tr('Pronto! {produto} é seu.', {'produto': nome}),
  ResultadoCompra.pendente => tr(
    'Pagamento pendente. Assim que for aprovado, entregamos na hora.',
  ),
  ResultadoCompra.erro => tr('Não deu certo agora. Tente de novo.'),
  ResultadoCompra.indisponivel => tr(
    'A loja não está disponível agora. Tente mais tarde.',
  ),
  ResultadoCompra.cancelada => null,
};

/// Avisa o resultado de uma compra feita numa oferta.
void avisaCompra(BuildContext context, ResultadoCompra r, String nome) {
  final texto = textoDaCompra(r, nome);
  if (texto == null) return;
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));
}

/// O pacote de boas-vindas, uma vez, depois da 8ª vitória. Mostra tudo o que
/// vem dentro; nada de prazo nem de "última chance".
Future<void> mostraBoasVindas(BuildContext context, Vendas vendas) async {
  vendas.perfil.marcaBoasVindas();
  vendas.perfil.ofertaExibida();
  vendas.analise.ofertaExibida('boas_vindas', vendas.perfil.faseAtual);
  final comprou = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierLabel: tr('Pacote de boas-vindas'),
    barrierColor: const Color(0xC70B2A5C),
    transitionDuration: const Duration(milliseconds: 380),
    transitionBuilder: (_, a, _, filho) => ScaleTransition(
      scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
      child: FadeTransition(opacity: a, child: filho),
    ),
    pageBuilder: (d, _, _) => CartaoBoasVindas(vendas: vendas),
  );
  if (comprou == true) {
    vendas.perfil.ofertaAceita();
    vendas.analise.ofertaAceita('boas_vindas', vendas.perfil.faseAtual);
  } else {
    vendas.perfil.ofertaRecusada();
    vendas.analise.ofertaRecusada('boas_vindas', vendas.perfil.faseAtual);
  }
}

/// O cartão do pacote de boas-vindas (também na vitrine).
class CartaoBoasVindas extends StatefulWidget {
  const CartaoBoasVindas({super.key, required this.vendas});
  final Vendas vendas;

  @override
  State<CartaoBoasVindas> createState() => _CartaoBoasVindasState();
}

class _CartaoBoasVindasState extends State<CartaoBoasVindas> {
  bool _comprando = false;

  Future<void> _compra() async {
    setState(() => _comprando = true);
    final r = await widget.vendas.dinheiro.loja.comprar(
      Produto.pacoteBoasVindas,
    );
    if (!mounted) return;
    setState(() => _comprando = false);
    avisaCompra(context, r, Produto.pacoteBoasVindas.nome);
    if (r == ResultadoCompra.ok || r == ResultadoCompra.pendente) {
      Navigator.of(context).pop(r == ResultadoCompra.ok);
    }
  }

  Widget _item(Widget icone, String qtd, String rotulo) => Semantics(
    label: rotulo,
    excludeSemantics: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Pulsando(child: SizedBox(width: 48, height: 48, child: icone)),
        const SizedBox(height: 2),
        TextoContorno(qtd, tamanho: 20, cor: Cores.ouro, maxLinhas: 1),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final preco = widget.vendas.dinheiro.loja.preco(Produto.pacoteBoasVindas);
    Widget ferramenta(Ferramenta f, String nome) => _item(
      Image.asset(imagemFerramenta(f), excludeFromSemantics: true),
      '×$ferramentasBoasVindas',
      '$ferramentasBoasVindas $nome',
    );
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flutuar(
                amplitude: 5,
                child: Image.asset(
                  'assets/capi/comemora.webp',
                  height: 110,
                  excludeFromSemantics: true,
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -22),
                child: CartaoCapi(
                  titulo: tr('Pacote de boas-vindas'),
                  estiloTitulo: EstiloBotao.ouro,
                  largura: 350,
                  filhos: [
                    Text(
                      tr('Você pegou o jeito da lagoa! Leve um reforço:'),
                      textAlign: TextAlign.center,
                      style: corpo(16),
                    ),
                    const SizedBox(height: 12),
                    PainelCapi(
                      claro: true,
                      raio: 18,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          ferramenta(Ferramenta.martelo, tr('martelos')),
                          ferramenta(Ferramenta.pa, tr('pás')),
                          ferramenta(Ferramenta.redemoinho, tr('redemoinhos')),
                          _item(
                            const MedalhaJogadas(tamanho: 46),
                            '×$jogadasBoasVindas',
                            tr('{n} usos de +5 jogadas', {
                              'n': jogadasBoasVindas,
                            }),
                          ),
                        ],
                      ),
                    ),
                    if (AncoraBoasVindas.valeCom(
                      widget.vendas.dinheiro.loja.preco,
                    )) ...[
                      const SizedBox(height: 12),
                      AncoraPreco(
                        antes: AncoraBoasVindas.texto,
                        agora: preco,
                        desconto: AncoraBoasVindas.desconto,
                      ),
                    ],
                    const SizedBox(height: 14),
                    BotaoCompra(
                      texto: tr('Quero o pacote'),
                      detalhe: tr('9 ferramentas e 3 usos de +5 jogadas'),
                      preco: preco,
                      icone: Image.asset(
                        'assets/frutas/esp_redemoinho.webp',
                        excludeFromSemantics: true,
                      ),
                      rotulo: tr('Comprar o pacote de boas-vindas por {p}', {
                        'p': preco,
                      }),
                      aoTocar: _comprando ? null : _compra,
                    ),
                    const SizedBox(height: 4),
                    BotaoNaoObrigado(
                      texto: tr('Não, obrigado'),
                      aoTocar: _comprando
                          ? null
                          : () => Navigator.of(context).pop(false),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A ferramenta [f] acabou no meio da fase: compra do pacote pequeno ou do
/// kit, ou uma por vídeo. Só abre quando o jogador toca nela. Devolve true se
/// ele levou alguma coisa.
Future<bool> mostraReforco(
  BuildContext context,
  Vendas vendas,
  Ferramenta f,
) async {
  final fase = vendas.perfil.faseAtual;
  vendas.analise.ofertaExibida('reforco_${f.name}', fase);
  final levou = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: tr('Fechar'),
    barrierColor: const Color(0xB30B2A5C),
    transitionDuration: const Duration(milliseconds: 260),
    transitionBuilder: (_, a, _, filho) => ScaleTransition(
      scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
      child: filho,
    ),
    pageBuilder: (_, _, _) => CartaoReforco(vendas: vendas, ferramenta: f),
  );
  if (levou == true) {
    vendas.analise.ofertaAceita('reforco_${f.name}', fase);
  } else {
    vendas.analise.ofertaRecusada('reforco_${f.name}', fase);
  }
  return levou ?? false;
}

/// O cartão de [mostraReforco].
class CartaoReforco extends StatefulWidget {
  const CartaoReforco({
    super.key,
    required this.vendas,
    required this.ferramenta,
  });
  final Vendas vendas;
  final Ferramenta ferramenta;

  @override
  State<CartaoReforco> createState() => _CartaoReforcoState();
}

class _CartaoReforcoState extends State<CartaoReforco> {
  bool _aguardando = false;
  String? _aviso;

  Vendas get _v => widget.vendas;

  /// O pacote pequeno que traz a ferramenta que acabou.
  Produto get _pequeno => widget.ferramenta == Ferramenta.martelo
      ? Produto.martelos3
      : Produto.miniKit;

  Future<void> _compra(Produto p) async {
    setState(() => _aguardando = true);
    final r = await _v.dinheiro.loja.comprar(p);
    if (!mounted) return;
    if (r == ResultadoCompra.ok) return Navigator.of(context).pop(true);
    setState(() {
      _aguardando = false;
      _aviso = textoDaCompra(r, p.nome);
    });
  }

  Future<void> _video() async {
    setState(() => _aguardando = true);
    final ok = await _v.videoFerramenta(
      context,
      FerramentaLoja.values.byName(widget.ferramenta.name),
    );
    if (!mounted) return;
    if (ok) return Navigator.of(context).pop(true);
    setState(() {
      _aguardando = false;
      _aviso = tr('O vídeo não abriu agora. Tente de novo.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.ferramenta;
    final loja = _v.dinheiro.loja;
    final nome = nomeFerramenta(f);
    Widget compra(Produto p, {required bool destaque}) => BotaoCompra(
      texto: p.nome,
      detalhe: switch (p) {
        Produto.kitFerramentas => tr('3 de cada ferramenta'),
        Produto.miniKit => tr('1 de cada ferramenta'),
        _ => tr('Limpam linhas inteiras'),
      },
      preco: loja.preco(p),
      icone: Image.asset(
        imagemFerramenta(
          p == Produto.kitFerramentas ? Ferramenta.redemoinho : f,
        ),
        excludeFromSemantics: true,
      ),
      pulsa: destaque,
      rotulo: '${p.nome}, ${p.descricao}, ${loja.preco(p)}',
      aoTocar: _aguardando ? null : () => _compra(p),
    );
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: CartaoCapi(
            titulo: tr('Acabou: {f}', {'f': nome}),
            estiloTitulo: EstiloBotao.ouro,
            largura: 350,
            filhos: [
              Flutuar(
                amplitude: 4,
                child: Image.asset(
                  imagemFerramenta(f),
                  height: 72,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tr('Leve mais e continue a fase:'),
                textAlign: TextAlign.center,
                style: corpo(16),
              ),
              const SizedBox(height: 14),
              if (loja.disponivel) ...[
                compra(_pequeno, destaque: true),
                const SizedBox(height: 18),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    compra(Produto.kitFerramentas, destaque: false),
                    Positioned(
                      top: -14,
                      right: 6,
                      child: SeloOferta(
                        tr('Melhor valor'),
                        cor: const Color(0xFF2FA84F),
                      ),
                    ),
                  ],
                ),
              ],
              if (_v.temVideoFerramenta) ...[
                const SizedBox(height: 12),
                BotaoCapi(
                  texto: tr('1 {f} com vídeo', {'f': nome.toLowerCase()}),
                  icone: Icons.play_circle_fill_rounded,
                  estilo: EstiloBotao.azul,
                  altura: 48,
                  tamanhoTexto: 19,
                  aoTocar: _aguardando ? null : _video,
                ),
              ],
              if (_aviso case final a?) ...[
                const SizedBox(height: 10),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    a,
                    textAlign: TextAlign.center,
                    style: corpo(14, Cores.ouro),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              BotaoNaoObrigado(
                texto: tr('Não, obrigado'),
                aoTocar: _aguardando
                    ? null
                    : () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Convite antes do pedido de permissão do sistema: um lembrete por dia.
/// Devolve true se o jogador quis.
Future<bool> mostraConviteLembrete(BuildContext context) async {
  final sim = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: tr('Fechar'),
    barrierColor: const Color(0xB30B2A5C),
    transitionDuration: const Duration(milliseconds: 260),
    transitionBuilder: (_, a, _, filho) => ScaleTransition(
      scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
      child: filho,
    ),
    pageBuilder: (d, _, _) => Center(
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: CartaoCapi(
            titulo: tr('Lembrete diário'),
            estiloTitulo: EstiloBotao.azul,
            largura: 340,
            filhos: [
              Flutuar(
                child: Image.asset(
                  'assets/capi/comemora.webp',
                  height: 90,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tr('Quer que o Capi te chame para jogar uma vez por dia?'),
                textAlign: TextAlign.center,
                style: corpo(16),
              ),
              const SizedBox(height: 12),
              BotaoCapi(
                texto: tr('Quero'),
                icone: Icons.notifications_active_rounded,
                altura: 52,
                tamanhoTexto: 21,
                pulsar: true,
                aoTocar: () => Navigator.of(d).pop(true),
              ),
              const SizedBox(height: 4),
              BotaoNaoObrigado(
                texto: tr('Agora não'),
                aoTocar: () => Navigator.of(d).pop(false),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return sim ?? false;
}

/// Oferta de reforço no cartão de pré-fase de uma fase difícil.
class OfertaPreFase extends StatefulWidget {
  const OfertaPreFase({
    super.key,
    required this.vendas,
    required this.oferta,
    required this.fase,
    required this.aoTerminar,
  });

  final Vendas vendas;
  final Oferta oferta;
  final int fase;

  /// Chamado quando o jogador aceita ou recusa (o bloco some).
  final VoidCallback aoTerminar;

  @override
  State<OfertaPreFase> createState() => _OfertaPreFaseState();
}

class _OfertaPreFaseState extends State<OfertaPreFase> {
  bool _aguardando = false;

  Future<void> _escolhe(Opcao o) async {
    setState(() => _aguardando = true);
    final r = await widget.vendas.executa(o, widget.fase);
    if (!mounted) return;
    setState(() => _aguardando = false);
    if (r == Pagamento.pendente) {
      avisaCompra(context, ResultadoCompra.pendente, '');
    }
    if (r == Pagamento.ok) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              o == Opcao.videoMartelo
                  ? tr('Você ganhou 1 martelo!')
                  : tr('Pronto! 3 martelos na sua mochila.'),
            ),
          ),
        );
      widget.aoTerminar();
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      color: CoresCompra.fundo.withValues(alpha: 0.14),
      border: Border.all(
        color: CoresCompra.meio.withValues(alpha: 0.7),
        width: 2,
      ),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('Fase difícil! Leve um reforço:'),
          textAlign: TextAlign.center,
          style: titulo(18, Cores.ouro),
        ),
        const SizedBox(height: 8),
        PainelOferta(
          oferta: widget.oferta,
          preco: widget.vendas.preco,
          aguardando: _aguardando,
          aoEscolher: _escolhe,
          aoRecusar: () {
            widget.vendas.recusou(widget.oferta, widget.fase);
            widget.aoTerminar();
          },
        ),
      ],
    ),
  );
}
