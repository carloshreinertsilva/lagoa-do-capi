import 'dart:async';
import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/fases.dart';
import '../core/lagoa.dart' hide Entrada;
import '../core/missoes.dart';
import '../game/capi_reacoes.dart';
import '../game/cartao_fim.dart';
import '../game/ganchos.dart';
import '../game/lagoa_game.dart';
import '../l10n/idioma.dart';
import '../ofertas/motor_ofertas.dart';
import '../recursos.dart';
import '../retencao/faixa_mapa.dart' show AvisoFimDePartida;
import '../retencao/retencao.dart' show FimDePartida, FrutasDaTentativa;
import '../services/progresso.dart';
import '../services/sons.dart';
import '../ui/kit.dart';
import '../ui/painel_oferta.dart';
import '../ui/palette.dart';
import 'jogo/capi_reativo.dart';
import 'jogo/efeitos_tela.dart';
import 'jogo/hud_jogo.dart';

const _nomesFruta = nomesFruta;
const _imgCapiTriste = 'assets/capi/triste.webp';
const _imgCapiFeliz = 'assets/capi/feliz.webp';
const _imgFilhote = 'assets/capi/filhote.webp';

/// Pílula escura atrás de textos pequenos sobre o cenário (contraste).
const _pilula = BoxDecoration(
  color: Color(0xA60B2A5C),
  borderRadius: BorderRadius.all(Radius.circular(12)),
);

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
  if (f.quebrarTroncos && f.limparAguape) {
    return tr('Quebre os troncos e limpe o aguapé');
  }
  if (f.quebrarTroncos && f.metaFilhotes != null) {
    return tr('Quebre os troncos e leve {n} filhotes até a superfície', {
      'n': f.metaFilhotes!,
    });
  }
  if (f.quebrarTroncos) return tr('Quebre todos os troncos');
  if (f.limparAguape) return tr('Limpe todo o aguapé');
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
    'sequencia',
    'Vença pelo menos uma fase por dia para manter seus dias seguidos e ganhar ferramentas!',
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
    'Vença fases seguidas para encher a barra: a próxima fase começa com Martelo, Pá e Redemoinho no tabuleiro. Depois de usar a barra cheia, ela recomeça. Perder zera a barra.',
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
  Fases.faseTroncos => (
    'troncos',
    'Troncos na lagoa! Eles não saem do lugar. Junte frutas ao lado de um tronco para quebrá-lo.',
  ),
  Fases.faseTroncos2 => (
    'troncos2',
    'Troncos grossos levam dois golpes: o primeiro só racha a madeira.',
  ),
  Fases.faseAguape => (
    'aguape',
    'Cuidado com o aguapé: se você não quebrar nenhum numa jogada, ele cresce sobre uma fruta vizinha!',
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
    this.fimDeDemonstracao,
    this.preparaDemonstracao,
  });
  final int numero;

  /// Só para a demonstração e os testes: termina a partida assim que o
  /// tabuleiro carrega (true = vitória).
  final bool? fimDeDemonstracao;

  /// Só para a demonstração: mexe no tabuleiro antes do fim (por exemplo,
  /// deixar a meta quase cumprida).
  final void Function(Fase fase, Lagoa lagoa)? preparaDemonstracao;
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

class _JogoScreenState extends State<JogoScreen> with TickerProviderStateMixin {
  late LagoaGame _jogo;
  late Fase _fase;
  bool _carregado = false, _continuou = false;
  bool _videoUsado = false, _derrotaContada = false, _aguardando = false;
  bool? _resultado;
  bool _confirmaSair = false;
  int _estrelas = 0, _especiaisDeInicio = 0;
  Ferramenta? _premio;
  String? _aviso;
  String? _banner;
  int? _passoTutorial;
  bool _tutorialPulavel = false;
  Timer? _timerBanner, _timerIncentivo, _timerCartao;

  // Voos até o placar: a caixa do jogo (origem dos voos), a camada que
  // desenha os voos e uma chave por destino no placar.
  final _chaveJogo = GlobalKey();
  final _chaveCamada = GlobalKey<CamadaVooState>();
  final _alvos = {for (final t in TipoVoo.values) t: GlobalKey()};

  /// Chegadas de voo por destino (quique e brilho na ficha).
  final _toques = <TipoVoo, int>{};

  /// O que o placar já mostra de cada meta (fica atrás enquanto há voos).
  PlacarVivo _vivo = PlacarVivo();

