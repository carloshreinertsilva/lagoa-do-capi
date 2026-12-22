import 'dart:math';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../l10n/idioma.dart';
import '../screens/jogo_screen.dart';
import '../screens/rotas.dart';
import '../ui/kit.dart';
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
    final venceu =
        meus != null &&
        convite != null &&
        placarDoDuelo(meus, convite.pontos) > 0;
    return TelaDeModo(
      nome: tr('Duelo'),
      sobre: venceu ? const Confete() : null,
      filhos: [
        CapiDoModo(asset: _capi(convite, meus)),
        const SizedBox(height: 6),
        if (meus != null)
          _resultado(meus, convite)
        else if (convite != null)
          _desafiado(convite)
        else
          _apresentacao(),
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
    if (meus == null) return _capiFeliz;
    final perdeu = convite != null && placarDoDuelo(meus, convite.pontos) < 0;
    return perdeu ? _capiTriste : _capiComemora;
  }

  Widget _apresentacao() => Center(
    child: CartaoCapi(
      largura: 420,
      filhos: [
        const _Versus(),
        const SizedBox(height: 10),
        Text(
          tr(
            'Jogue um tabuleiro de {n} jogadas e mande o link para um amigo. Ele joga o mesmo tabuleiro e vocês veem quem fez mais pontos.',
            {'n': jogadasDeModo},
          ),
          textAlign: TextAlign.center,
          style: corpo(16),
        ),
        const SizedBox(height: 6),
        BotaoDeModo(
          texto: tr('Novo duelo'),
          aoTocar: _novo,
          principal: true,
          pulsar: true,
        ),
      ],
    ),
  );

  Widget _desafiado(DueloConvite c) => Center(
    child: CartaoCapi(
      titulo: tr('Você foi desafiado!'),
      estiloTitulo: EstiloBotao.ouro,
      largura: 420,
      filhos: [
        Text(
          tr('Seu amigo fez {n} pontos neste tabuleiro. Consegue passar?', {
            'n': milhar(c.pontos),
          }),
          textAlign: TextAlign.center,
          style: corpo(17),
        ),
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.flag_rounded, color: Cores.vermelho, size: 30),
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: TextoContorno(
                    milhar(c.pontos),
                    tamanho: 44,
                    cor: Cores.ouro,
                    maxLinhas: 1,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        BotaoDeModo(
          texto: tr('Aceitar duelo'),
          aoTocar: () => _joga(c.semente),
          principal: true,
          pulsar: true,
        ),
      ],
    ),
  );

  Widget _resultado(int meus, DueloConvite? c) {
    final placar = c == null ? null : placarDoDuelo(meus, c.pontos);
    final manchete = switch (placar) {
      null => tr('Sua pontuação: {n}', {'n': milhar(meus)}),
      > 0 => tr('Você venceu!'),
      < 0 => tr('Seu amigo venceu!'),
      _ => tr('Empate!'),
    };
    return Center(
      child: CartaoCapi(
        titulo: placar == null ? tr('Duelo') : manchete,
        estiloTitulo: switch (placar) {
          null => EstiloBotao.azul,
          > 0 => EstiloBotao.verde,
          < 0 => EstiloBotao.vermelho,
          _ => EstiloBotao.ouro,
        },
        largura: 420,
        filhos: [
          if (c == null)
            Semantics(
              container: true,
              liveRegion: true,
              label: manchete,
              excludeSemantics: true,
              child: Column(
                children: [
                  Text(tr('Pontos'), style: corpo(15, Cores.suave)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: TextoContorno(
                      milhar(meus),
                      tamanho: 56,
                      cor: Cores.ouro,
                      maxLinhas: 1,
                    ),
                  ),
                ],
              ),
            )
          else
            Semantics(
              container: true,
              liveRegion: true,
              label:
                  '$manchete ${tr('Sua pontuação: {n}', {'n': milhar(meus)})}. '
                  '${tr('Seu amigo: {n}', {'n': milhar(c.pontos)})}',
              excludeSemantics: true,
              child: _Placar(meus: meus, doAmigo: c.pontos),
            ),
          KeyedSubtree(
            key: _chaveBotao,
            child: BotaoCompartilhar(
              texto: c == null ? tr('Desafiar amigo') : tr('Desafiar de volta'),
              aoTocar: () => _desafia(meus),
            ),
          ),
          BotaoDeModo(texto: tr('Novo duelo'), aoTocar: _novo),
        ],
      ),
    );
  }
}

const _capiFeliz = 'assets/capi/feliz.webp';
const _capiComemora = 'assets/capi/comemora.webp';
const _capiTriste = 'assets/capi/triste.webp';

/// Dois Capis frente a frente.
class _Versus extends StatelessWidget {
  const _Versus();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Image.asset(_capiFeliz, height: 64),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 10),
          child: TextoContorno('VS', tamanho: 34, cor: Cores.ouro),
        ),
        Transform.flip(flipX: true, child: Image.asset(_capiFeliz, height: 64)),
      ],
    ),
  );
}

/// Placar do duelo: você e o amigo lado a lado; quem venceu ganha a coroa.
class _Placar extends StatelessWidget {
  const _Placar({required this.meus, required this.doAmigo});
  final int meus, doAmigo;

  @override
  Widget build(BuildContext context) {
    final p = placarDoDuelo(meus, doAmigo);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: _Lado(nome: tr('Você'), pontos: meus, coroa: p > 0),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(6, 0, 6, 22),
          child: TextoContorno('VS', tamanho: 26, cor: Cores.suave),
        ),
        Expanded(
          child: _Lado(nome: tr('Seu amigo'), pontos: doAmigo, coroa: p < 0),
        ),
      ],
    );
  }
}

class _Lado extends StatelessWidget {
  const _Lado({required this.nome, required this.pontos, required this.coroa});
  final String nome;
  final int pontos;
  final bool coroa;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(6, 6, 6, 10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: coroa
            ? const [Color(0xFFFFE9A0), Cores.ouro]
            : const [Cores.painel2, Cores.painel],
      ),
      border: Border.all(
        color: coroa ? Colors.white : Cores.borda.withValues(alpha: 0.6),
        width: coroa ? 2.5 : 1.5,
      ),
      boxShadow: coroa
          ? [
              BoxShadow(
                color: Cores.ouro.withValues(alpha: 0.6),
                blurRadius: 14,
              ),
            ]
          : null,
    ),
    child: Column(
      children: [
        SizedBox(
          height: 26,
          child: coroa
              ? const Icon(
                  Icons.emoji_events_rounded,
                  color: Colors.white,
                  size: 26,
                )
              : null,
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            nome,
            maxLines: 1,
            style: coroa
                ? corpo(15, Cores.marrom).copyWith(shadows: [])
                : corpo(15, Cores.suave),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: TextoContorno(milhar(pontos), tamanho: 32, maxLinhas: 1),
        ),
      ],
    ),
  );
}
