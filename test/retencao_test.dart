import 'package:capimatch/analise/analise.dart';
import 'package:capimatch/core/lagoa.dart' hide Entrada;
import 'package:capimatch/core/fases.dart' show Fase;
import 'package:capimatch/game/ganchos.dart';
import 'package:capimatch/game/lagoa_game.dart';
import 'package:capimatch/l10n/idioma.dart';
import 'package:capimatch/lembretes/lembretes.dart';
import 'package:capimatch/lembretes/notificacoes.dart';
import 'package:capimatch/modos/comum.dart' show faseDePontos;
import 'package:capimatch/ofertas/perfil.dart';
import 'package:capimatch/recursos.dart';
import 'package:capimatch/retencao/colheita.dart';
import 'package:capimatch/retencao/premio.dart';
import 'package:capimatch/retencao/retencao.dart';
import 'package:capimatch/retencao/sequencia.dart';
import 'package:capimatch/screens/jogo_screen.dart';
import 'package:capimatch/services/ajustes.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:capimatch/shop/carteira.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Retenção com relógio controlado. [liberada] é a fase liberada no mapa.
({
  Retencao r,
  Carteira c,
  AnaliseMemoria a,
  PreferenciasEmMemoria p,
  void Function(DateTime) acerta,
})
_monta({int liberada = 20, DateTime? inicio}) {
  final p = PreferenciasEmMemoria()..setInt('liberada', liberada);
  final c = Carteira(Progresso(p), p);
  final a = AnaliseMemoria();
  var agora = inicio ?? DateTime(2026, 12, 21, 10); // segunda-feira
  final r = Retencao(p, carteira: c, analise: a, relogio: () => agora);
  return (r: r, c: c, a: a, p: p, acerta: (d) => agora = d);
}

/// Frutas de uma partida: [n] da cor [cor], nenhuma das outras.
List<int> _frutas(int cor, int n) => [
  for (var i = 0; i < Lagoa.tipos; i++) i == cor ? n : 0,
];