  /// Revisão do placar: muda a cada chegada, sem reconstruir a tela toda.
  final _placar = ValueNotifier<int>(0);

  /// Golpe forte na cena: clarão e soco de zoom (um controle só).
  late final AnimationController _soco = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  double _forca = 0;

  /// Vinheta colorida dos combos grandes.
  late final AnimationController _vinheta = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  int _corVinheta = 0;

  /// O Capi do canto reage sem reconstruir a tela.
  final _capiReage = CapiReacoes();
  final _chaveCapi = GlobalKey();

  /// Uma jogada começou e o Capi ainda não soube como terminou.
  bool _jogadaAberta = false;

  /// Fim de fase: o cartão espera as fichas reagirem (derrota: tremem
  /// vermelhas; vitória: os selos estalam em sequência).
  bool _cartaoVisivel = false, _alerta = false;
  int? _celebra;

  /// Cartão "Fase N" de abertura visível (ignora toques no tabuleiro).
  bool _abertura = false;

  Widget? _bannerIcone;

  /// Balãozinho de incentivo do Capi nas últimas jogadas.
  String? _incentivo;
  int? _ultimasJogadas;

  /// Oferta do cartão de derrota (no máximo uma por tentativa).
  Oferta? _oferta;
  bool _ofertou = false;

  /// Sequência de dias e Colheita da semana (`lib/retencao/`).
  final _frutasDaTentativa = FrutasDaTentativa();
  FimDePartida? _avisoRetencao;

  Progresso get _p => widget.progresso;

  /// Ofertas e registro, só na campanha.
  VendasDoJogo? get _v => _emModo ? null : widget.ganchos.vendas;

