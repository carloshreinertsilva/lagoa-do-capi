import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../core/fases.dart';
import '../core/missoes.dart';
import '../game/lagoa_game.dart';
import '../l10n/idioma.dart';
import '../services/progresso.dart';
import '../services/sons.dart';
import '../ui/palette.dart';

const _nomesFruta = ['acerolas', 'cajus', 'jabuticabas', 'limões', 'cocos'];
const _arqFruta = ['acerola', 'caju', 'jabuticaba', 'limao', 'coco'];

String objetivo(Fase f) {
  if (f.metaFilhotes != null && f.limparLodo) {
    return tr('Limpe o lodo e leve {n} filhotes até a superfície', {
      'n': f.metaFilhotes!,
    });
  }
  if (f.metaFilhotes != null) {
    return tr('Leve {n} filhotes até a superfície', {'n': f.metaFilhotes!});
  }
  if (f.limparLodo) return tr('Limpe todo o lodo');
  if (f.coletarTipo != null) {
    return tr('Colete {n} {fruta}', {
      'n': f.coletarQtd!,
      'fruta': tr(_nomesFruta[f.coletarTipo!]),
    });
  }
  return tr('Faça {n} pontos', {'n': milhar(f.metaPontos!)});
}

/// Novidades mostradas uma vez, antes da primeira fase que as usa.
(String, String)? novidade(int n) => switch (n) {
  1 => (
    'inicio',
    'Arraste uma fruta para trocar com a vizinha e junte 3 iguais. Aqui tudo boia: as frutas sobem!',
  ),
  2 => (
    'especiais',
    'Juntar 4 cria o Martelo, em L ou T cria a Pá e 5 em linha cria o Redemoinho. Troque-os para disparar!',
  ),
  3 => (
    'filhotes',
    'Os filhotes estão presos nas bolhas. Limpe as frutas acima deles para que subam até a superfície.',
  ),
  4 => (
    'missoes',
    'A partir de agora você tem 3 missões por dia. Complete todas para manter sua sequência de dias!',
  ),
  5 => (
    'coleta',
    'Nesta fase, a meta é coletar uma fruta específica. Fique de olho nela!',
  ),
  8 => (
    'lodo',
    'O lodo fica no fundo. Junte frutas em cima das casas sujas para limpar.',
  ),
  _ => null,
};

class JogoScreen extends StatefulWidget {
  const JogoScreen({super.key, required this.numero, required this.progresso});
  final int numero;
  final Progresso progresso;

  @override
  State<JogoScreen> createState() => _JogoScreenState();
}

class _JogoScreenState extends State<JogoScreen> {
  late LagoaGame _jogo;
  bool _carregado = false, _continuou = false, _capiFeliz = false;
  bool? _resultado;
  int _estrelas = 0;
  String? _aviso;
  String? _banner;
  Timer? _timer, _timerBanner;

  Fase get _fase => Fases.numero(widget.numero);

  @override
  void initState() {
    super.initState();
    _novoJogo();
    final nov = novidade(widget.numero);
    if (nov != null && !widget.progresso.jaViu(nov.$1)) {
      _aviso = nov.$2;
      widget.progresso.marcaVisto(nov.$1);
    }
  }

  void _novoJogo() {
    _carregado = false;
    _jogo = LagoaGame(fase: _fase, aoMudar: _mudou, aoFim: _fim)
      ..aoComemorar = _comemora
      ..aoJogar = ((r) => _registra(EventoJogada.de(r)));
    _jogo.loaded.then((_) {
      if (mounted) setState(() => _carregado = true);
    });
  }

  void _mudou() {
    if (mounted) setState(() {});
  }

  void _comemora() {
    _timer?.cancel();
    setState(() => _capiFeliz = true);
    _timer = Timer(const Duration(milliseconds: 1300), () {
      if (mounted) setState(() => _capiFeliz = false);
    });
  }

  void _registra(EventoJogada e) {
    final r = widget.progresso.registra(e);
    if (r == null || !mounted) return;
    if (r.diaCompleto) {
      _mostraBanner(
        tr('Missões de hoje completas! Sequência: {n}. +{e} estrelas', {
          'n': r.sequencia,
          'e': r.estrelas,
        }),
      );
    } else if (r.novas > 0) {
      _mostraBanner(tr('Missão concluída!'));
    }
  }

