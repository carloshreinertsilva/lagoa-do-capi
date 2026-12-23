import '../core/passe.dart';
import '../l10n/textos_loja.dart';
import 'carteira.dart';

/// O que a loja vende. Os IDs são os cadastrados na Play Console e no App
/// Store Connect; o preço da loja manda, e [precoBase] só aparece enquanto
/// ela não responde. Veja `docs/loja.md`.
///
/// Os produtos com [aVenda] falso são de versões antigas: não aparecem nem
/// são oferecidos, mas continuam aqui para "Restaurar compras" e para as
/// partes desligadas em `lib/recursos.dart`.
enum Produto {
  removerAnuncios(
    'remover_anuncios',
    'Remover anúncios',
    'Sem anúncios entre fases, para sempre.',
    'R\$ 9,90',
    centavos: 990,
  ),
  jogadas5(
    'jogadas_5',
    '+5 jogadas',
    'Mais 5 jogadas para terminar a fase.',
    'R\$ 1,90',
    centavos: 190,
  ),
  martelos3(
    'martelos_3',
    '3 martelos',
    'Cada martelo limpa uma linha inteira.',
    'R\$ 4,90',
    centavos: 490,
  ),
  miniKit(
    'mini_kit',
    'Mini kit',
    '1 martelo, 1 pá e 1 redemoinho.',
    'R\$ 4,90',
    centavos: 490,
  ),
  kitFerramentas(
    'kit_ferramentas',
    'Kit de ferramentas',
    '3 martelos, 3 pás e 3 redemoinhos.',
    'R\$ 9,90',
    centavos: 990,
  ),
  pacoteBoasVindas(
    'pacote_boas_vindas',
    'Pacote de boas-vindas',
    '3 martelos, 3 pás, 3 redemoinhos e 3 usos de +5 jogadas.',
    'R\$ 4,90',
    centavos: 490,
  ),

  // Fora de venda (versões antigas).
  pacoteInicial(
    'pacote_inicial',
    'Pacote Inicial',
    'Sem anúncios entre fases + 300 estrelas + o Capacete Dourado.',
    'R\$ 24,90',
    aVenda: false,
  ),
  continuacoes5(
    'continuacoes_5',
    '5 continuações',
    '5 usos de +5 jogadas, para quando as jogadas acabarem.',
    'R\$ 4,90',
    aVenda: false,
  ),
  estrelas150(
    'estrelas_150',
    '150 estrelas',
    '',
    'R\$ 4,90',
    estrelas: 150,
    aVenda: false,
  ),
  estrelas400(
    'estrelas_400',
    '400 estrelas',
    '',
    'R\$ 9,90',
    estrelas: 400,
    aVenda: false,
  ),
  estrelas1000(
    'estrelas_1000',
    '1.000 estrelas',
    '',
    'R\$ 19,90',
    estrelas: 1000,
    aVenda: false,
  ),
  passeCapi(
    'passe_capi',
    'Passe do Capi premium',
    'Trilha premium da temporada: 3 chapéus, 141 estrelas e ferramentas.',
    'R\$ 9,90',
    aVenda: false,
  );

  const Produto(
    this.id,
    this._nome,
    this._descricao,
    this.precoBase, {
    this.estrelas = 0,
    this.centavos = 0,
    this.aVenda = true,
  });

  final String id;
  final String precoBase;

  /// O preço de tabela em centavos de real, para o registro de compras.
  final int centavos;

  /// Aparece na loja e nas ofertas.
  final bool aVenda;

  /// Em português, que é a chave da tradução.
  final String _nome;
  final String _descricao;
  String get nomePt => _nome;
  String get descricaoPt => _descricao;
  String get nome => trLoja(_nome);
  String get descricao => _descricao.isEmpty ? '' : trLoja(_descricao);

  /// Estrelas de um pacote de estrelas.
  final int estrelas;

  /// Pode ser comprado de novo. O passe também: é um produto único por
  /// temporada, nada de assinatura. Os outros são compra única e voltam com
  /// "Restaurar compras".
  bool get consumivel => !_unicos.contains(this);

  static const _unicos = {removerAnuncios, pacoteBoasVindas, pacoteInicial};

  /// Os produtos à venda nesta versão.
  static List<Produto> get vitrine => [
    for (final p in values)
      if (p.aVenda) p,
  ];

  static Produto? porId(String id) {
    for (final p in values) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// O ID cadastrado na loja. A App Store não aceita o mesmo ID em dois apps
  /// da mesma equipe, e o CapiBlocks já usa os nomes simples; lá os produtos
  /// levam [prefixoAppStore].
  String idNaLoja({required bool appStore}) =>
      appStore ? '$prefixoAppStore$id' : id;

  /// O [id] do jogo a partir do ID que a loja devolve.
  static String idDoJogo(String idNaLoja) =>
      idNaLoja.startsWith(prefixoAppStore)
      ? idNaLoja.substring(prefixoAppStore.length)
      : idNaLoja;
}

const prefixoAppStore = 'capimatch_';

/// Até quando o Pacote Inicial (fora de venda) era oferecido.
const ofertaPacoteInicial = Duration(days: 3);

/// A partir de quando os pacotes de estrelas (fora de venda) apareciam.
const inicioPacotesDeEstrelas = Duration(days: 7);

const chapeuDoPacoteInicial = 'fundador';

/// Quanto vem no pacote de boas-vindas.
const ferramentasBoasVindas = 3, jogadasBoasVindas = 3;

/// Ferramentas de cada tipo no Kit.
const ferramentasDoKit = 3;

/// Centavos em reais, como na tabela (`R$ 15,60`).
String reais(int centavos) =>
    'R\$ ${centavos ~/ 100},${(centavos % 100).toString().padLeft(2, '0')}';

/// Quanto o pacote de boas-vindas custaria comprado avulso, pelos preços do
/// próprio catálogo: o Kit (as mesmas 3 ferramentas de cada) mais 3 × +5
/// jogadas. Nada digitado: muda sozinho se um preço mudar.
abstract final class AncoraBoasVindas {
  static int get centavos {
    assert(ferramentasBoasVindas == ferramentasDoKit);
    return Produto.kitFerramentas.centavos +
        jogadasBoasVindas * Produto.jogadas5.centavos;
  }