  /// Já houve jogada nesta tentativa (para contar desistência).
  bool get _jogouAlgo =>
      _carregado && _resultado == null && _jogo.restantes < _fase.jogadas;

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
    _timerCartao?.cancel();
    _cartaoVisivel = false;
    _alerta = false;
    _celebra = null;
    _vivo = PlacarVivo();
    _toques.clear();
    _oferta = null;
    _ofertou = false;
    _frutasDaTentativa.recomeca();
    _avisoRetencao = null;
    _fase = _monta();
    _jogadaAberta = false;
    _capiReage.recomeca();
    final v = _v;
    if (v != null) {
      final tentativa = v.iniciaFase(widget.numero);
      v.analise.faseInicio(fase: widget.numero, tentativa: tentativa);
      if (tentativa > 1) {
        v.analise.tentouDeNovo(fase: widget.numero, tentativa: tentativa);
      }
    }
    _jogo = LagoaGame(fase: _fase, aoMudar: _mudou, aoFim: _fim)
      ..aoComemorar = _comemora
      ..aoCombo = _combo
      ..aoVoo = _voo
      ..aoImpacto = _impacto
      ..aoUsarFerramenta = _p.usaFerramenta
      ..dicaImediata = _dicaDoTutorial
      ..dicaParado = !_emModo && widget.numero <= Recursos.faseDica
      ..aoEstourar = _capiOlhaEstouro
      ..aoDica = _capiOlhaDica
      ..aoSurpreender = _capiReage.surpresa
      ..aoTrocaInvalida = _capiReage.trocaInvalida
      ..aoJogar = (r) {
        _capiJogada(r);
        if (_emModo) {
          widget.aoPontos?.call(_jogo.lagoa.pontos);
        } else {
          _jogou(r);
        }
      };
    final jogo = _jogo;
    jogo.loaded.then((_) {
      if (!mounted || jogo != _jogo) return;
      _vivo.alcanca(_fase, jogo.lagoa);
      _capiReage.metaInicial(_faltaNaMeta);
      setState(() => _carregado = true);
      final demo = widget.fimDeDemonstracao;
      if (demo != null && !_ofertou && _resultado == null && !_continuou) {
        widget.preparaDemonstracao?.call(_fase, jogo.lagoa);
        _fim(demo);
      }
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
    _capiFimDaJogada();
    if (_carregado) {
      _vivo.acerta(
        _fase,
        _jogo.lagoa,
        anima: Kit.anima(context),
        segura: _segura,
      );
    }
    setState(() {});
  }

  /// A jogada (ou a festa de bônus) ainda está acontecendo: mais voos podem
  /// chegar, então o placar segura os números.
  bool get _segura => _jogo.ocupado || _festa;

  /// Festa de bônus da vitória: as jogadas que sobraram descem na tela.
  bool get _festa => _carregado && _jogo.restantesNaTela < _jogo.restantes;

  void _mostraIncentivo(String texto, {int ms = 2400}) {
    _timerIncentivo?.cancel();
    _incentivo = texto;
    _timerIncentivo = Timer(Duration(milliseconds: ms), () {
      if (mounted) setState(() => _incentivo = null);
    });
  }

  // -------------------------------------------------------------------------
  // Efeitos de tela
  // -------------------------------------------------------------------------

  Widget _iconeVoo(Voo v) => switch (v.tipo) {
    TipoVoo.fruta => Image.asset(
      imagemFruta(v.fruta ?? _fase.coletarTipo ?? 0),
      excludeFromSemantics: true,
    ),
    TipoVoo.filhote => Image.asset(_imgFilhote, excludeFromSemantics: true),
    TipoVoo.lodo => const IconeLodo(tamanho: 30),
    TipoVoo.tronco => const IconeTronco(tamanho: 30),
    TipoVoo.aguape => const IconeAguape(tamanho: 30),
    TipoVoo.pontos => const EstrelaCapi(tamanho: 26),
  };

  static Color _brilhoVoo(TipoVoo t) => switch (t) {
    TipoVoo.lodo || TipoVoo.aguape => const Color(0xFFB6F07A),
    TipoVoo.tronco => const Color(0xFFF6D49A),
    TipoVoo.filhote => const Color(0xFF9BE7FF),
    _ => Cores.ouro,
  };

  /// Centro do destino de [t] no placar, na tela.
  Offset? _destino(TipoVoo t) {
    final caixa = _alvos[t]?.currentContext?.findRenderObject();
    if (caixa is! RenderBox || !caixa.attached || !caixa.hasSize) return null;
    return caixa.localToGlobal(caixa.size.center(Offset.zero));
  }

  /// Algo saiu do tabuleiro e conta para o placar: voa até a ficha e só
  /// então o número avança. Sem voo possível, o placar segue o valor real.
  void _voo(Voo v) {
    if (!mounted || !_carregado || !Kit.anima(context)) return;
    final camada = _chaveCamada.currentState;
    final jogo = _chaveJogo.currentContext?.findRenderObject();
    final para = _destino(v.tipo);
    if (camada == null || jogo is! RenderBox || para == null) return;
    final vivo = _vivo, lagoa = _jogo.lagoa;
    vivo.decolou(v.tipo);
    camada.lanca(
      icone: _iconeVoo(v),
      de: jogo.localToGlobal(v.local),
      para: para,
      tamanho: v.tipo == TipoVoo.pontos ? 30 : 40,
      brilho: _brilhoVoo(v.tipo),
      aoChegar: () {
        if (!mounted || vivo != _vivo) return;
        vivo.pousou(
          v.tipo,
          v.valor,
          _fase,
          lagoa,
          anima: Kit.anima(context),
          segura: _segura,
        );
        _toques[v.tipo] = (_toques[v.tipo] ?? 0) + 1;
        _placar.value++;
      },
    );
  }

  /// Os ícones do cartão de abertura voam para as fichas do placar.
  void _voosAbertura(List<VooAbertura> voos) {
    final camada = _chaveCamada.currentState;
    if (!mounted || camada == null) return;
    for (final v in voos) {
      final para = _destino(v.tipo);
      if (para == null) continue;
      camada.lanca(
        icone: v.icone,
        de: v.de,
        para: para,
        tamanho: 42,
        brilho: _brilhoVoo(v.tipo),
        aoChegar: () {
          if (!mounted) return;
          _toques[v.tipo] = (_toques[v.tipo] ?? 0) + 1;
          _placar.value++;
        },
      );
    }
  }

  /// Golpe forte (0 a 1): clarão, soco de zoom e vibração proporcionais.
  void _impacto(double forca) {
    if (!mounted) return;
    final f = forca.clamp(0.0, 1.0);
    if (f < 0.4) {
      HapticFeedback.selectionClick();
    } else if (f < 0.7) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.mediumImpact();
    }
    if (!Kit.anima(context)) return;
    _forca = f;
    _soco.forward(from: 0);
  }

