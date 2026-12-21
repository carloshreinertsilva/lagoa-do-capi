import 'package:flutter/material.dart';

import '../core/fases.dart';
import '../core/missoes.dart' show indiceDia;
import '../core/rng.dart';
import '../l10n/idioma.dart';
import '../retencao/retencao.dart' show DiaFechado;
import '../retencao/visual.dart' show mostraDiaFechado;
import '../screens/jogo_screen.dart';
import '../screens/rotas.dart';
import '../services/progresso.dart';
import '../ui/kit.dart';
import '../ui/palette.dart';
import 'comum.dart';
import 'imagem_resultado.dart';

/// O Desafio do dia: a mesma semente para todo mundo na mesma data.
abstract final class Desafio {
  /// Depende só da data local. Usa [Rng32] para dar o mesmo número no celular
  /// e na web.
  static int semente(DateTime agora) {
    final chave = agora.year * 10000 + agora.month * 100 + agora.day;
    return Rng32.proximo(chave).$2 & 0x7FFFFFFF;
  }

  static Fase fase(DateTime agora) => faseDePontos(semente(agora));

  /// Dia e mês na ordem de quem lê.
  static String dataCurta(DateTime d) {
    String dois(int v) => v.toString().padLeft(2, '0');
    final (a, b) = idiomaAtual == 'en' ? (d.month, d.day) : (d.day, d.month);
    return '${dois(a)}/${dois(b)}/${d.year}';
  }
}

/// Uma tentativa por dia, sem ferramentas, sem continuar e sem anúncio.
class DesafioScreen extends StatefulWidget {
  const DesafioScreen({
    super.key,
    required this.dados,
    this.relogio = DateTime.now,
  });
  final DadosApp dados;
  final DateTime Function() relogio;

  @override
  State<DesafioScreen> createState() => _DesafioScreenState();
}

class _DesafioScreenState extends State<DesafioScreen> {
  final _chaveBotao = GlobalKey();
  bool _gerando = false;

  Progresso get _p => widget.dados.progresso;

  /// A tentativa é gasta antes de a partida abrir: fechar o jogo no meio não
  /// dá outra chance.
  Future<void> _joga() async {
    final agora = widget.relogio();
    final dia = indiceDia(agora);
    if (_p.pontosDesafio(dia) != null) return;
    await _p.registraDesafio(dia, 0);
    if (!mounted) return;
    final nav = Navigator.of(context);
    Future<DiaFechado?>? diaFechado;
    await nav.push(
      MaterialPageRoute<void>(
        builder: (_) => JogoScreen(
          numero: 0,
          progresso: _p,
          faseDeModo: Desafio.fase(agora),
          titulo: tr('Desafio do dia'),
          permiteFerramentas: false,
          avisoAoSair: tr(
            'Se sair agora, sua tentativa de hoje termina com os pontos que você já fez.',
          ),
          aoPontos: (p) => _p.registraDesafio(dia, p),
          aoTerminar: (_, p, _) {
            _p.registraDesafio(dia, p);
            // O Desafio do dia conta para a sequência de dias (só ela).
            diaFechado = widget.dados.retencao?.venceu();
            nav.pop();
          },
        ),
      ),
    );
    final fechado = await diaFechado;
    if (mounted && fechado != null) await mostraDiaFechado(context, fechado);
    if (mounted) setState(() {});
  }

  Future<void> _compartilha(int pontos, DateTime agora) async {
    if (_gerando) return;
    setState(() => _gerando = true);
    final data = Desafio.dataCurta(agora);
    final texto = tr(
      'Desafio do dia no CapiMatch! ({data}): fiz {n} pontos. Jogue o mesmo tabuleiro: {link}',
      {'data': data, 'n': milhar(pontos), 'link': urlDoJogo},
    );
    try {
      final png = await geraImagemDoDesafio(pontos: pontos, data: data);
      if (mounted) {
        await compartilhar(
          context,
          texto: texto,
          imagem: png,
          nomeImagem: 'desafio-capimatch.png',
          origem: _chaveBotao,
        );
      }
    } catch (e) {
      debugPrint('Imagem do desafio: $e');
      if (mounted) {
        await compartilhar(context, texto: texto, origem: _chaveBotao);
      }
    } finally {
      if (mounted) setState(() => _gerando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final agora = widget.relogio();
    final pontos = _p.pontosDesafio(indiceDia(agora));
    final recorde = _p.recordeDesafio;
    return TelaDeModo(
      nome: tr('Desafio do dia'),
      filhos: [
        CapiDoModo(asset: pontos == null ? _capiFeliz : _capiComemora),
        const SizedBox(height: 6),
        if (pontos == null) _convite(agora) else _resultado(pontos, agora),
        if (recorde > 0) ...[
          const SizedBox(height: 14),
          Center(
            child: PainelCapi(
              raio: 20,
              padding: const EdgeInsets.fromLTRB(12, 6, 16, 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.emoji_events_rounded,
                    color: Cores.ouro,
                    size: 24,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      tr('Seu recorde: {n}', {'n': milhar(recorde)}),
                      style: corpo(16),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _convite(DateTime agora) => Center(
    child: CartaoCapi(
      titulo: Desafio.dataCurta(agora),
      estiloTitulo: EstiloBotao.azul,
      largura: 420,
      filhos: [
        Text(
          tr('O mesmo tabuleiro para todo mundo, todos os dias.'),
          textAlign: TextAlign.center,
          style: titulo(22),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final f in const ['acerola', 'caju', 'jabuticaba', 'coco'])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Image.asset(
                  'assets/frutas/$f.webp',
                  width: 34,
                  height: 34,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => const SizedBox(width: 34),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          tr(
            'Você tem {n} jogadas e uma única tentativa. Sem ferramentas e sem continuar.',
            {'n': jogadasDeModo},
          ),
          textAlign: TextAlign.center,
          style: corpo(16),
        ),
        const SizedBox(height: 6),
        BotaoDeModo(
          texto: tr('Começar desafio'),
          aoTocar: _joga,
          principal: true,
          pulsar: true,
        ),
      ],
    ),
  );

  Widget _resultado(int pontos, DateTime agora) => Center(
    child: CartaoCapi(
      titulo: tr('Resultado de hoje'),
      estiloTitulo: EstiloBotao.ouro,
      largura: 420,
      filhos: [
        Text(
          Desafio.dataCurta(agora),
          textAlign: TextAlign.center,
          style: corpo(15, Cores.suave),
        ),
        const SizedBox(height: 4),
        Semantics(
          container: true,
          liveRegion: true,
          label: tr('{n} pontos', {'n': milhar(pontos)}),
          excludeSemantics: true,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const EstrelaCapi(tamanho: 34),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: TextoContorno(
                    milhar(pontos),
                    tamanho: 56,
                    cor: Cores.ouro,
                    maxLinhas: 1,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const EstrelaCapi(tamanho: 34),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          tr('Volte amanhã para um novo desafio!'),
          textAlign: TextAlign.center,
          style: titulo(20),
        ),
        KeyedSubtree(
          key: _chaveBotao,
          child: BotaoCompartilhar(
            texto: tr('Compartilhar resultado'),
            aoTocar: _gerando ? null : () => _compartilha(pontos, agora),
          ),
        ),
      ],
    ),
  );
}

const _capiFeliz = 'assets/capi/feliz.webp';
const _capiComemora = 'assets/capi/comemora.webp';
