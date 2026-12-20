import 'dart:math';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../game/cartao_fim.dart';
import '../l10n/idioma.dart';
import '../screens/jogo_screen.dart';
import '../screens/rotas.dart';
import '../ui/palette.dart';
import 'comum.dart';

/// Um convite de duelo: o tabuleiro (semente) e os pontos a superar.
class DueloConvite {
  const DueloConvite({required this.semente, required this.pontos});

  static const host = 'capimatch.vercel.app';
  static const _maxSemente = 0x7FFFFFFF, _maxPontos = 99999999;

  final int semente, pontos;

  Uri get link => Uri.https(host, '/duelo', {'s': '$semente', 'p': '$pontos'});

  /// O convite de [uri], ou null se o endereço não for um duelo válido. O
  /// link vem de fora: número fora da faixa é tratado como link quebrado.
  static DueloConvite? ler(Uri uri) {
    final caminho = uri.path.endsWith('/')
        ? uri.path.substring(0, uri.path.length - 1)
        : uri.path;
    if (caminho != '/duelo') return null;
    final s = int.tryParse(uri.queryParameters['s'] ?? '');
    final p = int.tryParse(uri.queryParameters['p'] ?? '');
    if (s == null || p == null) return null;
    if (s < 0 || s > _maxSemente || p < 0 || p > _maxPontos) return null;
    return DueloConvite(semente: s, pontos: p);
  }
}

bool _enderecoLido = false;

/// Convites que chegam de fora. No app vêm do App Links / Universal Links, o
/// que inclui o link que abriu o app. Na web, do endereço da página, uma vez
/// por carregamento.
Stream<DueloConvite> convitesDoAparelho() {
  final Stream<Uri> links;
  if (kIsWeb) {
    links = _enderecoLido ? const Stream.empty() : Stream.value(Uri.base);
    _enderecoLido = true;
  } else {
    links = AppLinks().uriLinkStream;
  }
  return links.map(DueloConvite.ler).where((c) => c != null).cast();
}

/// Quem vence: positivo é o jogador, negativo o amigo, zero é empate.
int placarDoDuelo(int meus, int doAmigo) => (meus - doAmigo).sign;

/// Duelo entre amigos por link: sem ranking, sem servidor, sem ferramentas e
/// sem anúncio.
class DueloScreen extends StatefulWidget {
  const DueloScreen({super.key, required this.dados, this.convite});
  final DadosApp dados;
  final DueloConvite? convite;

  @override
  State<DueloScreen> createState() => _DueloScreenState();
}

class _DueloScreenState extends State<DueloScreen> {
  final _chaveBotao = GlobalKey();
  late DueloConvite? _convite = widget.convite;
  int? _semente, _meus;

  Future<void> _joga(int semente) async {
    final nav = Navigator.of(context);
    await nav.push(
      MaterialPageRoute<void>(
        builder: (_) => JogoScreen(
          numero: 0,
          progresso: widget.dados.progresso,
          faseDeModo: faseDePontos(semente),
          titulo: tr('Duelo'),
          permiteFerramentas: false,
          aoTerminar: (_, p, _) {
            setState(() {
              _semente = semente;
              _meus = p;
            });
            nav.pop();
          },
        ),
      ),
    );
  }

  void _novo() {
    setState(() {
      _convite = null;
      _meus = null;
      _semente = null;
    });
    _joga(Random().nextInt(0x7FFFFFFF));
  }

  void _desafia(int pontos) {
    final link = DueloConvite(semente: _semente!, pontos: pontos).link;
    compartilhar(
      context,
      texto: tr(
        'Te desafio no CapiMatch! Fiz {n} pontos neste tabuleiro. Consegue passar? {link}',
        {'n': milhar(pontos), 'link': link},
      ),
      origem: _chaveBotao,
    );
  }

  @override
  Widget build(BuildContext context) {
    final convite = _convite, meus = _meus;
    return TelaDeModo(
      nome: tr('Duelo'),
      filhos: [
        Image.asset(_capi(convite, meus), height: 130),
        const SizedBox(height: 10),
        if (meus != null)
          ..._resultado(meus, convite)
        else if (convite != null)
          ..._desafiado(convite)
        else
          ..._apresentacao(),
        const SizedBox(height: 16),
        Text(
          tr(
            'Duelo entre amigos: sem ranking e sem servidor. Os pontos vão no próprio link.',
          ),
          textAlign: TextAlign.center,
          style: corpo(14, Cores.suave),
        ),
      ],
    );
  }

  String _capi(DueloConvite? convite, int? meus) {
    if (meus == null) return 'assets/capi/feliz.webp';
    final perdeu = convite != null && placarDoDuelo(meus, convite.pontos) < 0;
    return 'assets/capi/${perdeu ? 'triste' : 'comemora'}.webp';
  }

  List<Widget> _apresentacao() => [
    Text(
      tr(
        'Jogue um tabuleiro de {n} jogadas e mande o link para um amigo. Ele joga o mesmo tabuleiro e vocês veem quem fez mais pontos.',
        {'n': jogadasDeModo},
      ),
      textAlign: TextAlign.center,
      style: corpo(17),
    ),
    const SizedBox(height: 10),
    BotaoJogo(texto: tr('Novo duelo'), aoTocar: _novo, principal: true),
  ];

  List<Widget> _desafiado(DueloConvite c) => [
    Text(
      tr('Você foi desafiado!'),
      textAlign: TextAlign.center,
      style: titulo(30, Cores.ouro),
    ),
    const SizedBox(height: 8),
    Text(
      tr('Seu amigo fez {n} pontos neste tabuleiro. Consegue passar?', {
        'n': milhar(c.pontos),
      }),
      textAlign: TextAlign.center,
      style: corpo(18),
    ),
    const SizedBox(height: 10),
    BotaoJogo(
      texto: tr('Aceitar duelo'),
      aoTocar: () => _joga(c.semente),
      principal: true,
    ),
  ];

  List<Widget> _resultado(int meus, DueloConvite? c) {
    final placar = c == null ? null : placarDoDuelo(meus, c.pontos);
    return [
      Semantics(
        liveRegion: true,
        child: Text(
          switch (placar) {
            null => tr('Sua pontuação: {n}', {'n': milhar(meus)}),
            > 0 => tr('Você venceu!'),
            < 0 => tr('Seu amigo venceu!'),
            _ => tr('Empate!'),
          },
          textAlign: TextAlign.center,
          style: titulo(30, Cores.ouro),
        ),
      ),
      if (c != null) ...[
        const SizedBox(height: 8),
        Text(
          tr('Sua pontuação: {n}', {'n': milhar(meus)}),
          textAlign: TextAlign.center,
          style: corpo(20),
        ),
        Text(
          tr('Seu amigo: {n}', {'n': milhar(c.pontos)}),
          textAlign: TextAlign.center,
          style: corpo(20, Cores.suave),
        ),
      ],
      const SizedBox(height: 10),
      KeyedSubtree(
        key: _chaveBotao,
        child: BotaoJogo(
          texto: c == null ? tr('Desafiar amigo') : tr('Desafiar de volta'),
          aoTocar: () => _desafia(meus),
          principal: true,
        ),
      ),
      BotaoJogo(texto: tr('Novo duelo'), aoTocar: _novo),
    ];
  }
}