  /// Escala do soco: sobe rápido e assenta com um rebote elástico.
  double get _escalaSoco {
    final t = _soco.value;
    if (t <= 0 || t >= 1) return 1;
    return 1 + 0.018 * _forca * exp(-5 * t) * sin(3 * pi * t) / 0.45;
  }

  /// Combo grande: o Capi pula e elogia, e a borda da tela pulsa.
  /// [elogio] é a mesma palavra da faixa do tabuleiro.
  void _combo(int nivel, String elogio) {
    _capiReage.combo(nivel);
    if (!mounted || nivel < 3 || _resultado != null) return;
    setState(() {
      _corVinheta = min(nivel, 5) - 3;
      _mostraIncentivo(elogio, ms: 1400);
    });
    if (Kit.anima(context)) _vinheta.forward(from: 0);
  }

  void _comemora() => HapticFeedback.lightImpact();

  // -------------------------------------------------------------------------
  // O Capi do canto
  // -------------------------------------------------------------------------

  /// Quanto falta para a meta, somando todas; nulo na partida sem meta.
  int? get _faltaNaMeta => _fase.livre
      ? null
      : metasQueFaltaram(
          _fase,
          _jogo.lagoa,
        ).fold<int>(0, (a, m) => a + m.faltou);

  /// Do rosto do Capi até um ponto da tela, no formato do olhar.
  void _capiOlha(Offset global, void Function(double x, double y) olha) {
    final caixa = _chaveCapi.currentContext?.findRenderObject();
    if (!mounted || caixa is! RenderBox || !caixa.hasSize) return;
    final rosto = caixa.localToGlobal(
      Offset(caixa.size.width / 2, caixa.size.height * 0.25),
    );
    final d = direcaoDoOlhar(rosto, global, MediaQuery.sizeOf(context));
    olha(d.dx, d.dy);
  }

  void _capiOlhaLocal(Offset local, void Function(double x, double y) olha) {
    final jogo = _chaveJogo.currentContext?.findRenderObject();
    if (jogo is RenderBox) _capiOlha(jogo.localToGlobal(local), olha);
  }

  void _capiOlhaEstouro(Offset p) => _capiOlhaLocal(p, _capiReage.estouro);
  void _capiOlhaDica(Offset p) => _capiOlhaLocal(p, _capiReage.dica);

  void _capiDedo(PointerEvent e) => _capiOlha(e.position, _capiReage.dedo);

  /// O trio simples já ganha um sorriso; combos, especiais e resgates têm a
  /// reação deles na hora em que aparecem na tela.
  void _capiJogada(Resultado r) {
    _jogadaAberta = true;
    final simples =
        r.niveis < 2 &&
        r.passos.every(
          (p) => switch (p) {
            Limpeza() => p.criadas.isEmpty && p.disparos == 0,
            Resgate() => false,
            _ => true,
          },
        );
    if (simples) _capiReage.trioSimples();
  }

  /// Fim da jogada: humor dele, ou já a vitória ou a derrota, junto com a
  /// festa do tabuleiro.
  void _capiFimDaJogada() {
    if (!_jogadaAberta || _jogo.ocupado) return;
    _jogadaAberta = false;
    if (_fase.venceu(_jogo.lagoa)) {
      _capiReage.terminou(venceu: true);
    } else if (_jogo.restantes > 0) {
      _capiReage.fimDaJogada(restantes: _jogo.restantes, falta: _faltaNaMeta);
    } else if (!_fase.livre) {
      _capiReage.terminou(venceu: false);
    }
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
    // O placar nunca fica para trás no fim.
    _vivo.alcanca(_fase, _jogo.lagoa);
    _placar.value++;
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
    _contaRetencao(venceu);
    final v = _v;
    if (v != null) {
      v.terminaFase(
        widget.numero,
        venceu: venceu,
        restantes: _jogo.restantes,
        faltou: venceu ? 0 : quantoFaltou(_fase, _jogo.lagoa),
        estrelas: venceu ? _estrelas : 0,
        continuou: _continuou,
      );
      if (!venceu) {
        _oferta = v.ofertaDerrota(widget.numero, jaOfereceu: _ofertou);
        if (_oferta != null) {
          _ofertou = true;
          v.exibiu(_oferta!, widget.numero);
        }
      }
    }
    if (venceu || !_fase.livre) _capiReage.terminou(venceu: venceu);
    setState(() {
      _resultado = venceu;
      _confirmaSair = false;
      _preparaCartao(venceu);
    });
    if (_emModo) {
      widget.aoTerminar?.call(
        venceu,
        _jogo.lagoa.pontos,
        _jogo.lagoa.resgatados,
      );
    }
  }

