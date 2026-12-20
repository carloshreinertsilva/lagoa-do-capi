import 'package:capimatch/analise/analise.dart';
import 'package:capimatch/desempenho/monitor_quadros.dart';
import 'package:capimatch/desempenho/qualidade.dart';
import 'package:capimatch/game/efeitos.dart';
import 'package:capimatch/lembretes/lembrete.dart';
import 'package:capimatch/lembretes/lembretes.dart';
import 'package:capimatch/lembretes/notificacoes.dart';
import 'package:capimatch/ofertas/perfil.dart';
import 'package:capimatch/services/ajustes.dart';
import 'package:capimatch/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('análise', () {
    test('em memória guarda os eventos com os dados', () {
      final a = AnaliseMemoria()
        ..faseFim(
          fase: 12,
          venceu: false,
          jogadasRestantes: 0,
          faltou: 2,
          estrelas: 0,
          continuou: false,
        )
        ..compra(produto: 'jogadas_5', centavos: 190)
        ..ofertaExibida('derrota_compra', 12);
      expect(a.conta(Eventos.faseFim), 1);
      expect(a.de(Eventos.faseFim).single['faltou'], 2);
      expect(a.de(Eventos.compra).single['value'], 1.9);
      expect(a.de(Eventos.compra).single['currency'], 'BRL');
      expect(a.de(Eventos.ofertaExibida).single['fase'], 12);
    });

    test('desligada não guarda nada', () {
      final a = AnaliseMemoria()..defineLigada(false);
      a.sessao(numero: 1, horaDoDia: 9);
      expect(a.eventos, isEmpty);
    });

    test('encaminhada guarda na fila até o destino ficar pronto', () {
      final e = AnaliseEncaminhada()
        ..aberturaApp(primeira: true)
        ..sessao(numero: 1, horaDoDia: 20);
      final destino = AnaliseMemoria();
      e.liga(destino);
      expect(destino.eventos.map((x) => x.nome), [
        Eventos.aberturaApp,
        Eventos.sessao,
      ]);
      e.promoClicada('capiblocks', 'menu');
      expect(destino.conta(Eventos.promoClicada), 1);
      // O interruptor de Ajustes desliga também o destino.
      e.defineLigada(false);
      e.anuncio(tipo: 'videoJogadas', completo: true);
      expect(destino.ligada, isFalse);
      expect(destino.conta(Eventos.anuncio), 0);
    });

    test('com as estatísticas desligadas, a fila nem começa', () {
      final e = AnaliseEncaminhada(ligada: false)..aberturaApp(primeira: true);
      final destino = AnaliseMemoria();
      e.liga(destino);
      expect(destino.eventos, isEmpty);
    });

    test('nomes de evento cabem no Firebase', () {
      for (final n in Eventos.todos) {
        expect(n.length, lessThanOrEqualTo(40));
        expect(RegExp(r'^[a-z][a-z_]*$').hasMatch(n), isTrue, reason: n);
      }
    });
  });

  group('qualidade gráfica', () {
    test('desce depois de janelas ruins seguidas e sobe devagar', () {
      final c = ControladorQualidade();
      expect(c.registra(quadros: 240, lentos: 60), isNull);
      expect(c.registra(quadros: 240, lentos: 60), Qualidade.media);
      expect(c.registra(quadros: 240, lentos: 60), isNull);
      expect(c.registra(quadros: 240, lentos: 60), Qualidade.baixa);
      // Já no mínimo, não desce mais.
      c.registra(quadros: 240, lentos: 200);
      expect(c.registra(quadros: 240, lentos: 200), isNull);
      for (var i = 0; i < c.janelasParaSubir - 1; i++) {
        expect(c.registra(quadros: 240, lentos: 0), isNull);
      }
      expect(c.registra(quadros: 240, lentos: 0), Qualidade.media);
    });

    test('janela média zera a contagem e tela parada não conta', () {
      final c = ControladorQualidade();
      c.registra(quadros: 240, lentos: 60);
      c.registra(quadros: 240, lentos: 12); // 5%: nem boa nem ruim.
      expect(c.registra(quadros: 240, lentos: 60), isNull);
      expect(c.registra(quadros: 10, lentos: 10), isNull);
      expect(c.nivel, Qualidade.alta);
    });

    test('aplicar o nível mexe em partículas, brilhos e sombras', () {
      addTearDown(() {
        MonitorQuadros.aplica(Qualidade.alta);
        Kit.animacoesLigadas = false;
      });
      MonitorQuadros.aplica(Qualidade.baixa);
      expect(NivelEfeitos.particulas, Qualidade.baixa.particulas);
      expect(NivelEfeitos.brilhos, 0);
      expect(Kit.sombrasLigadas, isFalse);
      expect(Kit.animacoesLigadas, isFalse);
      MonitorQuadros.aplica(Qualidade.alta);
      expect(NivelEfeitos.particulas, 1);
      expect(Kit.sombrasLigadas, isTrue);
    });

    test('o nome salvo volta para o nível', () {
      expect(Qualidade.porNome('media'), Qualidade.media);
      expect(Qualidade.porNome('x'), Qualidade.alta);
      expect(Qualidade.porNome(null), Qualidade.alta);
    });
  });

  group('lembrete', () {
    final agora = DateTime(2026, 12, 10, 15);

    test('um por dia, na hora de costume, a partir de amanhã', () {
      final h = Lembrete.horarios(agora, horaPreferida: 21);
      expect(h.length, Lembrete.dias);
      expect(h.first, DateTime(2026, 12, 11, 21));
      for (var i = 1; i < h.length; i++) {
        expect(h[i].difference(h[i - 1]).inHours, inInclusiveRange(23, 25));
      }
    });

    test('hora fora do razoável fica entre 9h e 21h', () {
      expect(Lembrete.horarios(agora, horaPreferida: 2).first.hour, 9);
      expect(Lembrete.horarios(agora, horaPreferida: 23).first.hour, 21);
      expect(Lembrete.horarios(agora).first.hour, Lembrete.horaPadrao);
    });

    test('a mensagem muda todo dia e não repete na semana', () {
      final semana = [
        for (var i = 0; i < 7; i++)
          Lembrete.mensagemDo(DateTime(2026, 12, 1 + i)),
      ];
      expect(semana.toSet().length, 7);
    });

    test(
      'só agenda depois do pedido aceito e respeita o interruptor',
      () async {
        final prefs = PreferenciasEmMemoria();
        final ajustes = Ajustes(prefs);
        final n = NotificacoesMemoria();
        final perfil = PerfilJogador();
        final a = AnaliseMemoria();
        final l = Lembretes(
          notificacoes: n,
          ajustes: ajustes,
          perfil: perfil,
          analise: a,
          relogio: () => agora,
        );
        await l.inicia();
        expect(n.agendados, isEmpty);
        expect(await l.pede(), isTrue);
        expect(n.pedidos, 1);
        expect(n.agendados.length, Lembrete.dias);
        await l.define(false);
        expect(n.agendados, isEmpty);
        expect(ajustes.lembrete, isFalse);
      },
    );

    test('permissão negada desliga o interruptor', () async {
      final ajustes = Ajustes(PreferenciasEmMemoria());
      final n = NotificacoesMemoria(permite: false);
      final l = Lembretes(
        notificacoes: n,
        ajustes: ajustes,
        perfil: PerfilJogador(),
        analise: AnaliseMemoria(),
      );
      expect(await l.pede(), isFalse);
      expect(ajustes.lembrete, isFalse);
      expect(n.agendados, isEmpty);
    });
  });
}
