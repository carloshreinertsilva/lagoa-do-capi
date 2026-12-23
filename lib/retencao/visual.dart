import 'package:flutter/material.dart';

import '../core/lagoa.dart' show Ferramenta;
import '../game/cartao_fim.dart' show imagemFerramenta, nomeFerramenta;
import '../l10n/idioma.dart';
import '../screens/jogo/hud_jogo.dart' show imagemFruta, nomesFruta;
import '../ui/ambiente.dart' show Pulsando;
import '../ui/kit.dart';
import '../ui/painel_oferta.dart' show MedalhaJogadas;
import '../ui/palette.dart';
import '../ui/tela_capi.dart' show mostraCartao;
import 'colheita.dart';
import 'premio.dart';
import 'retencao.dart';
import 'sequencia.dart';

/// Cor da chama da sequência.
const corChama = Color(0xFFFF8A3D);

/// Chama da sequência, com contorno.
class Chama extends StatelessWidget {
  const Chama({super.key, this.tamanho = 26, this.acesa = true});
  final double tamanho;
  final bool acesa;

  @override
  Widget build(BuildContext context) => Icon(
    Icons.local_fire_department_rounded,
    color: acesa ? corChama : Cores.suave.withValues(alpha: 0.55),
    size: tamanho,
    shadows: [
      Shadow(
        color: Cores.contorno.withValues(alpha: 0.8),
        offset: Offset(0, tamanho * 0.07),
      ),
    ],
  );
}

/// "1 dia", "4 dias".
String textoDiasSeguidos(int n) =>
    n == 1 ? tr('{n} dia', {'n': n}) : tr('{n} dias', {'n': n});

/// Itens de um prêmio: imagem e quantidade, na ordem martelo, pá,
/// redemoinho, +5 jogadas.
List<(Widget Function(double), int, String)> _itens(Premio p) => [
  if (p.martelo > 0)
    (
      (t) => _imagem(imagemFerramenta(Ferramenta.martelo), t),
      p.martelo,
      nomeFerramenta(Ferramenta.martelo),
    ),
  if (p.pa > 0)
    (
      (t) => _imagem(imagemFerramenta(Ferramenta.pa), t),
      p.pa,
      nomeFerramenta(Ferramenta.pa),
    ),
  if (p.redemoinho > 0)
    (
      (t) => _imagem(imagemFerramenta(Ferramenta.redemoinho), t),
      p.redemoinho,
      nomeFerramenta(Ferramenta.redemoinho),
    ),
  if (p.jogadas > 0)
    ((t) => MedalhaJogadas(tamanho: t), p.jogadas, tr('+5 jogadas')),
];

Widget _imagem(String arquivo, double t) =>
    Image.asset(arquivo, width: t, height: t, excludeFromSemantics: true);

/// O prêmio em palavras, para leitores de tela ("1 × Martelo, 1 × Pá").
String textoPremio(Premio p) => p.vazio
    ? tr('Sem prêmio')
    : [for (final (_, n, nome) in _itens(p)) '$n × $nome'].join(', ');

/// O prêmio em ícones, com "×2" quando há mais de um.
class LinhaPremio extends StatelessWidget {
  const LinhaPremio(this.premio, {super.key, this.tamanho = 34});
  final Premio premio;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Semantics(
    label: textoPremio(premio),
    excludeSemantics: true,
    child: Wrap(
      spacing: 6,
      runSpacing: 4,
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (icone, n, _) in _itens(premio))
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icone(tamanho),
              if (n > 1)
                TextoContorno('×$n', tamanho: tamanho * 0.5, maxLinhas: 1),
            ],
          ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Sequência de dias
// ---------------------------------------------------------------------------

/// O painel "Dias seguidos": os 7 dias do ciclo, o de hoje em destaque e o
/// prêmio de hoje.
Future<void> mostraPainelSequencia(BuildContext context, Retencao r) =>
    mostraCartao<void>(
      context,
      construtor: (c) =>
          PainelSequencia(retencao: r, aoFechar: () => Navigator.of(c).pop()),
    );

class PainelSequencia extends StatelessWidget {
  const PainelSequencia({
    super.key,
    required this.retencao,
    required this.aoFechar,
  });
  final Retencao retencao;
  final VoidCallback aoFechar;