  /// Conta a sequência e a Colheita da semana (só na campanha) e mostra o
  /// aviso discreto, sem esperar por ele.
  void _contaRetencao(bool venceu) {
    final conta = _emModo ? null : widget.ganchos.aoFimDaPartida;
    if (conta == null) return;
    final frutas = _frutasDaTentativa.novas(_jogo.lagoa.coletadas);
    conta(venceu: venceu, frutas: frutas).then((r) {
      if (mounted && r != null && !r.vazio) {
        setState(() => _avisoRetencao = r);
      }
    }, onError: (Object e) => debugPrint('Retenção: $e'));
  }

  /// Antes do cartão de fim, as fichas reagem: na derrota as metas que
  /// faltaram tremem vermelhas (~500 ms); na vitória os selos ✓ estalam em
  /// sequência (≤ 400 ms).
  void _preparaCartao(bool venceu) {
    _timerCartao?.cancel();
    if (!Kit.anima(context)) {
      _cartaoVisivel = true;
      return;
    }
    _cartaoVisivel = false;
    final int espera;
    if (venceu) {
      final fichas =
          metasDaFase(_fase, null).length + (_fase.metaPontos != null ? 1 : 0);
      _celebra = (_celebra ?? 0) + 1;
      espera = min(400, 160 + 80 * fichas);
    } else {
      _alerta = true;
      espera = 520;
    }
    _timerCartao = Timer(Duration(milliseconds: espera), () {
      if (mounted) setState(() => _cartaoVisivel = true);
    });
  }

  /// A derrota só vale quando o jogador desiste de continuar.
  void _contaDerrota() {
    if (_emModo || _resultado != false || _derrotaContada) return;
    _derrotaContada = true;
    _p.perdeu(widget.numero);
  }

  /// "Tentar de novo": pode passar por um intersticial antes.
  Future<void> _tentaDeNovo() async {
    if (_aguardando) return;
    final gancho = _emModo ? null : widget.ganchos.aoTentarDeNovo;
    if (gancho != null) {
      setState(() => _aguardando = true);
      try {
        await gancho(widget.numero);
      } catch (_) {
        // Anúncio que falha não pode prender o jogador na fase.
      }
      if (!mounted) return;
      setState(() => _aguardando = false);
    }
    _reinicia();
  }

  void _reinicia() {
    _contaDesistencia();
    _contaDerrota();
    setState(() {
      _resultado = null;
      _continuou = false;
      _videoUsado = false;
      _novoJogo();
    });
  }

