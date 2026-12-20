import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/fases.dart';
import '../core/lagoa.dart' hide Entrada;
import '../core/missoes.dart';
import '../game/cartao_fim.dart';
import '../game/ganchos.dart';
import '../game/lagoa_game.dart';
import '../l10n/idioma.dart';
import '../services/progresso.dart';
import '../services/sons.dart';
import '../ui/kit.dart';
import '../ui/palette.dart';
import 'jogo/hud_jogo.dart';

const _nomesFruta = nomesFruta;
const _imgCapiTriste = 'assets/capi/triste.webp';
const _imgCapiFeliz = 'assets/capi/feliz.webp';

/// Nomes no singular, para "Faltou 1 limão".
const _frutaSingular = ['acerola', 'caju', 'jabuticaba', 'limão', 'coco'];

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
  Timer? _timer, _timerBanner, _timerIncentivo;

  /// Cartão "Fase N" de abertura visível (ignora toques no tabuleiro).
  bool _abertura = false;

  /// Conta as comemorações, para o Capi dar um pulinho a cada uma.
  int _comemoracoes = 0;
  Widget? _bannerIcone;

  /// Balãozinho de incentivo do Capi nas últimas jogadas.
  String? _incentivo;
  int? _ultimasJogadas;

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
    _ultimasJogadas = null;
    _incentivo = null;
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
          _mostraBanner(
            tr('Vitórias seguidas! Ferramentas no tabuleiro.'),
            icone: const Icon(
              Icons.local_fire_department_rounded,
              color: Color(0xFFFF8A3D),
              size: 30,
            ),
          );
        }
      });
    }
    // Cartão de abertura: só com animações (os testes as desligam) e nunca
    // por cima de uma novidade.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _aviso != null || !Kit.anima(context)) return;
      setState(() => _abertura = true);
    });
  }

  void _mudou() {
    if (!mounted) return;
    final r = _jogo.restantes;
    if (_carregado &&
        _resultado == null &&
        r != _ultimasJogadas &&
        r > 0 &&
        r <= 3) {
      _mostraIncentivo(
        r == 1
            ? tr('Última jogada!')
            : tr('Só mais {n} jogadas, capricha!', {'n': r}),
      );
    }
    _ultimasJogadas = r;
    setState(() {});
  }

  void _mostraIncentivo(String texto) {
    _timerIncentivo?.cancel();
    _incentivo = texto;
    _timerIncentivo = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => _incentivo = null);
    });
  }

  void _comemora() {
    _timer?.cancel();
    HapticFeedback.lightImpact();
    setState(() {
      _capiFeliz = true;
      _comemoracoes++;
    });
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
        icone: const EstrelaCapi(tamanho: 32),
      );
    } else if (r.novas > 0) {
      _mostraBanner(
        tr('Missão concluída!'),
        icone: const Icon(
          Icons.emoji_events_rounded,
          color: Cores.ouro,
          size: 30,
        ),
      );
    }
  }

  void _mostraBanner(String texto, {Widget? icone}) {
    _timerBanner?.cancel();
    setState(() {
      _banner = texto;
      _bannerIcone = icone;
    });
    _timerBanner = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _banner = null);
    });
  }

  void _fim(bool venceu) {
    if (!mounted) return;
    Sons.toca(venceu || _fase.livre ? 'win.wav' : 'lose.wav');
    if (venceu) HapticFeedback.mediumImpact();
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
      rotaCapi<void>(
        (_) => JogoScreen(
          numero: widget.numero + 1,
          progresso: _p,
          ganchos: widget.ganchos,
        ),
      ),
    );
  });

  void _alternaFerramenta(Ferramenta f) {
    if (!_carregado || _jogo.ocupado || _resultado != null || _abertura) {
      return;
    }
    if (_jogo.armada == f) {
      setState(() => _jogo.armada = null);
      return;
    }
    if (_p.ferramenta(f) <= 0) {
      _mostraBanner(
        tr('Vença fases novas para ganhar mais ferramentas.'),
        icone: Image.asset(imagemFerramenta(f), width: 30, height: 30),
      );
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _jogo.armada = f);
    _mostraBanner(
      icone: Image.asset(imagemFerramenta(f), width: 30, height: 30),
      switch (f) {
        Ferramenta.martelo => tr(
          'Toque numa fruta: o Martelo limpa a linha dela.',
        ),
        Ferramenta.pa => tr('Toque numa fruta: a Pá limpa as casas em volta.'),
        Ferramenta.redemoinho => tr(
          'Toque numa fruta: o Redemoinho limpa todas iguais a ela.',
        ),
      },
    );
  }

  @override
  void dispose() {
    _contaDerrota();
    _timer?.cancel();
    _timerBanner?.cancel();
    _timerIncentivo?.cancel();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Apresentação
  // -------------------------------------------------------------------------

  String get _tituloFase =>
      widget.titulo ?? tr('Fase {n}', {'n': widget.numero});

  /// O objetivo aparece no balão do Capi quando o rodapé não tem ferramentas
  /// nem tutorial; senão, pequeno sob o título. Sempre num lugar só.
  bool get _objetivoNoBalao => !_temFerramentas && _passoTutorial == null;

  Widget _topo(bool baixo) => Row(
    children: [
      BotaoRedondo(
        icone: Icons.arrow_back_rounded,
        rotulo: tr('Voltar'),
        tamanho: baixo ? 40 : 44,
        aoTocar: () => Navigator.of(context).maybePop(),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: TextoContorno(
                _tituloFase,
                tamanho: baixo ? 24 : 28,
                maxLinhas: 1,
              ),
            ),
            if (!_objetivoNoBalao)
              Text(
                objetivo(_fase),
                style: corpo(12.5, Cores.suave),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      if (_temBarra)
        FittedBox(
          fit: BoxFit.scaleDown,
          child: BarraVitorias(vitorias: _p.vitoriasSeguidas, compacta: true),
        )
      else
        SizedBox(width: baixo ? 40 : 44),
    ],
  );

  String get _arquivoCapi => _resultado == false && !_fase.livre
      ? 'triste'
      : (_capiFeliz || _resultado == true ? 'comemora' : 'feliz');

  Widget _capi(double alt) => SizedBox(
    width: alt * 0.95,
    height: alt,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        Positioned.fill(
          child: Flutuar(
            amplitude: 4,
            child: Quique(
              valor: _comemoracoes,
              escala: 0.14,
              child: Image.asset(
                'assets/capi/$_arquivoCapi.webp',
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                gaplessPlayback: true,
                excludeFromSemantics: true,
              ),
            ),
          ),
        ),
        if (_incentivo != null)
          Positioned(
            left: alt * 0.3,
            bottom: alt * 0.86,
            child: IgnorePointer(
              child: Semantics(
                liveRegion: true,
                child: Pop(
                  key: ValueKey(_incentivo),
                  child: PainelCapi(
                    claro: true,
                    raio: 14,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Text(
                      _incentivo!,
                      style: corpo(
                        13,
                        Cores.marrom,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _bandeja() => PainelCapi(
    raio: 22,
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    child: LayoutBuilder(
      builder: (_, c) {
        final t = (c.maxWidth / 3 - 14).clamp(40.0, 60.0);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final f in Ferramenta.values)
              BotaoFerramenta(
                ferramenta: f,
                saldo: _p.ferramenta(f),
                armada: _carregado && _jogo.armada == f,
                aoTocar: () => _alternaFerramenta(f),
                tamanho: t,
              ),
          ],
        );
      },
    ),
  );

  Widget _balaoObjetivo() => BalaoFala(
    child: Text(
      objetivo(_fase),
      style: corpo(15, Cores.marrom).copyWith(fontWeight: FontWeight.w600),
    ),
  );

  Widget _balaoTutorial() {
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
      if (passo > 1)
        BotaoCapi(
          texto: tr('Entendi'),
          aoTocar: () => _concluiPasso(passo),
          altura: 34,
          tamanhoTexto: 16,
        ),
      if (_tutorialPulavel)
        BotaoCapi(
          texto: tr('Pular tutorial'),
          aoTocar: _pulaTutorial,
          estilo: EstiloBotao.neutro,
          altura: 34,
          tamanhoTexto: 16,
        ),
    ];
    return BalaoFala(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr('Passo {n} de 3', {'n': passo}),
              style: corpo(
                12,
                Cores.ouroEscuro,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
            Text(texto, style: corpo(13.5, Cores.marrom)),
            if (botoes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final (i, b) in botoes.indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: b),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _rodape(double alturaCapi) {
    final Widget direita;
    if (_passoTutorial != null) {
      direita = _balaoTutorial();
    } else if (_temFerramentas) {
      direita = _bandeja();
    } else {
      direita = _balaoObjetivo();
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _capi(alturaCapi),
        const SizedBox(width: 4),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: direita,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_pedeConfirmacao,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) setState(() => _confirmaSair = true);
      },
      child: Scaffold(
        backgroundColor: Cores.fundoMeio,
        body: FundoCena(
          cena: Cena.submersa,
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, c) {
                // Telas baixas: Capi e placar menores, tabuleiro grande.
                final baixo = c.maxHeight < 620;
                final alturaCapi = baixo
                    ? (c.maxHeight * 0.13).clamp(62.0, 84.0)
                    : (c.maxHeight * 0.14).clamp(96.0, 120.0);
                return Stack(
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 620),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            10,
                            baixo ? 4 : 8,
                            10,
                            baixo ? 2 : 6,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _topo(baixo),
                              SizedBox(height: baixo ? 4 : 8),
                              Semantics(
                                label: objetivo(_fase),
                                child: PlacarJogo(
                                  fase: _fase,
                                  lagoa: _carregado ? _jogo.lagoa : null,
                                  restantes: _carregado
                                      ? _jogo.restantes
                                      : _fase.jogadas,
                                  compacto: baixo,
                                ),
                              ),
                              SizedBox(height: baixo ? 4 : 6),
                              Expanded(
                                child: Semantics(
                                  label: tr(
                                    'Lagoa: arraste uma fruta para trocar com a vizinha',
                                  ),
                                  child: IgnorePointer(
                                    ignoring: _abertura,
                                    child: GameWidget(
                                      key: ObjectKey(_jogo),
                                      game: _jogo,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              _rodape(alturaCapi),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_banner != null) _bannerMissao(baixo),
                    if (_abertura && _aviso == null && _resultado == null)
                      CartaoAbertura(
                        titulo: _tituloFase,
                        fase: _fase,
                        objetivo: objetivo(_fase),
                        aoFechar: () {
                          if (mounted) setState(() => _abertura = false);
                        },
                      ),
                    if (_aviso != null) _cartaoAviso(),
                    if (_resultado != null && widget.aoTerminar == null)
                      _cartaoFim(),
                    if (_confirmaSair) _cartaoSair(),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  bool get _pedeConfirmacao => widget.avisoAoSair != null && _resultado == null;

  Widget _cartaoSair() => CartaoJogo(
    titulo: tr('Sair do desafio?'),
    estiloTitulo: EstiloBotao.azul,
    filhos: [
      Image.asset(_imgCapiTriste, height: 80, excludeFromSemantics: true),
      const SizedBox(height: 8),
      Text(widget.avisoAoSair!, style: corpo(16), textAlign: TextAlign.center),
      const SizedBox(height: 6),
      BotaoJogo(
        texto: tr('Continuar jogando'),
        aoTocar: () => setState(() => _confirmaSair = false),
        principal: true,
      ),
      BotaoJogo(
        texto: tr('Sair'),
        aoTocar: () => Navigator.of(context).pop(),
        estilo: EstiloBotao.neutro,
      ),
    ],
  );

  Widget _bannerMissao(bool baixo) => Positioned(
    left: 14,
    right: 14,
    top: baixo ? 50 : 58,
    child: IgnorePointer(
      child: Semantics(
        liveRegion: true,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Entrada(
              key: ValueKey(_banner),
              de: const Offset(0, -40),
              child: PainelCapi(
                raio: 18,
                padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                child: Row(
                  children: [
                    Pop(
                      child:
                          _bannerIcone ??
                          const Icon(
                            Icons.local_fire_department_rounded,
                            color: Color(0xFFFF8A3D),
                            size: 30,
                          ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _banner!,
                        style: corpo(15).copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _cartaoAviso() => CartaoJogo(
    titulo: tr('Novidade!'),
    estiloTitulo: EstiloBotao.ouro,
    filhos: [
      Flutuar(
        child: Image.asset(
          _imgCapiFeliz,
          height: 100,
          excludeFromSemantics: true,
        ),
      ),
      const SizedBox(height: 10),
      Text(tr(_aviso!), style: corpo(16), textAlign: TextAlign.center),
      const SizedBox(height: 6),
      BotaoJogo(
        texto: tr('Entendi'),
        aoTocar: () => setState(() => _aviso = null),
        principal: true,
        pulsar: true,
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
      pontos: _jogo.lagoa.pontos,
      faltas: venceu ? const [] : faltasDaFase(_fase, _jogo.lagoa),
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

/// O que faltou para cada meta não cumprida (cartão de derrota).
List<Falta> faltasDaFase(Fase f, Lagoa l) {
  final out = <Falta>[];
  final metaPontos = f.metaPontos;
  if (metaPontos != null && l.pontos < metaPontos) {
    out.add(
      Falta(
        tr('Faltaram {n} pontos', {'n': milhar(metaPontos - l.pontos)}),
        icone: const EstrelaCapi(tamanho: 30),
      ),
    );
  }
  final metaFilhotes = f.metaFilhotes;
  if (metaFilhotes != null && l.resgatados < metaFilhotes) {
    final n = metaFilhotes - l.resgatados;
    out.add(
      Falta(
        n == 1 ? tr('Faltou 1 filhote') : tr('Faltaram {n} filhotes', {'n': n}),
        icone: Image.asset('assets/capi/filhote.webp', width: 30, height: 30),
      ),
    );
  }
  if (f.limparLodo && l.lodoRestante > 0) {
    final n = l.lodoRestante;
    out.add(
      Falta(
        n == 1
            ? tr('Faltou 1 casa de lodo')
            : tr('Faltaram {n} casas de lodo', {'n': n}),
        icone: const IconeLodo(tamanho: 28),
      ),
    );
  }
  final tipo = f.coletarTipo;
  if (tipo != null) {
    final n = f.coletarQtd! - l.coletadas[tipo];
    if (n > 0) {
      out.add(
        Falta(
          n == 1
              ? tr('Faltou 1 {fruta}', {'fruta': tr(_frutaSingular[tipo])})
              : tr('Faltaram {n} {fruta}', {
                  'n': n,
                  'fruta': tr(_nomesFruta[tipo]),
                }),
          icone: Image.asset(imagemFruta(tipo), width: 30, height: 30),
        ),
      );
    }
  }
  return out;
}
