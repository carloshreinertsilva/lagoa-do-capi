import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:capimatch/core/fases.dart';
import 'package:capimatch/core/lagoa.dart';
import 'package:capimatch/core/missoes.dart';
import 'package:capimatch/core/rng.dart';
import 'package:capimatch/core/robo.dart';
import 'package:capimatch/services/progresso.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Conclui as missões do dia [hoje].
ResumoMissoes completa(EstadoMissoes e, int hoje) {
  e.garanteDia(hoje, 12);
  return e.aplica(
    const EventoJogada(
      vitorias: 9,
      frutas: [999, 999, 999, 999, 999],
      especiais: 99,
      nivelMax: 9,
      pontos: 99999,
      filhotes: 99,
    ),
    hoje,
  );
}

void main() {
  group('sequência de dias', () {
    test('sobe a cada dia completo, uma vez por dia', () {
      final e = EstadoMissoes();
      expect(completa(e, 10).sequencia, 1);
      expect(completa(e, 10).diaCompleto, isFalse);
      expect(e.sequencia, 1);
      expect(completa(e, 11).sequencia, 2);
    });

    test('dia só conta com as 3 missões concluídas', () {
      final e = EstadoMissoes()..garanteDia(10, 12);
      final r = e.aplica(const EventoJogada(vitorias: 9), 10);
      expect(r.novas, 1);
      expect(r.diaCompleto, isFalse);
      expect(e.sequencia, 0);
    });

    test('um dia perdido é perdoado uma vez', () {
      final e = EstadoMissoes();
      completa(e, 10);
      expect(e.sequenciaEm(12), 1, reason: 'o perdão segura a sequência');
      completa(e, 12);
      expect(e.sequencia, 2);
      expect(e.perdoes, 0);
      expect(e.sequenciaEm(14), 0, reason: 'sem perdão, faltar zera');
      completa(e, 14);
      expect(e.sequencia, 1);
      expect(e.perdoes, 1, reason: 'sequência nova, perdão novo');
    });

    test('dois dias perdidos zeram mesmo com perdão', () {
      final e = EstadoMissoes();
      completa(e, 10);
      expect(e.sequenciaEm(13), 0);
      completa(e, 13);
      expect(e.sequencia, 1);
    });

    test('o perdão volta a cada 7 dias', () {
      final e = EstadoMissoes();
      completa(e, 10);
      completa(e, 12);
      expect(e.perdoes, 0);
      for (var d = 13; d < 18; d++) {
        completa(e, d);
      }
      expect(e.sequencia, 7);
      expect(e.perdoes, 1);
    });

    test('marcos dão estrelas fixas', () {
      final e = EstadoMissoes();
      final ganhos = [for (var d = 1; d <= 7; d++) completa(e, d).estrelas];
      expect(ganhos, [2, 2, 7, 2, 2, 2, 12]);
      expect(EstadoMissoes.recompensaMarco(14), 20);
      expect(EstadoMissoes.recompensaMarco(60), 40);
    });
  });

  test('as missões são iguais no mesmo dia e têm tipos distintos', () {
    for (var d = 300; d < 400; d++) {
      final a = EstadoMissoes.sorteia(d, 12);
      final b = EstadoMissoes.sorteia(d, 12);
      expect(a.map((m) => m.paraJson()), b.map((m) => m.paraJson()));
      expect(a.map((m) => m.tipo).toSet().length, EstadoMissoes.qtd);
    }
  });

  test('filhotes só aparecem depois da fase 8', () {
    for (var d = 300; d < 400; d++) {
      expect(
        EstadoMissoes.sorteia(
          d,
          5,
        ).any((m) => m.tipo == TipoMissao.salvarFilhotes),
        isFalse,
      );
    }
  });

  test('salvar e carregar mantém o estado', () {
    final e = EstadoMissoes();
    completa(e, 10);
    final c = EstadoMissoes.deJson(
      jsonDecode(jsonEncode(e.paraJson())) as Map<String, dynamic>,
    );
    expect(c.sequencia, 1);
    expect(c.fechado, isTrue);
    expect(c.concluidas, EstadoMissoes.qtd);
  });

  test('o evento conta o que aconteceu na jogada', () {
    final l = Lagoa.nova(const ConfigLagoa(seed: 42));
    final t = l.trocasValidas().first;
    final r = l.troca(t.a, t.b)!;
    final e = EventoJogada.de(r);
    expect(e.frutas.fold<int>(0, (a, b) => a + b), r.limpas);
    expect(e.pontos, r.ganho);
    expect(e.nivelMax, r.niveis);
  });

  test('o dia do calendário não depende da hora', () {
    expect(
      indiceDia(DateTime(2026, 11, 8, 0, 1)),
      indiceDia(DateTime(2026, 11, 8, 23, 59)),
    );
    expect(
      indiceDia(DateTime(2026, 11, 9)) - indiceDia(DateTime(2026, 11, 8)),
      1,
    );
  });

  test('progresso guarda missões e soma estrelas só após a fase 3', () async {
    SharedPreferences.setMockInitialValues({'liberada': 3});
    var p = await Progresso.carrega();
    final agora = DateTime(2026, 11, 8, 12);
    const tudo = EventoJogada(
      vitorias: 9,
      frutas: [999, 999, 999, 999, 999],
      especiais: 99,
      nivelMax: 9,
      pontos: 99999,
      filhotes: 99,
    );
    expect(p.registra(tudo, agora: agora), isNull);

    SharedPreferences.setMockInitialValues({'liberada': 4});
    p = await Progresso.carrega();
    final r = p.registra(tudo, agora: agora)!;
    expect(r.diaCompleto, isTrue);
    expect(p.totalEstrelas, EstadoMissoes.estrelasPorDia);
    expect(p.missoes(agora: agora).sequencia, 1);

    final recarregado = Progresso(await SharedPreferences.getInstance());
    expect(recarregado.missoes(agora: agora).fechado, isTrue);
    expect(recarregado.totalEstrelas, EstadoMissoes.estrelasPorDia);
  });

  test('as missões do dia cabem em poucas fases', () {
    const dias = 30, fasesPorDia = 4;
    var completos = 0;
    final faltaram = <String, int>{};
    for (var d = 0; d < dias; d++) {
      final e = EstadoMissoes()..garanteDia(300 + d, 12);
      for (var n = 0; n < fasesPorDia && !e.fechado; n++) {
        final f = Fases.numero(9 + n);
        final l = Lagoa.nova(f.config), s = SorteioSeed(d * 11 + n + 1);
        var u = 0;
        while (u < f.jogadas && !f.venceu(l)) {
          final t = melhorJogada(l, s, 3, fase: f)!;
          e.aplica(EventoJogada.de(l.troca(t.a, t.b)!), 300 + d);
          u++;
        }
        if (f.venceu(l)) e.aplica(const EventoJogada(vitorias: 1), 300 + d);
      }
      if (e.fechado) completos++;
      for (final m in e.lista.where((m) => !m.concluida)) {
        final k = '${m.tipo.name}(${m.alvo})';
        faltaram[k] = (faltaram[k] ?? 0) + 1;
      }
    }
    expect(
      completos,
      greaterThanOrEqualTo((dias * 0.8).ceil()),
      reason: 'faltaram: $faltaram',
    );
  });
}