  void _continua(int jogadas) {
    _timerCartao?.cancel();
    setState(() {
      _continuou = true;
      _resultado = null;
      _cartaoVisivel = false;
      _alerta = false;
    });
    _capiReage
      ..recomeca()
      ..metaInicial(_faltaNaMeta);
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

  /// Saiu (ou recomeçou) no meio da partida.
  void _contaDesistencia() {
    final v = _v;
    if (v == null || !_jogouAlgo) return;
    v.desistiu(widget.numero, restantes: _jogo.restantes);
  }

  /// Uma opção da oferta de derrota.
  Future<void> _escolhe(Opcao o) async {
    final v = _v;
    if (v == null || _aguardando) return;
    setState(() => _aguardando = true);
    var r = Pagamento.falhou;
    try {
      r = await v.executa(o, widget.numero);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _aguardando = false);
    switch (r) {
      case Pagamento.ok:
        _oferta = null;
        _continua(
          o == Opcao.videoJogadas
              ? Ganchos.jogadasPorVideo
              : Ganchos.jogadasPorPacote,
        );
      case Pagamento.pendente:
        ScaffoldMessenger.maybeOf(context)
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                tr(
                  'Pagamento pendente. As jogadas ficam guardadas assim que ele for aprovado.',
                ),
              ),
            ),
          );
      case Pagamento.falhou:
        break;
    }
  }

  void _recusaOferta() {
    final o = _oferta;
    if (o == null) return;
    _v?.recusou(o, widget.numero);
    setState(() => _oferta = null);
  }

  /// Sai de uma fase terminada, dando a vez ao intersticial.
  Future<void> _sai(VoidCallback destino) async {
    if (_aguardando) return;
    _contaDerrota();
    final gancho = _emModo ? null : widget.ganchos.aoSairDaFase;
    if (gancho != null) {
      setState(() => _aguardando = true);
      try {
        await gancho(widget.numero, venceu: _resultado == true);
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

  /// A ferramenta zerada vira botão de compra (só na campanha).
  bool get _vendeFerramenta =>
      widget.ganchos.reforco != null && (_v?.repoeFerramenta ?? false);

  /// Compra (ou vídeo) da ferramenta que acabou. Se deu certo, ela já fica
  /// armada para usar.
  Future<void> _repoe(Ferramenta f) async {
    final abre = widget.ganchos.reforco;
    if (abre == null || _aguardando) return;
    _aguardando = true;
    var mudou = false;
    try {
      mudou = await abre(context, f);
    } catch (e) {
      debugPrint('Reforço: $e');
    }
    if (!mounted) return;
    setState(() => _aguardando = false);
    if (mudou && _p.ferramenta(f) > 0) _alternaFerramenta(f);
  }

  void _alternaFerramenta(Ferramenta f) {
    if (!_carregado || _jogo.ocupado || _resultado != null || _abertura) {
      return;
    }
    if (_jogo.armada == f) {
      setState(() => _jogo.armada = null);
      return;
    }
    if (_p.ferramenta(f) <= 0) {
      if (_vendeFerramenta) {
        _repoe(f);
        return;
      }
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
    _contaDesistencia();
    _contaDerrota();
    _timerBanner?.cancel();
    _timerIncentivo?.cancel();
    _timerCartao?.cancel();
    _soco.dispose();
    _vinheta.dispose();
    _placar.dispose();
    _capiReage.dispose();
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
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: DecoratedBox(
                  decoration: _pilula,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 2,
                    ),
                    child: Text(
                      objetivo(_fase),
                      style: corpo(12.5).copyWith(fontWeight: FontWeight.w600),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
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

  Widget _capi(double alt) => SizedBox(
    width: alt * 0.95,
    height: alt,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        Positioned.fill(
          child: CapiReativo(key: _chaveCapi, reacoes: _capiReage),
        ),
        if (_incentivo != null)
          Positioned(
            // Ao lado da cabeça: em cima dela, tapava os olhos no pulo.
            left: alt * 0.92,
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
                vende: _vendeFerramenta,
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
        body: Stack(
          fit: StackFit.expand,
          children: [
            // O cenário leva o soco de zoom dos golpes fortes.
            AnimatedBuilder(
              animation: _soco,
              builder: (_, filho) =>
                  Transform.scale(scale: _escalaSoco, child: filho),
              child: const FundoCena(
                cena: Cena.submersa,
                child: SizedBox.shrink(),
              ),
            ),
            SafeArea(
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
                                RepaintBoundary(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _topo(baixo),
                                      SizedBox(height: baixo ? 4 : 8),
                                      _placarVivo(baixo),
                                    ],
                                  ),
                                ),
                                SizedBox(height: baixo ? 4 : 6),
                                Expanded(child: _tabuleiro()),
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
                          aoVoar: _voosAbertura,
                          aoFechar: () {
                            if (mounted) setState(() => _abertura = false);
                          },
                        ),
                      if (_aviso != null) _cartaoAviso(),
                      if (_resultado != null &&
                          _cartaoVisivel &&
                          widget.aoTerminar == null)
                        _cartaoFim(),
                      if (_avisoRetencao case final r?)
                        AvisoFimDePartida(key: ObjectKey(r), fim: r),
                      if (_confirmaSair) _cartaoSair(),
                    ],
                  );
                },
              ),
            ),
            ..._camadasDeEfeito(),
          ],
        ),
      ),
    );
  }

  /// O placar, reconstruído sozinho a cada voo que chega.
  Widget _placarVivo(bool baixo) => ValueListenableBuilder<int>(
    valueListenable: _placar,
    builder: (_, _, _) {
      final rn = _carregado ? _jogo.restantesNaTela : _fase.jogadas;
      return Semantics(
        label: objetivo(_fase),
        child: PlacarJogo(
          fase: _fase,
          lagoa: _carregado ? _jogo.lagoa : null,
          restantes: rn,
          compacto: baixo,
          festa: _festa,
          alerta: _alerta,
          celebra: _celebra,
          alvos: _alvos,
          toques: Map.of(_toques),
          atras: _carregado ? _vivo.atrasos(_fase, _jogo.lagoa) : const {},
        ),
      );
    },
  );

  /// O tabuleiro, com o soco de zoom dos golpes fortes.
  Widget _tabuleiro() => AnimatedBuilder(
    animation: _soco,
    builder: (_, filho) => Transform.scale(scale: _escalaSoco, child: filho),
    child: Semantics(
      label: tr('Lagoa: arraste uma fruta para trocar com a vizinha'),
      child: IgnorePointer(
        ignoring: _abertura,
        child: KeyedSubtree(
          key: _chaveJogo,
          // O Capi segue o dedo; o toque continua sendo do jogo.
          child: Listener(
            onPointerDown: _capiDedo,
            onPointerMove: _capiDedo,
            onPointerUp: (_) => _capiReage.soltou(),
            onPointerCancel: (_) => _capiReage.soltou(),
            child: GameWidget(key: ObjectKey(_jogo), game: _jogo),
          ),
        ),
      ),
    ),
  );

  /// Por cima de tudo e sem receber toques: batimento das últimas jogadas,
  /// vinheta dos combos, voos até o placar e o clarão dos golpes.
  List<Widget> _camadasDeEfeito() {
    final rn = _carregado ? _jogo.restantesNaTela : _fase.jogadas;
    return [
      BatimentoBorda(
        ligado:
            _carregado && _resultado == null && !_festa && rn > 0 && rn <= 3,
      ),
      RepaintBoundary(
        child: AnimatedBuilder(
          animation: _vinheta,
          builder: (_, _) {
            if (!_vinheta.isAnimating) return const SizedBox.shrink();
            return IgnorePointer(
              child: Opacity(
                opacity: sin(_vinheta.value * pi),
                child: DecoratedBox(decoration: vinhetasCombo[_corVinheta]),
              ),
            );
          },
        ),
      ),
      CamadaVoo(key: _chaveCamada),
      RepaintBoundary(
        child: AnimatedBuilder(
          animation: _soco,
          builder: (_, _) {
            final t = _soco.value / 0.846;
            if (!_soco.isAnimating || t >= 1) return const SizedBox.shrink();
            final a = (0.10 + 0.25 * _forca) * (1 - t);
            return IgnorePointer(
              child: ColoredBox(color: Colors.white.withValues(alpha: a)),
            );
          },
        ),
      ),
    ];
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
    final v = _v;
    final video = g.videoContinuar, pacote = g.comprarContinuar;
    // Com as vendas ligadas, quem decide é o motor de ofertas.
    final ofertas = !venceu && !_emModo && v == null;
    final oferta = _oferta;
    final quase = !venceu && faltouPoucoNaFase(_fase, _jogo.lagoa);
    return CartaoFim(
      quase: quase,
      chamada: quase && oferta != null
          ? chamadaDaDerrota(_fase, _jogo.lagoa)
          : null,
      oferta: !venceu && oferta != null && v != null
          ? PainelOferta(
              oferta: oferta,
              preco: v.preco,
              guardadas: v.guardadas,
              aguardando: _aguardando,
              aoEscolher: _escolhe,
              aoRecusar: _recusaOferta,
            )
          : null,
      aoDesafiar: venceu && !_emModo && widget.numero >= Recursos.faseDuelo
          ? g.desafiarAmigo
          : null,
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
      aoTentar: _emModo ? null : _tentaDeNovo,
      rotuloSair: _emModo ? tr('Sair') : tr('Mapa'),
      aoSair: () => _sai(() => Navigator.of(context).pop()),
    );
  }
}