  void _mostraBanner(String texto) {
    _timerBanner?.cancel();
    setState(() => _banner = texto);
    _timerBanner = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _banner = null);
    });
  }

  void _fim(bool venceu) {
    if (!mounted) return;
    if (venceu) _registra(const EventoJogada(vitorias: 1));
    Sons.toca(venceu ? 'win.wav' : 'lose.wav');
    if (venceu) {
      final sobra = _jogo.restantes / _fase.jogadas;
      _estrelas = sobra >= 0.3 ? 3 : (sobra >= 0.12 ? 2 : 1);
      if (_continuou) _estrelas = 1;
      widget.progresso.venceu(widget.numero, _estrelas);
    }
    setState(() => _resultado = venceu);
  }

  void _reinicia() {
    setState(() {
      _resultado = null;
      _continuou = false;
      _novoJogo();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timerBanner?.cancel();
    super.dispose();
  }

  Widget _chip(String rotulo, String valor, {Widget? icone}) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Cores.painel2,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: corpo(12, Cores.suave), maxLines: 1),
          Row(
            children: [
              if (icone != null) ...[icone, const SizedBox(width: 4)],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(valor, style: titulo(19)),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  List<Widget> _chips() {
    final f = _fase;
    final l = _carregado ? _jogo.lagoa : null;
    return [
      _chip(tr('Jogadas'), '${_carregado ? _jogo.restantes : f.jogadas}'),
      const SizedBox(width: 6),
      _chip(
        tr('Pontos'),
        f.metaPontos == null
            ? milhar(l?.pontos ?? 0)
            : '${milhar(l?.pontos ?? 0)} / ${milhar(f.metaPontos!)}',
      ),
      if (f.metaFilhotes != null) ...[
        const SizedBox(width: 6),
        _chip(tr('Filhotes'), '${l?.resgatados ?? 0} / ${f.metaFilhotes}'),
      ],
      if (f.limparLodo) ...[
        const SizedBox(width: 6),
        _chip(tr('Lodo'), '${l?.lodoRestante ?? f.config.lodo.length}'),
      ],
      if (f.coletarTipo != null) ...[
        const SizedBox(width: 6),
        _chip(
          tr(_nomesFruta[f.coletarTipo!]),
          '${l == null ? 0 : _min(l.coletadas[f.coletarTipo!], f.coletarQtd!)} / ${f.coletarQtd}',
          icone: Image.asset(
            'assets/frutas/${_arqFruta[f.coletarTipo!]}.webp',
            width: 20,
            height: 20,
          ),
        ),
      ],
    ];
  }

  int _min(int a, int b) => a < b ? a : b;

  @override
  Widget build(BuildContext context) {
    final capi = _resultado == false
        ? 'triste'
        : (_capiFeliz || _resultado == true ? 'comemora' : 'feliz');
    return Scaffold(
      body: Container(
        decoration: fundoJogo,
        child: SafeArea(
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Semantics(
                          button: true,
                          label: tr('Voltar'),
                          excludeSemantics: true,
                          child: IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: Cores.texto,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('Fase {n}', {'n': widget.numero}),
                                style: titulo(22, Cores.ouro),
                              ),
                              Text(
                                objetivo(_fase),
                                style: corpo(14, Cores.suave),
                              ),
                            ],
                          ),
                        ),
                        Image.asset(
                          'assets/capi/$capi.webp',
                          height: 58,
                          gaplessPlayback: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(children: _chips()),
                    const SizedBox(height: 10),
                    Expanded(
                      child: Semantics(
                        label: tr(
                          'Lagoa: arraste uma fruta para trocar com a vizinha',
                        ),
                        child: GameWidget(key: ObjectKey(_jogo), game: _jogo),
                      ),
                    ),
                  ],
                ),
              ),
              if (_banner != null) _bannerMissao(),
              if (_aviso != null) _cartaoAviso(),
              if (_resultado != null) _cartaoFim(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cartao(List<Widget> filhos) => Positioned.fill(
    child: ColoredBox(
      color: const Color(0xCC0D0F30),
      child: Center(
        child: Container(
          width: 320,
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Cores.painel,
            border: Border.all(color: Cores.borda, width: 2),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: filhos),
        ),
      ),
    ),
  );

  Widget _botao(String texto, VoidCallback aoTocar, {bool principal = false}) =>
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: Semantics(
            button: true,
            label: texto,
            excludeSemantics: true,
            child: FilledButton(
              onPressed: aoTocar,
              style: FilledButton.styleFrom(
                backgroundColor: principal ? Cores.ouro : Cores.painel2,
                foregroundColor: principal
                    ? const Color(0xFF3A2300)
                    : Cores.texto,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                texto,
                style: titulo(
                  18,
                  principal ? const Color(0xFF3A2300) : Cores.texto,
                ),
              ),
            ),
          ),
        ),
      );

  Widget _bannerMissao() => Positioned(
    left: 20,
    right: 20,
    bottom: 24,
    child: IgnorePointer(
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Cores.painel,
            border: Border.all(color: Cores.ouro, width: 2),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.local_fire_department_rounded,
                color: Color(0xFFFF8A3D),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(_banner!, style: corpo(15))),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _cartaoAviso() => _cartao([
    Text(tr('Novidade!'), style: titulo(26, Cores.ouro)),
    const SizedBox(height: 10),
    Image.asset('assets/capi/feliz.webp', height: 96),
    const SizedBox(height: 10),
    Text(tr(_aviso!), style: corpo(16), textAlign: TextAlign.center),
    const SizedBox(height: 6),
    _botao(tr('Entendi'), () => setState(() => _aviso = null), principal: true),
  ]);

  Widget _cartaoFim() {
    final venceu = _resultado!;
    final temProxima = widget.numero < Fases.total;
    return _cartao([
      Image.asset(
        'assets/capi/${venceu ? 'comemora' : 'triste'}.webp',
        height: 110,
      ),
      const SizedBox(height: 8),
      Text(
        venceu ? tr('Fase vencida!') : tr('Quase!'),
        style: titulo(28, Cores.ouro),
      ),
      const SizedBox(height: 6),
      if (venceu)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 3; i++)
              Icon(
                Icons.star_rounded,
                size: 38,
                color: i < _estrelas ? Cores.ouro : Cores.painel2,
              ),
          ],
        ),
      Text(
        venceu
            ? tr('Jogadas restantes: {n}', {'n': _jogo.restantes})
            : tr('As jogadas acabaram antes da meta.'),
        style: corpo(15, Cores.suave),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 6),
      if (venceu && temProxima)
        _botao(tr('Próxima fase'), () {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => JogoScreen(
                numero: widget.numero + 1,
                progresso: widget.progresso,
              ),
            ),
          );
        }, principal: true),
      if (!venceu && !_continuou)
        _botao(tr('+5 jogadas'), () {
          setState(() {
            _continuou = true;
            _resultado = null;
          });
          _jogo.continuar(5);
        }, principal: true),
      _botao(tr('Tentar de novo'), _reinicia, principal: !venceu && _continuou),
      _botao(tr('Mapa'), () => Navigator.of(context).pop()),
    ]);
  }
}