  /// Desconto em %, arredondado.
  static int get desconto =>
      ((1 - Produto.pacoteBoasVindas.centavos / centavos) * 100).round();

  static String get texto => reais(centavos);

  /// Só vale mostrar a âncora se a loja cobra os preços do catálogo (outra
  /// moeda ou outro preço deixariam a conta falsa).
  static bool valeCom(String Function(Produto) preco) => [
    Produto.pacoteBoasVindas,
    Produto.kitFerramentas,
    Produto.jogadas5,
  ].every((p) => _limpa(preco(p)) == _limpa(p.precoBase));

  static String _limpa(String s) => s.replaceAll(RegExp(r'\s'), '');
}

abstract final class Entrega {
  static const estrelasDoPacoteInicial = 300;

  /// Dá o que [produto] promete. Uma compra única entrega o conteúdo só na
  /// primeira vez; um consumível, uma vez por compra da loja ([compraId]),
  /// mesmo que a loja a reenvie.
  static Future<void> aplicar(
    Carteira c,
    Produto produto, {
    String? compraId,
    DateTime? agora,
  }) async {
    if (produto.consumivel) {
      if (compraId != null && c.compraEntregue(compraId)) return;
      if (produto.estrelas > 0) {
        await c.somaEstrelas(produto.estrelas);
      } else {
        switch (produto) {
          case Produto.jogadas5:
            await c.somaContinuacoes(1);
          case Produto.martelos3:
            await c.somaFerramenta(FerramentaLoja.martelo, 3);
          case Produto.continuacoes5:
            await c.somaContinuacoes(5);
          case Produto.miniKit:
            for (final f in FerramentaLoja.values) {
              await c.somaFerramenta(f, 1);
            }
          case Produto.kitFerramentas:
            for (final f in FerramentaLoja.values) {
              await c.somaFerramenta(f, ferramentasDoKit);
            }
          case Produto.passeCapi:
            await c.ativaPassePremium(
              PasseDoCapi.temporada(agora ?? DateTime.now()),
            );
          default:
            break;
        }
      }
      if (compraId != null) await c.marcaCompraEntregue(compraId);
      return;
    }
    final primeiraVez = !c.possui(produto.id);
    switch (produto) {
      case Produto.pacoteBoasVindas:
        if (primeiraVez) {
          for (final f in FerramentaLoja.values) {
            await c.somaFerramenta(f, ferramentasBoasVindas);
          }
          await c.somaContinuacoes(jogadasBoasVindas);
        }
      case Produto.pacoteInicial:
        await c.removeAnuncios();
        await c.ganhaChapeu(chapeuDoPacoteInicial, vestir: true);
        if (primeiraVez) await c.somaEstrelas(estrelasDoPacoteInicial);
      default:
        await c.removeAnuncios();
    }
    await c.marcaPossui(produto.id);
  }

  /// O Pacote Inicial (fora de venda) só aparecia nos primeiros dias.
  static bool mostraPacoteInicial(Carteira c, DateTime agora) {
    final inicio = c.primeiraAbertura;
    return Produto.pacoteInicial.aVenda &&
        inicio != null &&
        !c.semAnuncios &&
        !c.possui(Produto.pacoteInicial.id) &&
        agora.difference(inicio) < ofertaPacoteInicial;
  }

  /// Pacotes de estrelas (fora de venda): nunca na primeira semana.
  static bool mostraPacotesDeEstrelas(Carteira c, DateTime agora) {
    final inicio = c.primeiraAbertura;
    return Produto.estrelas150.aVenda &&
        inicio != null &&
        agora.difference(inicio) >= inicioPacotesDeEstrelas;
  }
}

/// O que as estrelas compram, com preço fixo. Nada é sorteado. Desligado
/// nesta versão (`Recursos.compraComEstrelas`): as estrelas são só a nota da
/// fase.
abstract final class Economia {
  static const precoFerramenta = <FerramentaLoja, int>{
    FerramentaLoja.martelo: 20,
    FerramentaLoja.pa: 20,
    FerramentaLoja.redemoinho: 30,
  };

  /// Chapéus à venda. Os do passe e o do Pacote Inicial não entram aqui.
  static const precoChapeu = <String, int>{
    'touca': 60,
    'party': 80,
    'junino': 120,
    'chef': 150,
  };

  static Future<bool> compraFerramenta(Carteira c, FerramentaLoja f) async {
    if (!await c.gastaEstrelas(precoFerramenta[f]!)) return false;
    await c.somaFerramenta(f, 1);
    return true;
  }

  static Future<bool> compraChapeu(Carteira c, String id) async {
    final preco = precoChapeu[id];
    if (preco == null || c.temChapeu(id)) return false;
    if (!await c.gastaEstrelas(preco)) return false;
    await c.ganhaChapeu(id, vestir: true);
    return true;
  }
}