/// Quanto faltou na primeira meta não cumprida (pontos, filhotes, casas de
/// lodo ou frutas), para o registro.
int quantoFaltou(Fase f, Lagoa l) {
  final mp = f.metaPontos;
  if (mp != null && l.pontos < mp) return mp - l.pontos;
  final mf = f.metaFilhotes;
  if (mf != null && l.resgatados < mf) return mf - l.resgatados;
  if (f.limparLodo && l.lodoRestante > 0) return l.lodoRestante;
  if (f.quebrarTroncos && l.troncosRestantes > 0) return l.troncosRestantes;
  if (f.limparAguape && l.aguapeRestante > 0) return l.aguapeRestante;
  final tipo = f.coletarTipo;
  if (tipo != null) {
    final n = f.coletarQtd! - l.coletadas[tipo];
    if (n > 0) return n;
  }
  return 0;
}

/// Cada meta não cumprida: quanto faltou e o tamanho dela.
List<({int faltou, int meta})> metasQueFaltaram(Fase f, Lagoa l) {
  final out = <({int faltou, int meta})>[];
  final mp = f.metaPontos;
  if (mp != null && l.pontos < mp) out.add((faltou: mp - l.pontos, meta: mp));
  final mf = f.metaFilhotes;
  if (mf != null && l.resgatados < mf) {
    out.add((faltou: mf - l.resgatados, meta: mf));
  }
  if (f.limparLodo && l.lodoRestante > 0) {
    out.add((faltou: l.lodoRestante, meta: f.config.lodo.length));
  }
  if (f.quebrarTroncos && l.troncosRestantes > 0) {
    out.add((faltou: l.troncosRestantes, meta: f.config.troncos.length));
  }
  if (f.limparAguape && l.aguapeRestante > 0) {
    out.add((
      faltou: l.aguapeRestante,
      meta: max(f.config.aguape.length, l.aguapeRestante),
    ));
  }
  final tipo = f.coletarTipo;
  if (tipo != null) {
    final n = f.coletarQtd! - l.coletadas[tipo];
    if (n > 0) out.add((faltou: n, meta: f.coletarQtd!));
  }
  return out;
}