  @override
  Widget build(BuildContext context) {
    final r = retencao;
    final hoje = r.diaDeHoje;
    final venceu = r.venceuHoje;
    final seguidos = r.diasSeguidos;
    final inicio = hoje - Sequencia.noCiclo(hoje) + 1;
    final premioHoje = Sequencia.premio(hoje);
    return CartaoCapi(
      titulo: tr('Dias seguidos'),
      estiloTitulo: EstiloBotao.ouro,
      largura: 360,
      filhos: [
        Semantics(
          label: tr('Sequência: {n}', {'n': textoDiasSeguidos(seguidos)}),
          excludeSemantics: true,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Chama(tamanho: 46, acesa: seguidos > 0),
              const SizedBox(width: 6),
              TextoContorno(
                textoDiasSeguidos(seguidos),
                tamanho: 32,
                cor: seguidos > 0 ? Cores.ouro : Colors.white,
                maxLinhas: 1,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 0; i < Sequencia.ciclo; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _DiaDoCiclo(
                    dia: inicio + i,
                    hoje: inicio + i == hoje,
                    feito: inicio + i < hoje || (inicio + i == hoje && venceu),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          switch ((premioHoje.vazio, venceu)) {
            (true, true) => tr(
              'Sequência garantida! Volte amanhã para o prêmio.',
            ),
            (true, false) => tr('Vença uma fase hoje para manter a sequência'),
            (false, true) => tr(
              'Prêmio de hoje garantido! Volte amanhã para o próximo.',
            ),
            (false, false) => tr('Vença uma fase hoje para ganhar'),
          },
          style: corpo(16).copyWith(fontWeight: FontWeight.w600),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        // Um dia sem prêmio é sempre seguido de um com prêmio.
        if (premioHoje.vazio) ...[
          Text(
            tr('Prêmio de amanhã:'),
            style: corpo(14, Cores.suave),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          LinhaPremio(Sequencia.premio(hoje + 1), tamanho: 36),
        ] else
          LinhaPremio(premioHoje, tamanho: 44),
        const SizedBox(height: 6),
        Text(
          tr('Faltou um dia, a sequência recomeça.'),
          style: corpo(13, Cores.suave),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        BotaoCapi(
          texto: venceu ? tr('Fechar') : tr('Bora jogar!'),
          estilo: venceu ? EstiloBotao.azul : EstiloBotao.verde,
          altura: 52,
          tamanhoTexto: 22,
          aoTocar: aoFechar,
        ),
      ],
    );
  }
}

class _DiaDoCiclo extends StatelessWidget {
  const _DiaDoCiclo({
    required this.dia,
    required this.hoje,
    required this.feito,
  });
  final int dia;
  final bool hoje, feito;

  @override
  Widget build(BuildContext context) {
    final premio = Sequencia.premio(dia);
    final ultimo = Sequencia.noCiclo(dia) == Sequencia.ciclo;
    final Widget icone;
    if (feito) {
      icone = const Icon(
        Icons.check_circle_rounded,
        color: Cores.verde,
        size: 26,
      );
    } else if (premio.vazio) {
      icone = const Icon(Icons.eco_rounded, color: Cores.verde, size: 24);
    } else if (ultimo) {
      icone = const Icon(
        Icons.card_giftcard_rounded,
        color: Cores.ouro,
        size: 26,
      );
    } else {
      icone = _itens(premio).first.$1(26);
    }
    final rotulo = [
      tr('Dia {n}', {'n': dia}),
      if (hoje) tr('hoje'),
      if (feito) tr('feito'),
      textoPremio(premio),
    ].join(', ');
    final caixa = Container(
      height: 74,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: hoje
            ? Cores.ouro.withValues(alpha: 0.28)
            : Cores.contorno.withValues(alpha: 0.35),
        border: Border.all(
          color: hoje ? Cores.ouro : Cores.borda.withValues(alpha: 0.45),
          width: hoje ? 2.5 : 1.5,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              tr('Dia {n}', {'n': dia}),
              style: corpo(11, hoje ? Cores.ouro : Cores.suave),
              maxLines: 1,
            ),
          ),
          icone,
        ],
      ),
    );
    return Semantics(
      label: rotulo,
      excludeSemantics: true,
      child: hoje && !feito ? Pulsando(amplitude: 0.06, child: caixa) : caixa,
    );
  }
}

/// Comemoração curta de um dia fechado (usada fora da partida, como no
/// Desafio do dia).
Future<void> mostraDiaFechado(BuildContext context, DiaFechado d) =>
    mostraCartao<void>(
      context,
      construtor: (c) => CartaoCapi(
        titulo: tr('Dia {n} seguido!', {'n': d.dia}),
        estiloTitulo: EstiloBotao.ouro,
        filhos: [
          const Chama(tamanho: 56),
          const SizedBox(height: 8),
          if (d.premio.vazio)
            Text(
              tr('Volte amanhã: tem prêmio!'),
              style: corpo(16),
              textAlign: TextAlign.center,
            )
          else ...[
            Text(
              tr('Você ganhou:'),
              style: corpo(16),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            LinhaPremio(d.premio, tamanho: 48),
          ],
          const SizedBox(height: 14),
          BotaoCapi(
            texto: tr('Oba!'),
            altura: 50,
            tamanhoTexto: 22,
            aoTocar: () => Navigator.of(c).pop(),
          ),
        ],
      ),
    );

// ---------------------------------------------------------------------------
// Colheita da semana
// ---------------------------------------------------------------------------

/// "3 d 5 h" ou "5 h 12 min" até a semana acabar.
String textoFalta(DateTime agora) {
  final falta = Colheita.fim(agora).difference(agora);
  final d = falta.inDays, h = falta.inHours % 24, m = falta.inMinutes % 60;
  return d > 0
      ? tr('Termina em {d} d {h} h', {'d': d, 'h': h})
      : tr('Termina em {h} h {m} min', {'h': h, 'm': m});
}

Future<void> mostraPainelColheita(BuildContext context, Retencao r) =>
    mostraCartao<void>(
      context,
      construtor: (c) => ListenableBuilder(
        listenable: r,
        builder: (_, _) =>
            PainelColheita(retencao: r, aoFechar: () => Navigator.of(c).pop()),
      ),
    );

class PainelColheita extends StatefulWidget {
  const PainelColheita({
    super.key,
    required this.retencao,
    required this.aoFechar,
  });
  final Retencao retencao;
  final VoidCallback aoFechar;

  @override
  State<PainelColheita> createState() => _PainelColheitaState();
}

class _PainelColheitaState extends State<PainelColheita> {
  bool _resgatando = false;

  Future<void> _resgata(int i) async {
    if (_resgatando) return;
    setState(() => _resgatando = true);
    await widget.retencao.resgata(i);
    if (mounted) setState(() => _resgatando = false);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.retencao;
    final c = r.colheita;
    final nome = tr(nomesFruta[c.fruta]);
    return CartaoCapi(
      titulo: tr('Colheita da semana'),
      estiloTitulo: EstiloBotao.verde,
      largura: 360,
      filhos: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              imagemFruta(c.fruta),
              width: 56,
              height: 56,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextoContorno(
                    tr('{n} no cesto', {'n': c.cesto}),
                    tamanho: 24,
                    cor: Cores.ouro,
                    maxLinhas: 1,
                  ),
                  Text(textoFalta(r.relogio()), style: corpo(14, Cores.suave)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          tr('Junte {fruta} nas fases do mapa para encher o cesto.', {
            'fruta': nome,
          }),
          style: corpo(15),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < Colheita.degraus.length; i++) ...[
          _LinhaDegrau(
            indice: i,
            estado: c,
            aguardando: _resgatando,
            aoResgatar: () => _resgata(i),
          ),
          const SizedBox(height: 8),
        ],
        Text(
          tr('O que ficar no cesto é entregue na virada da semana.'),
          style: corpo(13, Cores.suave),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        BotaoCapi(
          texto: tr('Fechar'),
          estilo: EstiloBotao.azul,
          altura: 50,
          tamanhoTexto: 21,
          aoTocar: widget.aoFechar,
        ),
      ],
    );
  }
}

class _LinhaDegrau extends StatelessWidget {
  const _LinhaDegrau({
    required this.indice,
    required this.estado,
    required this.aguardando,
    required this.aoResgatar,
  });
  final int indice;
  final EstadoColheita estado;
  final bool aguardando;
  final VoidCallback aoResgatar;

  @override
  Widget build(BuildContext context) {
    final d = Colheita.degraus[indice];
    final base = indice == 0 ? 0 : Colheita.degraus[indice - 1].meta;
    final fracao = ((estado.cesto - base) / (d.meta - base)).clamp(0.0, 1.0);
    final Widget direita;
    if (estado.resgatou(indice)) {
      direita = Semantics(
        label: tr('Resgatado'),
        child: const Icon(
          Icons.check_circle_rounded,
          color: Cores.verde,
          size: 34,
        ),
      );
    } else if (estado.atingiu(indice)) {
      direita = Pulsando(
        amplitude: 0.06,
        child: BotaoCapi(
          texto: tr('Resgatar'),
          rotulo: tr('Resgatar: {p}', {'p': textoPremio(d.premio)}),
          estilo: EstiloBotao.ouro,
          largura: 110,
          altura: 42,
          tamanhoTexto: 17,
          aoTocar: aguardando ? null : aoResgatar,
        ),
      );
    } else {
      direita = SizedBox(
        width: 110,
        child: Text(
          '${estado.cesto.clamp(0, d.meta)}/${d.meta}',
          style: corpo(14, Cores.suave),
          textAlign: TextAlign.center,
        ),
      );
    }
    return PainelCapi(
      raio: 16,
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: TextoContorno(
              '${d.meta}',
              tamanho: 20,
              cor: estado.atingiu(indice) ? Cores.ouro : Colors.white,
              maxLinhas: 1,
            ),
          ),
          Expanded(
            child: Column(
              children: [
                LinhaPremio(d.premio, tamanho: 30),
                const SizedBox(height: 4),
                BarrinhaCesto(fracao: fracao),
              ],
            ),
          ),
          const SizedBox(width: 8),
          direita,
        ],
      ),
    );
  }
}

/// Barrinha de progresso do cesto.
class BarrinhaCesto extends StatelessWidget {
  const BarrinhaCesto({super.key, required this.fracao, this.altura = 8});
  final double fracao, altura;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(altura),
    child: SizedBox(
      height: altura,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: Cores.contorno.withValues(alpha: 0.55)),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: fracao.clamp(0.0, 1.0),
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF9BF06A), Cores.verde],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Aviso da virada da semana: os prêmios que ficaram no cesto já foram
/// entregues.
Future<void> mostraEntregaDaSemana(BuildContext context, EntregaDaSemana e) =>
    mostraCartao<void>(
      context,
      construtor: (c) => CartaoCapi(
        titulo: tr('A colheita acabou!'),
        estiloTitulo: EstiloBotao.verde,
        filhos: [
          Image.asset(
            imagemFruta(e.fruta),
            width: 52,
            height: 52,
            excludeFromSemantics: true,
          ),
          const SizedBox(height: 6),
          Text(
            tr(
              'Você juntou {n} {fruta} na semana passada. O que ficou no cesto já está com você:',
              {'n': e.cesto, 'fruta': tr(nomesFruta[e.fruta])},
            ),
            style: corpo(15),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          LinhaPremio(e.premio, tamanho: 44),
          const SizedBox(height: 8),
          Text(
            tr('Uma fruta nova já está valendo nesta semana.'),
            style: corpo(13, Cores.suave),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          BotaoCapi(
            texto: tr('Oba!'),
            altura: 50,
            tamanhoTexto: 22,
            aoTocar: () => Navigator.of(c).pop(),
          ),
        ],
      ),
    );

/// Ao abrir o jogo: a entrega da virada (se houver) e, uma vez por dia, o
/// painel da sequência.
Future<void> mostraAvisosDeAbertura(BuildContext context, Retencao r) async {
  r.confere();
  final entrega = r.entregaPendente;
  if (entrega != null) {
    await r.marcaEntregaVista();
    if (!context.mounted) return;
    await mostraEntregaDaSemana(context, entrega);
  }
  if (!context.mounted) return;
  if (r.mostraPainelHoje()) await mostraPainelSequencia(context, r);
}
