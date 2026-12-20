import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../core/fases.dart';
import '../core/lagoa.dart';
import '../core/missoes.dart';
import '../game/cartao_fim.dart';
import '../game/ganchos.dart';
import '../game/lagoa_game.dart';
import '../l10n/idioma.dart';
import '../services/progresso.dart';
import '../services/sons.dart';
import '../ui/palette.dart';

const _nomesFruta = ['acerolas', 'cajus', 'jabuticabas', 'limões', 'cocos'];
const _arqFruta = ['acerola', 'caju', 'jabuticaba', 'limao', 'coco'];

String objetivo(Fase f) {
  if (f.livre) return tr('Faça o máximo de pontos');
  if (f.metaFilhotes != null && f.coletarTipo != null) {
    return tr('Colete {n} {fruta} e leve {m} filhotes até a superfície', {
      'n': f.coletarQtd!,
      'fruta': tr(_nomesFruta[f.coletarTipo!]),
      'm': f.metaFilhotes!,
    });
  }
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

/// Novidades mostradas uma vez, antes da primeira fase que as usa. As fases 1
/// e 3 ensinam pelo tutorial.
(String, String)? novidade(int n) => switch (n) {
  2 => (
    'especiais',
    'Juntar 4 cria o Martelo, em L ou T cria a Pá e 5 em linha cria o Redemoinho. Troque-os para disparar!',
  ),
  4 => (
    'missoes',
    'A partir de agora você tem 3 missões por dia. Complete todas para manter sua sequência de dias!',
  ),
  5 => (
    'coleta',
    'Nesta fase, a meta é coletar uma fruta específica. Fique de olho nela!',
  ),
  Fases.faseFerramentas => (
    'ferramentas',
    'Ferramentas liberadas! Toque numa delas e depois numa fruta. O Capi deu uma de cada para você.',
  ),
  Fases.faseBarra => (
    'barra',
    'Vença fases seguidas para encher a barra: a próxima fase começa com Martelo, Pá e Redemoinho no tabuleiro. Perder zera a barra.',
  ),
  8 => (
    'lodo',
    'O lodo fica no fundo. Junte frutas em cima das casas sujas para limpar.',
  ),
  9 => ('fruta5', 'Uma fruta nova chegou à lagoa: o coco! Agora são 5 tipos.'),
  13 => (
    'lodo2',
    'Duas metas na mesma fase: limpe o lodo e leve os filhotes até a superfície.',
  ),
  31 => (
    'coleta2',
    'Agora é preciso coletar frutas e resgatar filhotes na mesma fase.',
  ),
  _ => null,
};

/// Uma fase em jogo. Com [semente], [movimentos] ou sem [permiteFerramentas]
/// a partida é de um modo: não salva nada da campanha, não oferece continuar
/// e avisa o resultado por [aoTerminar].
class JogoScreen extends StatefulWidget {
  const JogoScreen({
    super.key,
    required this.numero,
    required this.progresso,
    this.ganchos = const Ganchos(),
    this.semente,
    this.movimentos,
    this.permiteFerramentas = true,
    this.aoTerminar,
    this.faseDeModo,
    this.titulo,
    this.avisoAoSair,
    this.aoPontos,
  });
  final int numero;
  final Progresso progresso;
  final Ganchos ganchos;
  final int? semente, movimentos;
  final bool permiteFerramentas;

  /// Só em modo: venceu, pontos e filhotes da partida. Quem passa isto cuida
  /// do fim e sai da tela; o cartão de fim não aparece.
  final void Function(bool venceu, int pontos, int filhotes)? aoTerminar;

  /// A partida de um modo, no lugar da fase [numero].
  final Fase? faseDeModo;

  /// Título no lugar de "Fase N".
  final String? titulo;

  /// Pede confirmação antes de abandonar a partida.
  final String? avisoAoSair;

  /// Só em modo: os pontos depois de cada jogada.
  final void Function(int pontos)? aoPontos;

  @override
  State<JogoScreen> createState() => _JogoScreenState();
}

class _JogoScreenState extends State<JogoScreen> {
  late LagoaGame _jogo;
  late Fase _fase;
  bool _carregado = false, _continuou = false, _capiFeliz = false;
  bool _videoUsado = false, _derrotaContada = false, _aguardando = false;
  bool? _resultado;
  bool _confirmaSair = false;
  int _estrelas = 0, _especiaisDeInicio = 0;
  Ferramenta? _premio;
  String? _aviso;
  String? _banner;
  int? _passoTutorial;
  bool _tutorialPulavel = false;
  Timer? _timer, _timerBanner;

  Progresso get _p => widget.progresso;

  bool get _emModo =>
      widget.faseDeModo != null ||
      widget.semente != null ||
      widget.movimentos != null ||
      !widget.permiteFerramentas;

  bool get _temBarra => !_emModo && widget.numero >= Fases.faseBarra;

  bool get _temFerramentas =>
      widget.permiteFerramentas &&
      (_emModo || widget.numero >= Fases.faseFerramentas);

  @override
  void initState() {
    super.initState();
    if (!_emModo) {
      _preparaNovidades();
      _preparaTutorial();
    }
    _novoJogo();
  }

  void _preparaNovidades() {
    final nov = novidade(widget.numero);
    if (nov != null && !_p.jaViu(nov.$1)) {
      _aviso = nov.$2;
      _p.marcaVisto(nov.$1);
    }
    if (widget.numero >= Fases.faseFerramentas &&
        !_p.jaViu('ferramentas_iniciais')) {
      _p.marcaVisto('ferramentas_iniciais');
      for (final f in Ferramenta.values) {
        _p.somaFerramenta(f);
      }
    }
  }

  void _preparaTutorial() {
    final passo = switch (widget.numero) {
      1 when !_p.jaViu('tutorial_1') => 1,
      1 when !_p.jaViu('tutorial_2') => 2,
      3 when !_p.jaViu('tutorial_3') => 3,
      _ => null,
    };
    if (passo != null) _abrePasso(passo);
  }

  /// Da segunda vez que um passo aparece, ele já pode ser pulado.
  void _abrePasso(int passo) {
    _passoTutorial = passo;
    _tutorialPulavel = _p.jaViu('tutorial_aberto_$passo');
    _p.marcaVisto('tutorial_aberto_$passo');
  }

  void _concluiPasso(int passo) {
    _p.marcaVisto('tutorial_$passo');
    if (_passoTutorial != passo) return;
    setState(() {
      _passoTutorial = null;
      if (passo == 1 && !_p.jaViu('tutorial_2')) _abrePasso(2);
      _jogo.dicaImediata = _dicaDoTutorial;
    });
  }

  void _pulaTutorial() {
    for (final p in const [1, 2, 3]) {
      _p.marcaVisto('tutorial_$p');
    }
    setState(() {
      _passoTutorial = null;
      _jogo.dicaImediata = false;
    });
  }

  bool get _dicaDoTutorial => _passoTutorial == 1 || _passoTutorial == 3;

  Fase _monta() {
    final modo = widget.faseDeModo;
    if (modo != null) return modo;
    final f = Fases.numero(widget.numero);
    if (_emModo) {
      return f.variante(semente: widget.semente, jogadas: widget.movimentos);
    }
    _especiaisDeInicio = _temBarra ? _p.vitoriasSeguidas : 0;
    final ajudada = f.facilitada(
      Fases.nivelDeAjuda(_p.derrotasSeguidas(widget.numero)),
    );
    return ajudada.variante(
      presentes: Fases.presentes(ajudada, _especiaisDeInicio),
    );
  }

  void _novoJogo() {
    _carregado = false;
    _derrotaContada = false;
    _premio = null;
    _fase = _monta();
    _jogo = LagoaGame(fase: _fase, aoMudar: _mudou, aoFim: _fim)
      ..aoComemorar = _comemora
      ..aoUsarFerramenta = _p.usaFerramenta
      ..dicaImediata = _dicaDoTutorial
      ..aoJogar = _emModo
          ? (_) => widget.aoPontos?.call(_jogo.lagoa.pontos)
          : _jogou;
    _jogo.loaded.then((_) {
      if (mounted) setState(() => _carregado = true);
    });
    if (_especiaisDeInicio > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _mostraBanner(tr('Vitórias seguidas! Ferramentas no tabuleiro.'));
        }
      });
    }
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

  void _jogou(Resultado r) {
    final e = EventoJogada.de(r);
    _p.somaFilhotes(e.filhotes);
    _registra(e);
    if (_passoTutorial == 1) {
      _concluiPasso(1);
    } else if (_passoTutorial == 2) {
      _concluiPasso(2);
    } else if (_passoTutorial == 3 && e.filhotes > 0) {
      _concluiPasso(3);
    }
  }

  void _registra(EventoJogada e) {
    final r = _p.registra(e);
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
    Sons.toca(venceu || _fase.livre ? 'win.wav' : 'lose.wav');
    if (venceu) {
      _estrelas = _continuou
          ? 1
          : Fases.estrelas(_jogo.restantes, _fase.jogadas);
    }
    if (!_emModo && venceu) {
      _registra(const EventoJogada(vitorias: 1));
      final primeiraVez = widget.numero >= _p.liberada;
      _p.venceu(widget.numero, _estrelas);
      _premio = primeiraVez ? Fases.premio(widget.numero) : null;
      if (_premio != null) _p.somaFerramenta(_premio!);
    }
    setState(() {
      _resultado = venceu;
      _confirmaSair = false;
    });
    if (_emModo) {
      widget.aoTerminar?.call(
        venceu,
        _jogo.lagoa.pontos,
        _jogo.lagoa.resgatados,
      );
    }
  }

  /// A derrota só vale quando o jogador desiste de continuar.
  void _contaDerrota() {
    if (_emModo || _resultado != false || _derrotaContada) return;
    _derrotaContada = true;
    _p.perdeu(widget.numero);
  }

  void _reinicia() {
    _contaDerrota();
    setState(() {
      _resultado = null;
      _continuou = false;
      _videoUsado = false;
      _novoJogo();
    });
  }

  void _continua(int jogadas) {
    setState(() {
      _continuou = true;
      _resultado = null;
    });
    _jogo.continuar(jogadas);
  }

  Future<void> _pedeContinuar(
    Future<bool> Function() gancho,
    int jogadas, {
    bool video = false,
  }) async {
    if (_aguardando) return;
    setState(() => _aguardando = true);
    var ok = false;
    try {
      ok = await gancho();
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _aguardando = false);
    if (!ok) return;
    if (video) _videoUsado = true;
    _continua(jogadas);
  }

  /// Sai de uma fase terminada, dando a vez ao intersticial.
  Future<void> _sai(VoidCallback destino) async {
    if (_aguardando) return;
    _contaDerrota();
    final gancho = _emModo ? null : widget.ganchos.aoSairDaFase;
    if (gancho != null) {
      setState(() => _aguardando = true);
      try {
        await gancho(widget.numero);
      } catch (_) {
        // Anúncio que falha não pode prender o jogador na fase.
      }
      if (!mounted) return;
    }
    destino();
  }

  void _proxima() => _sai(() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => JogoScreen(
          numero: widget.numero + 1,
          progresso: _p,
          ganchos: widget.ganchos,
        ),
      ),
    );
  });

  void _alternaFerramenta(Ferramenta f) {
    if (!_carregado || _jogo.ocupado || _resultado != null) return;
    if (_jogo.armada == f) {
      setState(() => _jogo.armada = null);
      return;
    }
    if (_p.ferramenta(f) <= 0) {
      _mostraBanner(tr('Vença fases novas para ganhar mais ferramentas.'));
      return;
    }
    setState(() => _jogo.armada = f);
    _mostraBanner(switch (f) {
      Ferramenta.martelo => tr(
        'Toque numa fruta: o Martelo limpa a linha dela.',
      ),
      Ferramenta.pa => tr('Toque numa fruta: a Pá limpa as casas em volta.'),
      Ferramenta.redemoinho => tr(
        'Toque numa fruta: o Redemoinho limpa todas iguais a ela.',
      ),
    });
  }

  @override
  void dispose() {
    _contaDerrota();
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

  Widget _botaoFerramenta(Ferramenta f) {
    final saldo = _p.ferramenta(f);
    final armada = _carregado && _jogo.armada == f;
    final nome = nomeFerramenta(f);
    return Expanded(
      child: Semantics(
        button: true,
        enabled: saldo > 0,
        selected: armada,
        excludeSemantics: true,
        label: armada
            ? tr('Cancelar {f}', {'f': nome})
            : tr('Usar {f}. Disponíveis: {n}', {'f': nome, 'n': saldo}),
        child: Material(
          color: armada ? Cores.ouro : Cores.painel2,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _alternaFerramenta(f),
            child: Opacity(
              opacity: saldo > 0 || armada ? 1 : 0.45,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(imagemFerramenta(f), width: 34, height: 34),
                    const SizedBox(width: 6),
                    Text(
                      '$saldo',
                      style: titulo(
                        20,
                        armada ? const Color(0xFF3A2300) : Cores.texto,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _barraFerramentas() => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        for (final f in Ferramenta.values) ...[
          if (f.index > 0) const SizedBox(width: 8),
          _botaoFerramenta(f),
        ],
      ],
    ),
  );

  Widget _baloaoTutorial() {
    final passo = _passoTutorial!;
    final texto = switch (passo) {
      1 => tr(
        'Arraste uma fruta para trocar com a vizinha e junte 3 iguais. Aqui tudo boia: as frutas sobem!',
      ),
      2 => tr(
        'Viu? Quando as frutas somem, as de baixo boiam e sobem para o lugar delas.',
      ),
      _ => tr(
        'Os filhotes estão presos nas bolhas. Limpe as frutas acima deles para que subam até a superfície.',
      ),
    };
    final botoes = <Widget>[
      if (passo > 1) _botaoTutorial(tr('Entendi'), () => _concluiPasso(passo)),
      if (_tutorialPulavel) _botaoTutorial(tr('Pular tutorial'), _pulaTutorial),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Cores.painel,
          border: Border.all(color: Cores.ouro, width: 2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Image.asset('assets/capi/feliz.webp', height: 60),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tr('Passo {n} de 3', {'n': passo}),
                      style: corpo(12, Cores.ouro),
                    ),
                    Text(texto, style: corpo(14)),
                    if (botoes.isNotEmpty) Row(children: botoes),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _botaoTutorial(String texto, VoidCallback aoTocar) => Semantics(
    button: true,
    label: texto,
    excludeSemantics: true,
    child: TextButton(
      onPressed: aoTocar,
      child: Text(texto, style: corpo(14, Cores.ouro)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final capi = _resultado == false && !_fase.livre
        ? 'triste'
        : (_capiFeliz || _resultado == true ? 'comemora' : 'feliz');
    return PopScope(
      canPop: !_pedeConfirmacao,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) setState(() => _confirmaSair = true);
      },
      child: Scaffold(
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
                              onPressed: () => Navigator.of(context).maybePop(),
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
                                  widget.titulo ??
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
                      if (_temBarra) ...[
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: BarraVitorias(vitorias: _p.vitoriasSeguidas),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Expanded(
                        child: Semantics(
                          label: tr(
                            'Lagoa: arraste uma fruta para trocar com a vizinha',
                          ),
                          child: GameWidget(key: ObjectKey(_jogo), game: _jogo),
                        ),
                      ),
                      if (_temFerramentas) _barraFerramentas(),
                      if (_passoTutorial != null) _baloaoTutorial(),
                    ],
                  ),
                ),
                if (_banner != null) _bannerMissao(),
                if (_aviso != null) _cartaoAviso(),
                if (_resultado != null && widget.aoTerminar == null)
                  _cartaoFim(),
                if (_confirmaSair) _cartaoSair(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool get _pedeConfirmacao => widget.avisoAoSair != null && _resultado == null;

  Widget _cartaoSair() => CartaoJogo(
    filhos: [
      Text(tr('Sair do desafio?'), style: titulo(26, Cores.ouro)),
      const SizedBox(height: 10),
      Text(widget.avisoAoSair!, style: corpo(16), textAlign: TextAlign.center),
      const SizedBox(height: 6),
      BotaoJogo(
        texto: tr('Continuar jogando'),
        aoTocar: () => setState(() => _confirmaSair = false),
        principal: true,
      ),
      BotaoJogo(texto: tr('Sair'), aoTocar: () => Navigator.of(context).pop()),
    ],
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

  Widget _cartaoAviso() => CartaoJogo(
    filhos: [
      Text(tr('Novidade!'), style: titulo(26, Cores.ouro)),
      const SizedBox(height: 10),
      Image.asset('assets/capi/feliz.webp', height: 96),
      const SizedBox(height: 10),
      Text(tr(_aviso!), style: corpo(16), textAlign: TextAlign.center),
      const SizedBox(height: 6),
      BotaoJogo(
        texto: tr('Entendi'),
        aoTocar: () => setState(() => _aviso = null),
        principal: true,
      ),
    ],
  );

  Widget _cartaoFim() {
    final venceu = _resultado!;
    final g = widget.ganchos;
    final temProxima = !_emModo && widget.numero < Fases.total;
    final video = g.videoContinuar, pacote = g.comprarContinuar;
    final ofertas = !venceu && !_emModo;
    return CartaoFim(
      venceu: venceu,
      estrelas: _estrelas,
      filhotes: _jogo.lagoa.resgatados,
      restantes: _jogo.restantes,
      barra: _temBarra ? _p.vitoriasSeguidas : null,
      premio: _premio,
      aoProxima: temProxima ? _proxima : null,
      aoVideo: ofertas && video != null && !_videoUsado
          ? () => _pedeContinuar(video, Ganchos.jogadasPorVideo, video: true)
          : null,
      aoPacote: ofertas && pacote != null
          ? () => _pedeContinuar(pacote, Ganchos.jogadasPorPacote)
          : null,
      aoTentar: _emModo ? null : _reinicia,
      rotuloSair: _emModo ? tr('Sair') : tr('Mapa'),
      aoSair: () => _sai(() => Navigator.of(context).pop()),
    );
  }
}
