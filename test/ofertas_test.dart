import 'package:capimatch/ofertas/motor_ofertas.dart';
import 'package:capimatch/ofertas/perfil.dart';
import 'package:flutter_test/flutter_test.dart';

const _tudo = Disponivel(loja: true, video: true);

/// Perfil com [sessoes] sessões e [vitorias] vitórias, sem oferta no meio.
PerfilJogador _perfil({int vitorias = 0, int sessoes = 1}) {
  final p = PerfilJogador();
  final agora = DateTime(2026, 12, 1, 19);
  for (var i = 0; i < sessoes; i++) {
    p.novaSessao(agora.add(Duration(days: i)));
  }
  for (var i = 0; i < vitorias; i++) {
    p.iniciaFase(i + 1);
    p.terminaFase(venceu: true);
  }
  return p;
}

Oferta? _derrota(
  PerfilJogador p, {
  int fase = 12,
  bool jaOfereceu = false,
  Disponivel d = _tudo,
}) => MotorOfertas.derrota(
  p,
  fase: fase,
  jaOfereceuNaTentativa: jaOfereceu,
  d: d,
);

void main() {
  group('derrota', () {
    test('nada antes da fase 5', () {
      final p = _perfil();
      expect(_derrota(p, fase: 4), isNull);
      expect(_derrota(p, fase: 5), isNotNull);
    });

    test('uma vez por tentativa', () {
      expect(_derrota(_perfil(), jaOfereceu: true), isNull);
    });

    test('compra primeiro, vídeo como segunda opção', () {
      expect(
        _derrota(_perfil()),
        const Oferta('derrota', Opcao.comprarJogadas, Opcao.videoJogadas),
      );
    });

    test('quem tem jogadas guardadas vê o uso delas primeiro', () {
      final p = _perfil()
        ..video(completo: true)
        ..video(completo: true);
      expect(
        _derrota(p, d: const Disponivel(loja: true, video: true, guardadas: 2)),
        const Oferta('derrota', Opcao.usarGuardada, Opcao.videoJogadas),
      );
    });

    test('a compra é sempre a principal, mesmo para quem só vê vídeo', () {
      final p = _perfil()
        ..video(completo: true)
        ..video(completo: true);
      for (var i = 0; i < 5; i++) {
        p
          ..ofertaExibida()
          ..ofertaRecusada()
          ..iniciaFase(12)
          ..terminaFase(venceu: false);
      }
      expect(
        _derrota(p),
        const Oferta('derrota', Opcao.comprarJogadas, Opcao.videoJogadas),
      );
    });

    test('o limite de vídeos é por dia e por tipo, e fica salvo', () {
      final hoje = DateTime(2026, 12, 22, 10);
      var p = _perfil()
        ..contaVideoPremiado(hoje, ferramenta: false)
        ..contaVideoPremiado(hoje, ferramenta: false)
        ..contaVideoPremiado(hoje, ferramenta: true);
      p = PerfilJogador.deJson(p.paraJson());
      expect(p.videosDeJogadasHoje(hoje), 2);
      expect(p.videosDeFerramentaHoje(hoje), 1);
      final amanha = DateTime(2026, 12, 23, 0, 1);
      expect(p.videosDeJogadasHoje(amanha), 0);
      p.contaVideoPremiado(amanha, ferramenta: true);
      expect(p.videosDeJogadasHoje(amanha), 0);
      expect(p.videosDeFerramentaHoje(amanha), 1);
    });

    test('sem loja e sem vídeo, não há oferta; só um, só ele', () {
      expect(_derrota(_perfil(), d: const Disponivel()), isNull);
      expect(
        _derrota(_perfil(), d: const Disponivel(video: true)),
        const Oferta('derrota', Opcao.videoJogadas),
      );
    });

    test('nunca duas ofertas seguidas sem partida entre elas', () {
      final p = _perfil()..ofertaExibida();
      expect(_derrota(p), isNull);
      expect(
        MotorOfertas.aposVitoria(
          p,
          agora: DateTime(2026, 12, 5),
          lojaDisponivel: true,
          jaTemBoasVindas: false,
          lembreteDisponivel: true,
        ),
        AposVitoria.nada,
      );
      p
        ..iniciaFase(12)
        ..terminaFase(venceu: false);
      expect(_derrota(p), isNotNull);
    });
  });

  group('pré-fase', () {
    test('só nas fases difíceis e sem estoque cheio', () {
      final p = _perfil();
      Oferta? pre({bool dificil = true, int martelos = 0}) =>
          MotorOfertas.preFase(
            p,
            fase: 17,
            dificil: dificil,
            d: Disponivel(
              loja: true,
              videoFerramenta: true,
              martelos: martelos,
            ),
          );
      expect(pre(dificil: false), isNull);
      expect(pre(martelos: 3), isNull);
      expect(
        pre(),
        const Oferta('pre_fase', Opcao.comprarMartelos, Opcao.videoMartelo),
      );
    });
  });

  group('depois da vitória', () {
    final agora = DateTime(2026, 12, 10, 20);
    AposVitoria apos(
      PerfilJogador p, {
      bool loja = true,
      bool temPacote = false,
      bool lembrete = true,
      DateTime? quando,
    }) => MotorOfertas.aposVitoria(
      p,
      agora: quando ?? agora,
      lojaDisponivel: loja,
      jaTemBoasVindas: temPacote,
      lembreteDisponivel: lembrete,
    );

    test('boas-vindas uma vez, a partir da 8ª vitória', () {
      expect(apos(_perfil(vitorias: 7)), isNot(AposVitoria.boasVindas));
      final p = _perfil(vitorias: 8);
      expect(apos(p), AposVitoria.boasVindas);
      expect(apos(p, temPacote: true), isNot(AposVitoria.boasVindas));
      p.marcaBoasVindas();
      expect(apos(p), isNot(AposVitoria.boasVindas));
    });

    test('lembrete pedido depois de vitória a partir da 3ª sessão', () {
      expect(apos(_perfil(vitorias: 1, sessoes: 2)), AposVitoria.nada);
      final p = _perfil(vitorias: 1, sessoes: 3);
      expect(apos(p), AposVitoria.pedirLembrete);
      expect(apos(p, lembrete: false), AposVitoria.nada);
      p.marcaPermissaoPedida();
      expect(apos(p), AposVitoria.nada);
    });

    test('outros jogos do Capi no máximo a cada 3 dias', () {
      final p = _perfil(vitorias: 3)..marcaPermissaoPedida();
      expect(apos(p), AposVitoria.maisJogos);
      p.marcaPromo(agora);
      expect(
        apos(p, quando: agora.add(const Duration(days: 2))),
        AposVitoria.nada,
      );
      expect(
        apos(p, quando: agora.add(const Duration(days: 3))),
        AposVitoria.maisJogos,
      );
    });
  });

  group('perfil', () {
    test('conta tentativas, derrotas seguidas e desistências', () {
      final p = PerfilJogador();
      expect(p.iniciaFase(9), 1);
      p.terminaFase(venceu: false);
      expect(p.iniciaFase(9), 2);
      p.desistiu();
      expect(p.iniciaFase(9), 3);
      p.terminaFase(venceu: false);
      expect(p.derrotasSeguidas, 2);
      expect(p.desistencias, 1);
      p.iniciaFase(9);
      p.terminaFase(venceu: true);
      expect(p.derrotasSeguidas, 0);
      expect(p.iniciaFase(10), 1);
    });

    test('compras somam o valor e o perfil vai e volta do JSON', () {
      var mudou = 0;
      final p = PerfilJogador()..aoMudar = () => mudou++;
      p
        ..novaSessao(DateTime(2026, 12, 1, 21))
        ..novaSessao(DateTime(2026, 12, 2, 21))
        ..comprou(190)
        ..comprou(490)
        ..video(completo: false)
        ..marcaBoasVindas();
      expect(mudou, greaterThan(0));
      expect(p.centavosGastos, 680);
      expect(p.horaPreferida, 21);
      final q = PerfilJogador.deJson(p.paraJson());
      expect(q.compras, 2);
      expect(q.centavosGastos, 680);
      expect(q.sessoes, 2);
      expect(q.videosIncompletos, 1);
      expect(q.boasVindasOferecida, isTrue);
      expect(q.horaPreferida, 21);
    });

    test('JSON estragado não derruba o jogo', () {
      final q = PerfilJogador.deJson({'compras': 'x', 'horas': 3});
      expect(q.compras, 0);
    });
  });

  group('faltou pouco', () {
    test('até 3 unidades ou até 20% da meta', () {
      expect(MotorOfertas.faltouPouco(faltou: 1, meta: 5), isTrue);
      expect(MotorOfertas.faltouPouco(faltou: 3, meta: 40), isTrue);
      expect(MotorOfertas.faltouPouco(faltou: 4, meta: 20), isTrue);
      expect(MotorOfertas.faltouPouco(faltou: 5, meta: 20), isFalse);
      expect(MotorOfertas.faltouPouco(faltou: 14, meta: 30), isFalse);
      expect(MotorOfertas.faltouPouco(faltou: 900, meta: 6000), isTrue);
      expect(MotorOfertas.faltouPouco(faltou: 2000, meta: 6000), isFalse);
      expect(MotorOfertas.faltouPouco(faltou: 0, meta: 10), isFalse);
    });
  });

  group('um aviso só depois da vitória', () {
    AposVitoria apos(
      PerfilJogador p, {
      bool lembrete = true,
      bool intersticial = true,
      DateTime? agora,
    }) => MotorOfertas.aposVitoria(
      p,
      agora: agora ?? DateTime(2026, 12, 5),
      lojaDisponivel: true,
      jaTemBoasVindas: false,
      lembreteDisponivel: lembrete,
      intersticial: intersticial,
    );

    test('ordem: boas-vindas, lembrete, outros jogos, intersticial', () {
      final p = _perfil(vitorias: 8, sessoes: 3);
      expect(apos(p), AposVitoria.boasVindas);
      p.marcaBoasVindas();
      expect(apos(p), AposVitoria.pedirLembrete);
      p.marcaPermissaoPedida();
      expect(apos(p), AposVitoria.maisJogos);
      p.marcaPromo(DateTime(2026, 12, 5));
      expect(apos(p), AposVitoria.intersticial);
      expect(apos(p, intersticial: false), AposVitoria.nada);
    });

    test('o intersticial só entra se a AdPolicy deixar', () {
      final p = _perfil();
      expect(apos(p, intersticial: false), AposVitoria.nada);
      expect(apos(p), AposVitoria.intersticial);
    });
  });
}
