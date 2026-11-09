import 'package:capimatch/services/ajustes.dart';
import 'package:capimatch/services/colecao.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:capimatch/shop/carteira.dart';
import 'package:capimatch/shop/colecao_loja.dart';
import 'package:capimatch/shop/loja_service.dart';
import 'package:capimatch/shop/produtos.dart';
import 'package:flutter_test/flutter_test.dart';

({Carteira c, Progresso progresso, ColecaoLoja colecao}) _monta([
  Map<String, int> salvo = const {},
]) {
  final p = PreferenciasEmMemoria();
  salvo.forEach(p.setInt);
  final progresso = Progresso(p);
  final c = Carteira(progresso, p);
  return (c: c, progresso: progresso, colecao: ColecaoLoja(progresso, p, c));
}

Chapeu _chapeu(String id) => Colecao.chapeus.firstWhere((c) => c.id == id);

void main() {
  test('os IDs são únicos e batem com o cadastro das lojas', () {
    expect(Produto.values.map((p) => p.id).toSet(), {
      'remover_anuncios',
      'pacote_inicial',
      'continuacoes_5',
      'kit_ferramentas',
      'estrelas_150',
      'estrelas_400',
      'estrelas_1000',
      'passe_capi',
    });
    expect(Produto.values.length, 8);
  });

  test('na App Store o ID leva o prefixo, e a volta acha o produto', () {
    for (final p in Produto.values) {
      expect(p.idNaLoja(appStore: false), p.id);
      final naAppStore = p.idNaLoja(appStore: true);
      expect(naAppStore, 'capimatch_${p.id}');
      expect(Produto.porId(Produto.idDoJogo(naAppStore)), p);
      expect(Produto.porId(Produto.idDoJogo(p.id)), p);
    }
  });

  test('só anúncios e Pacote Inicial são compra única', () {
    final unicas = Produto.values.where((p) => !p.consumivel).toList();
    expect(unicas, [Produto.removerAnuncios, Produto.pacoteInicial]);
  });

  group('entrega idempotente', () {
    test('estrelas: uma vez por compra, mesmo reenviada', () async {
      final m = _monta();
      await Entrega.aplicar(m.c, Produto.estrelas400, compraId: 'p1');
      await Entrega.aplicar(m.c, Produto.estrelas400, compraId: 'p1');
      await Entrega.aplicar(m.c, Produto.estrelas400, compraId: 'p2');
      expect(m.c.saldo, 800);
      // Estrelas compradas não contam como ganhas.
      expect(m.progresso.totalEstrelas, 0);
    });

    test('continuações e kit entregam o combinado uma vez', () async {
      final m = _monta();
      await Entrega.aplicar(m.c, Produto.continuacoes5, compraId: 'c');
      await Entrega.aplicar(m.c, Produto.continuacoes5, compraId: 'c');
      expect(m.c.continuacoes, 5);
      await Entrega.aplicar(m.c, Produto.kitFerramentas, compraId: 'k');
      await Entrega.aplicar(m.c, Produto.kitFerramentas, compraId: 'k');
      for (final f in FerramentaLoja.values) {
        expect(m.c.ferramenta(f), 3);
      }
    });

    test('o saldo da ferramenta usa a chave do jogo', () async {
      final m = _monta({'ferramenta_martelo': 2});
      expect(m.c.ferramenta(FerramentaLoja.martelo), 2);
      await m.c.somaFerramenta(FerramentaLoja.martelo, 1);
      expect(m.progresso.ferramentaPorNome('martelo'), 3);
    });

    test('Pacote Inicial: 300 estrelas uma vez e o chapéu no Capi', () async {
      final m = _monta();
      await Entrega.aplicar(m.c, Produto.pacoteInicial, compraId: 'x');
      await Entrega.aplicar(m.c, Produto.pacoteInicial, compraId: 'y');
      expect(m.c.saldo, 300);
      expect(m.c.semAnuncios, isTrue);
      expect(m.colecao.liberado(_chapeu('fundador')), isTrue);
      expect(m.colecao.chapeuUsado?.id, 'fundador');
    });
  });

  group('restauração', () {
    test('devolve compra única sem entregar em dobro', () async {
      final m = _monta();
      final loja = LojaSimulada(m.c);
      await loja.comprar(Produto.pacoteInicial);
      await m.colecao.usa(null);
      await loja.restaurar();
      expect(m.c.saldo, 300);
      expect(m.colecao.chapeuUsado, isNull);
    });

    test('num aparelho novo devolve o que é compra única', () async {
      final novo = _monta();
      await Entrega.aplicar(novo.c, Produto.removerAnuncios, compraId: 'r');
      expect(novo.c.semAnuncios, isTrue);
      expect(novo.c.possui('remover_anuncios'), isTrue);
    });
  });

  group('ofertas no tempo', () {
    final inicio = DateTime(2026, 11, 1, 10);

    test('Pacote Inicial só nos 3 primeiros dias', () async {
      final m = _monta();
      await m.c.registraPrimeiraAbertura(inicio);
      await m.c.registraPrimeiraAbertura(inicio.add(const Duration(days: 9)));
      expect(m.c.primeiraAbertura, inicio);
      expect(Entrega.mostraPacoteInicial(m.c, inicio), isTrue);
      expect(
        Entrega.mostraPacoteInicial(m.c, inicio.add(const Duration(days: 3))),
        isFalse,
      );
      await Entrega.aplicar(m.c, Produto.removerAnuncios);
      expect(Entrega.mostraPacoteInicial(m.c, inicio), isFalse);
    });

    test('pacotes de estrelas só depois da primeira semana', () async {
      final m = _monta();
      await m.c.registraPrimeiraAbertura(inicio);
      expect(
        Entrega.mostraPacotesDeEstrelas(
          m.c,
          inicio.add(const Duration(days: 6, hours: 23)),
        ),
        isFalse,
      );
      expect(
        Entrega.mostraPacotesDeEstrelas(
          m.c,
          inicio.add(const Duration(days: 7)),
        ),
        isTrue,
      );
    });
  });

  group('economia', () {
    test('todo chapéu à venda existe e não é do passe', () {
      for (final id in Economia.precoChapeu.keys) {
        expect(_chapeu(id).asset, isNotEmpty);
        expect(id, isNot(chapeuDoPacoteInicial));
        expect({'pirate', 'wizard', 'vip'}, isNot(contains(id)));
      }
    });

    test('gastar desconta o saldo, mas não os marcos', () async {
      final m = _monta({'estrelas_bonus': 100});
      expect(await Economia.compraFerramenta(m.c, FerramentaLoja.pa), isTrue);
      expect(m.c.saldo, 80);
      expect(m.c.ferramenta(FerramentaLoja.pa), 1);
      expect(m.progresso.totalEstrelas, 100);
      expect(await Economia.compraChapeu(m.c, 'party'), isTrue);
      expect(m.c.saldo, 0);
      expect(m.colecao.chapeuUsado?.id, 'party');
    });

    test('não gasta sem saldo nem compra chapéu duas vezes', () async {
      final m = _monta({'estrelas_bonus': 90});
      expect(await Economia.compraChapeu(m.c, 'chef'), isFalse);
      expect(m.c.saldo, 90);
      expect(await Economia.compraChapeu(m.c, 'party'), isTrue);
      expect(await Economia.compraChapeu(m.c, 'party'), isFalse);
      expect(m.c.saldo, 10);
    });
  });

  test('a loja simulada entrega na hora; sem loja, nada', () async {
    final m = _monta();
    final loja = LojaSimulada(m.c);
    expect(loja.disponivel, isTrue);
    expect(await loja.comprar(Produto.estrelas150), ResultadoCompra.ok);
    expect(m.c.saldo, 150);
    final sem = SemLoja(m.c);
    expect(sem.disponivel, isFalse);
    expect(
      await sem.comprar(Produto.estrelas150),
      ResultadoCompra.indisponivel,
    );
  });
}