void main() {
  setUp(() => idiomaAtual = 'pt');

  group('sequência de dias (pura)', () {
    test('conta dias seguidos e não conta duas vezes no mesmo dia', () {
      final s = Sequencia();
      expect(s.atual(10), 0);
      expect(s.vence(10), 1);
      expect(s.vence(10), isNull);
      expect(s.atual(10), 1);
      expect(s.atual(11), 1, reason: 'o dia seguinte ainda segura');
      expect(s.diaDeHoje(11), 2);
      expect(s.vence(11), 2);
      expect(s.vence(12), 3);
    });

    test('faltou um dia: volta a zero, sem perdão', () {
      final s = Sequencia()
        ..vence(10)
        ..vence(11);
      expect(s.atual(13), 0);
      expect(s.perdida(13), 2);
      expect(s.zeraSePerdeu(13), 2);
      expect(s.dias, 0);
      expect(s.vence(13), 1);
    });

    test('relógio que volta para trás não conta', () {
      final s = Sequencia()..vence(10);
      expect(s.vence(9), isNull);
      expect(s.atual(9), 1);
    });

    test('ciclo de 7 prêmios, recomeça no dia 8', () {
      expect(Sequencia.premio(1), Premio.nada);
      expect(Sequencia.premio(2), const Premio(pa: 1));
      expect(Sequencia.premio(3), Premio.nada);
      expect(Sequencia.premio(4), const Premio(martelo: 1));
      expect(Sequencia.premio(5), Premio.nada);
      expect(Sequencia.premio(6), const Premio(redemoinho: 1));
      expect(Sequencia.premio(7), const Premio(martelo: 1, jogadas: 1));
      // O painel promete o prêmio de amanhã num dia sem prêmio.
      for (var d = 1; d <= 14; d++) {
        if (Sequencia.premio(d).vazio) {
          expect(Sequencia.premio(d + 1).vazio, isFalse, reason: 'dia $d');
        }
      }
      for (var d = 1; d <= 7; d++) {
        expect(Sequencia.premio(d + 7), Sequencia.premio(d));
        expect(Sequencia.premio(d + 14), Sequencia.premio(d));
      }
      expect(Sequencia.noCiclo(8), 1);
      expect(Sequencia.noCiclo(14), 7);
    });
  });

  group('colheita (pura)', () {
    test('semana ISO, inclusive nas viradas de ano', () {
      expect(Colheita.iso(DateTime(2026, 12, 21)), (2026, 52));
      expect(Colheita.iso(DateTime(2026, 12, 27, 23, 59)), (2026, 52));
      expect(Colheita.iso(DateTime(2026, 12, 28)), (2026, 53));
      expect(Colheita.iso(DateTime(2027, 1, 3)), (2026, 53));
      expect(Colheita.iso(DateTime(2027, 1, 4)), (2027, 1));
      expect(Colheita.iso(DateTime(2021, 1, 3)), (2020, 53));
      expect(Colheita.iso(DateTime(2019, 12, 30)), (2020, 1));
    });

    test('fruta da semana: determinística e nunca repete na seguinte', () {
      expect(
        Colheita.fruta(Colheita.semana(DateTime(2026, 12, 21))),
        Colheita.fruta(Colheita.semana(DateTime(2026, 12, 27, 22))),
      );
      expect(Colheita.fruta(202652), (2026 * 53 + 52) % Lagoa.tipos);
      var d = DateTime(2024, 1, 1);
      var antes = Colheita.fruta(Colheita.semana(d));
      final vistas = <int>{antes};
      for (var i = 0; i < 260; i++) {
        d = DateTime(d.year, d.month, d.day + 7);
        final f = Colheita.fruta(Colheita.semana(d));
        expect(f, isNot(antes), reason: 'semana de $d');
        expect(f, inInclusiveRange(0, Lagoa.tipos - 1));
        vistas.add(f);
        antes = f;
      }
      expect(vistas.length, Lagoa.tipos, reason: 'todas as frutas aparecem');
    });

    test('a semana acaba na segunda seguinte, 00:00', () {
      expect(Colheita.fim(DateTime(2026, 12, 21, 10)), DateTime(2026, 12, 28));
      expect(
        Colheita.fim(DateTime(2026, 12, 27, 23, 59)),
        DateTime(2026, 12, 28),
      );
    });

    test('degraus: alcança, resgata uma vez e soma o pendente', () {
      final c = EstadoColheita(semana: 202652);
      expect(c.proximo, 0);
      expect(c.soma(149), isEmpty);
      expect(c.soma(1), [0]);
      expect(c.resgata(1), Premio.nada, reason: 'degrau 2 ainda não');
      expect(c.soma(700), [1, 2]);
      expect(c.proximo, isNull);
      expect(c.resgata(0), const Premio(martelo: 1));
      expect(c.resgata(0), Premio.nada, reason: 'só uma vez');
      expect(c.pendente, const Premio(pa: 1, redemoinho: 1, jogadas: 1));
      final pendente = c.pendente;
      expect(c.resgataTudo(), pendente);
      expect(c.temResgate, isFalse);
    });

    test('degraus seguem a calibragem documentada', () {
      expect([for (final d in Colheita.degraus) d.meta], [150, 400, 800]);
      expect(Colheita.degraus[2].premio.jogadas, 1);
    });
  });

  group('serviço', () {
    test('vitória fecha o dia, entrega o prêmio e registra', () async {
      final m = _monta();
      final d1 = await m.r.venceu();
      expect(d1!.dia, 1);
      expect(d1.premio, Premio.nada);
      expect(await m.r.venceu(), isNull, reason: 'um dia por dia');
      m.acerta(DateTime(2026, 12, 22, 9));
      expect(m.r.diasSeguidos, 1);
      expect(m.r.venceuHoje, isFalse);
      expect(m.r.diaDeHoje, 2);
      final d2 = await m.r.venceu();
      expect(d2!.dia, 2);
      expect(m.c.ferramenta(FerramentaLoja.pa), 1);
      final eventos = m.a.de(Eventos.sequenciaDia).toList();
      expect(eventos.map((e) => e['dia']), [1, 2]);
      expect(eventos.last['premio'], 'pa1');
    });

    test('sete dias dão o ciclo inteiro, e o oitavo recomeça', () async {
      final m = _monta();
      for (var i = 0; i < 8; i++) {
        m.acerta(DateTime(2026, 12, 21 + i, 20));
        await m.r.venceu();
      }
      expect(m.r.diasSeguidos, 8);
      // Dias 2, 4, 6 e 7: pá, martelo, redemoinho, martelo e +5.
      expect(m.c.ferramenta(FerramentaLoja.martelo), 2);
      expect(m.c.ferramenta(FerramentaLoja.pa), 1);
      expect(m.c.ferramenta(FerramentaLoja.redemoinho), 1);
      expect(m.c.continuacoes, 1);
      expect(m.a.de(Eventos.sequenciaDia).last['premio'], 'nada');
    });

    test('virada de dia à meia-noite e perda registrada', () async {
      final m = _monta(inicio: DateTime(2026, 12, 21, 23, 59));
      await m.r.venceu();
      m.acerta(DateTime(2026, 12, 22, 0, 1));
      expect(m.r.venceuHoje, isFalse);
      expect(await m.r.venceu(), isA<DiaFechado>());
      expect(m.r.diasSeguidos, 2);
      // Pulou o dia 23.
      m.acerta(DateTime(2026, 12, 24, 8));
      expect(m.r.diasSeguidos, 0);
      expect(m.a.de(Eventos.sequenciaPerdida).single['dias'], 2);
      expect(m.r.diasSeguidos, 0);
      expect(m.a.conta(Eventos.sequenciaPerdida), 1, reason: 'uma vez só');
      expect((await m.r.venceu())!.dia, 1);
    });

    test('a sequência sobrevive a reabrir o jogo', () async {
      final m = _monta();
      await m.r.venceu();
      final outra = Retencao(
        m.p,
        carteira: m.c,
        relogio: () => DateTime(2026, 12, 22, 12),
      );
      expect(outra.diasSeguidos, 1);
      expect(outra.diaDeHoje, 2);
    });

    test('lembrete: só o dia seguinte ao último fechado espera', () async {
      final m = _monta();
      expect(m.r.sequenciaEsperando(DateTime(2026, 12, 22, 19)), 0);
      await m.r.venceu();
      expect(m.r.sequenciaEsperando(DateTime(2026, 12, 22, 19)), 1);
      expect(m.r.sequenciaEsperando(DateTime(2026, 12, 23, 19)), 0);
    });

    test('painel uma vez por dia, a partir do segundo dia', () {
      final m = _monta();
      expect(m.r.mostraPainelHoje(), isFalse, reason: 'primeiro acesso');
      m.acerta(DateTime(2026, 12, 21, 18));
      expect(m.r.mostraPainelHoje(), isFalse);
      m.acerta(DateTime(2026, 12, 22, 8));
      expect(m.r.mostraPainelHoje(), isTrue);
      expect(m.r.mostraPainelHoje(), isFalse);
      m.acerta(DateTime(2026, 12, 23, 8));
      expect(m.r.mostraPainelHoje(), isTrue);
    });

    test('colheita só a partir da fase liberada certa', () async {
      final m = _monta(liberada: Recursos.faseColheita - 1);
      final cor = m.r.colheita.fruta;
      final f = await m.r.fimDePartida(venceu: false, frutas: _frutas(cor, 50));
      expect(f.colhidas, 0);
      expect(m.r.colheita.cesto, 0);
      m.p.setInt('liberada', Recursos.faseColheita);
      final g = await m.r.fimDePartida(venceu: false, frutas: _frutas(cor, 50));
      expect(g.colhidas, 50);
      expect(g.fruta, cor);
      expect(g.dia, isNull, reason: 'derrota não conta para a sequência');
    });

    test('só a fruta da semana vai para o cesto; degraus e resgate', () async {
      final m = _monta();
      final cor = m.r.colheita.fruta;
      final outra = (cor + 1) % Lagoa.tipos;
      var f = await m.r.fimDePartida(venceu: true, frutas: _frutas(outra, 300));
      expect(f.colhidas, 0);
      expect(f.dia!.dia, 1);
      f = await m.r.fimDePartida(venceu: true, frutas: _frutas(cor, 160));
      expect(f.colhidas, 160);
      expect(f.degraus, [0]);
      expect(f.dia, isNull, reason: 'o dia já tinha fechado');
      expect(m.a.de(Eventos.colheitaDegrau).single['degrau'], 1);
      expect(await m.r.resgata(1), Premio.nada);
      expect(await m.r.resgata(0), const Premio(martelo: 1));
      expect(m.c.ferramenta(FerramentaLoja.martelo), 1);
      final ev = m.a.de(Eventos.colheitaResgate).single;
      expect(ev['degrau'], 1);
      expect(ev['automatico'], 0);
    });

    test('virada da semana: entrega o que ficou e zera o cesto', () async {
      final m = _monta();
      final cor = m.r.colheita.fruta;
      await m.r.fimDePartida(venceu: false, frutas: _frutas(cor, 450));
      await m.r.resgata(0);
      expect(m.r.entregaPendente, isNull);
      // Domingo 23:59 ainda é a mesma semana.
      m.acerta(DateTime(2026, 12, 27, 23, 59));
      expect(m.r.colheita.cesto, 450);
      // Segunda 00:00: semana nova.
      m.acerta(DateTime(2026, 12, 28));
      m.r.confere();
      expect(m.r.colheita.cesto, 0);
      expect(m.r.colheita.fruta, isNot(cor));
      final e = m.r.entregaPendente!;
      expect(e.premio, const Premio(pa: 1));
      expect(e.cesto, 450);
      expect(e.fruta, cor);
      await Future<void>.delayed(Duration.zero);
      expect(m.c.ferramenta(FerramentaLoja.pa), 1);
      expect(m.c.ferramenta(FerramentaLoja.redemoinho), 0);
      expect(m.c.ferramenta(FerramentaLoja.martelo), 1, reason: 'resgatado');
      final fim = m.a.de(Eventos.colheitaFim).single;
      expect(fim['frutas'], 450);
      expect(fim['degraus'], 2);
      final auto = m.a.de(Eventos.colheitaResgate).last;
      expect(auto['degrau'], 2);
      expect(auto['automatico'], 1);
      await m.r.marcaEntregaVista();
      expect(m.r.entregaPendente, isNull);
      // A semana vira uma vez só.
      m.r.confere();
      expect(m.a.conta(Eventos.colheitaFim), 1);
    });

    test('semana sem prêmio pendente não gera aviso', () async {
      final m = _monta();
      final cor = m.r.colheita.fruta;
      await m.r.fimDePartida(venceu: false, frutas: _frutas(cor, 20));
      m.acerta(DateTime(2027, 1, 5));
      m.r.confere();
      expect(m.r.entregaPendente, isNull);
      expect(m.a.de(Eventos.colheitaFim).single['frutas'], 20);
    });

    test('frutas da tentativa: depois de continuar, conta só as novas', () {
      final t = FrutasDaTentativa();
      expect(t.novas([3, 0, 5, 0, 1]), [3, 0, 5, 0, 1]);
      expect(t.novas([4, 2, 5, 0, 1]), [1, 2, 0, 0, 0]);
      t.recomeca();
      expect(t.novas([1, 1, 1, 1, 1]), [1, 1, 1, 1, 1]);
    });
  });

  group('lembrete com sequência', () {
    test('o lembrete do dia seguinte fala da sequência', () async {
      final m = _monta();
      for (var i = 0; i < 4; i++) {
        m.acerta(DateTime(2026, 12, 21 + i, 20));
        await m.r.venceu();
      }
      final n = NotificacoesMemoria();
      final perfil = PerfilJogador()..marcaPermissaoPedida();
      final l = Lembretes(
        notificacoes: n,
        ajustes: Ajustes(PreferenciasEmMemoria()),
        perfil: perfil,
        analise: AnaliseMemoria(),
        relogio: () => DateTime(2026, 12, 24, 21),
        sequenciaNoDia: m.r.sequenciaEsperando,
      );
      await l.reagenda();
      expect(n.agendados.first.quando.day, 25);
      expect(
        n.agendados.first.texto,
        'Sua sequência de 4 dias está esperando, Capi!',
      );
      expect(n.agendados.first.chave, 'lembrete_sequencia_0');
      // Os outros dias seguem as mensagens de sempre.
      expect(n.agendados[1].texto, isNot(contains('sequência')));
    });
  });

  group('na partida', () {
    Future<void> joga(
      WidgetTester t, {
      required Progresso p,
      required Ganchos ganchos,
      Fase? modo,
    }) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: JogoScreen(
            numero: modo == null ? 20 : 0,
            progresso: p,
            ganchos: ganchos,
            faseDeModo: modo,
            permiteFerramentas: modo == null,
            aoTerminar: modo == null ? null : (_, _, _) {},
            fimDeDemonstracao: true,
          ),
        ),
      );
      final jogo = t
          .widget<GameWidget<LagoaGame>>(find.byType(GameWidget<LagoaGame>))
          .game!;
      for (var i = 0; i < 50 && !jogo.isLoaded; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await t.pump(const Duration(milliseconds: 16));
      }
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('a campanha conta a vitória e a colheita', (t) async {
      final m = _monta();
      var chamadas = 0;
      await joga(
        t,
        p: m.c.progresso,
        ganchos: Ganchos(
          aoFimDaPartida: ({required venceu, required frutas}) {
            chamadas++;
            return m.r.fimDePartida(venceu: venceu, frutas: frutas);
          },
        ),
      );
      expect(chamadas, 1);
      expect(m.r.venceuHoje, isTrue);
      await t.pumpWidget(const SizedBox());
      await t.pump();
    });

    testWidgets('desafio e duelo (modos) não contam nada', (t) async {
      final m = _monta();
      var chamadas = 0;
      await joga(
        t,
        p: m.c.progresso,
        modo: faseDePontos(1234),
        ganchos: Ganchos(
          aoFimDaPartida: ({required venceu, required frutas}) {
            chamadas++;
            return m.r.fimDePartida(venceu: venceu, frutas: frutas);
          },
        ),
      );
      expect(chamadas, 0);
      expect(m.r.colheita.cesto, 0);
      expect(m.r.venceuHoje, isFalse);
      await t.pumpWidget(const SizedBox());
      await t.pump();
    });
  });
}
