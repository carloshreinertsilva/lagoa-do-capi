import 'package:capimatch/core/passe.dart';
import 'package:capimatch/services/ajustes.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:capimatch/shop/carteira.dart';
import 'package:capimatch/shop/colecao_loja.dart';
import 'package:capimatch/shop/produtos.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Montado = ({
  Carteira c,
  Progresso progresso,
  ColecaoLoja colecao,
  PreferenciasEmMemoria p,
});

_Montado _monta() {
  final p = PreferenciasEmMemoria();
  final progresso = Progresso(p);
  final c = Carteira(progresso, p);
  return (
    c: c,
    progresso: progresso,
    colecao: ColecaoLoja(progresso, p, c),
    p: p,
  );
}

void main() {
  final dia = DateTime(2026, 11, 8, 12);

  test('temporadas de 30 dias a partir de 01/11/2026', () {
    expect(PasseDoCapi.temporada(DateTime(2026, 11, 1)), 1);
    expect(PasseDoCapi.temporada(DateTime(2026, 11, 30, 23)), 1);
    expect(PasseDoCapi.temporada(DateTime(2026, 12, 1)), 2);
    expect(PasseDoCapi.temporada(DateTime(2026, 12, 31)), 3);
    expect(PasseDoCapi.temporada(DateTime(2026, 10, 1)), 1);
    expect(PasseDoCapi.fim(1), DateTime(2026, 12, 1));
    expect(PasseDoCapi.diasRestantes(DateTime(2026, 11, 30)), 1);
  });

  test('30 níveis, 3 chapéus do catálogo só na premium', () {
    expect(PasseDoCapi.trilha.length, 30);
    var estrelasGratis = 0, estrelasPremium = 0, chapeus = 0;
    for (final n in PasseDoCapi.trilha) {
      expect(n.gratis.chapeu, isNull);
      expect(n.gratis.texto, isNotEmpty);
      expect(n.premium.texto, isNotEmpty);
      if (n.gratis.ferramenta == null) estrelasGratis += n.gratis.quantidade;
      if (n.premium.chapeu != null) {
        chapeus++;
        expect(n.premium.chapeuDoCatalogo, isNotNull);
      } else if (n.premium.ferramenta == null) {
        estrelasPremium += n.premium.quantidade;
      }
    }
    expect(chapeus, 3);
    expect(estrelasGratis, 81);
    expect(estrelasPremium, 141);
  });

  test('pontos vêm só de estrelas ganhas jogando', () async {
    final m = _monta();
    expect(PasseDoCapi.pontos(m.c, dia), 0);
    await m.progresso.venceu(1, 3);
    expect(PasseDoCapi.pontos(m.c, dia), 3);
    await Entrega.aplicar(m.c, Produto.estrelas1000, compraId: 'p');
    expect(PasseDoCapi.pontos(m.c, dia), 3);
  });

  test('o que foi ganho antes da temporada não conta', () async {
    final m = _monta();
    await m.p.setInt('estrelas_bonus', 40);
    expect(PasseDoCapi.pontos(m.c, dia), 0);
    expect(PasseDoCapi.nivel(m.c, dia), 0);
  });

  test('pegar é uma vez só, e a premium exige a compra', () async {
    final m = _monta();
    PasseDoCapi.pontos(m.c, dia);
    await m.p.setInt('estrelas_bonus', 25);
    expect(PasseDoCapi.nivel(m.c, dia), 2);
    expect(PasseDoCapi.podePegar(m.c, dia, 3, trilhaPremium: false), isFalse);
    expect(
      await PasseDoCapi.pegar(m.c, m.colecao, dia, 1, trilhaPremium: true),
      isFalse,
    );
    expect(
      await PasseDoCapi.pegar(m.c, m.colecao, dia, 1, trilhaPremium: false),
      isTrue,
    );
    expect(
      await PasseDoCapi.pegar(m.c, m.colecao, dia, 1, trilhaPremium: false),
      isFalse,
    );
    expect(m.c.estrelasExtras, 3);
  });

  test('comprar no meio libera os níveis já alcançados da temporada', () async {
    final m = _monta();
    PasseDoCapi.pontos(m.c, dia);
    await m.p.setInt('estrelas_bonus', 100);
    await Entrega.aplicar(m.c, Produto.passeCapi, compraId: 'a', agora: dia);
    expect(PasseDoCapi.premium(m.c, dia), isTrue);
    expect(PasseDoCapi.prontas(m.c, dia), 20);
    await PasseDoCapi.pegar(m.c, m.colecao, dia, 10, trilhaPremium: true);
    final pirata = PasseDoCapi.trilha[9].premium.chapeuDoCatalogo!;
    expect(m.colecao.liberado(pirata), isTrue);

    final seguinte = DateTime(2026, 12, 5);
    expect(PasseDoCapi.premium(m.c, seguinte), isFalse);
    expect(PasseDoCapi.temporada(seguinte), 2);
  });

  test('passe reenviado não ativa de novo em outra temporada', () async {
    final m = _monta();
    await Entrega.aplicar(m.c, Produto.passeCapi, compraId: 'a', agora: dia);
    await Entrega.aplicar(
      m.c,
      Produto.passeCapi,
      compraId: 'a',
      agora: DateTime(2026, 12, 5),
    );
    expect(m.c.passePremium(1), isTrue);
    expect(m.c.passePremium(2), isFalse);
  });

  test('chapéu que já é do jogador vira estrelas', () async {
    final m = _monta();
    PasseDoCapi.pontos(m.c, dia);
    await m.p.setInt('estrelas_bonus', 100);
    await m.c.ativaPassePremium(1);
    await m.c.ganhaChapeu('pirate');
    await PasseDoCapi.pegar(m.c, m.colecao, dia, 10, trilhaPremium: true);
    expect(m.c.estrelasExtras, PasseDoCapi.estrelasPorChapeuRepetido);
  });
}