/// Faltou pouco de verdade: uma meta só, e perto dela
/// ([MotorOfertas.faltouPouco]).
bool faltouPoucoNaFase(Fase f, Lagoa l) {
  final m = metasQueFaltaram(f, l);
  return m.length == 1 &&
      MotorOfertas.faltouPouco(faltou: m.single.faltou, meta: m.single.meta);
}

/// A frase grande da derrota com oferta, com o número real que faltou. Só
/// usada quando [faltouPoucoNaFase].
String chamadaDaDerrota(Fase f, Lagoa l) {
  final faltas = <String>[];
  final mp = f.metaPontos;
  if (mp != null && l.pontos < mp) {
    faltas.add(tr('Faltaram só {n} pontos!', {'n': milhar(mp - l.pontos)}));
  }
  final mf = f.metaFilhotes;
  if (mf != null && l.resgatados < mf) {
    final n = mf - l.resgatados;
    faltas.add(
      n == 1
          ? tr('Faltou só 1 filhote!')
          : tr('Faltaram só {n} filhotes!', {'n': n}),
    );
  }
  if (f.limparLodo && l.lodoRestante > 0) {
    final n = l.lodoRestante;
    faltas.add(
      n == 1
          ? tr('Faltou só 1 casa de lodo!')
          : tr('Faltaram só {n} casas de lodo!', {'n': n}),
    );
  }
  if (f.quebrarTroncos && l.troncosRestantes > 0) {
    final n = l.troncosRestantes;
    faltas.add(
      n == 1
          ? tr('Faltou só 1 tronco!')
          : tr('Faltaram só {n} troncos!', {'n': n}),
    );
  }
  if (f.limparAguape && l.aguapeRestante > 0) {
    final n = l.aguapeRestante;
    faltas.add(
      n == 1
          ? tr('Faltou só 1 aguapé!')
          : tr('Faltaram só {n} aguapés!', {'n': n}),
    );
  }
  final tipo = f.coletarTipo;
  if (tipo != null) {
    final n = f.coletarQtd! - l.coletadas[tipo];
    if (n > 0) {
      faltas.add(
        n == 1
            ? tr('Faltou só 1 {fruta}!', {'fruta': tr(_frutaSingular[tipo])})
            : tr('Faltaram só {n} {fruta}!', {
                'n': n,
                'fruta': tr(_nomesFruta[tipo]),
              }),
      );
    }
  }
  return faltas.length == 1 ? faltas.single : tr('Continue de onde parou!');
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
  if (f.quebrarTroncos && l.troncosRestantes > 0) {
    final n = l.troncosRestantes;
    out.add(
      Falta(
        n == 1 ? tr('Faltou 1 tronco') : tr('Faltaram {n} troncos', {'n': n}),
        icone: const IconeTronco(tamanho: 30),
      ),
    );
  }
  if (f.limparAguape && l.aguapeRestante > 0) {
    final n = l.aguapeRestante;
    out.add(
      Falta(
        n == 1 ? tr('Faltou 1 aguapé') : tr('Faltaram {n} aguapés', {'n': n}),
        icone: const IconeAguape(tamanho: 30),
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
