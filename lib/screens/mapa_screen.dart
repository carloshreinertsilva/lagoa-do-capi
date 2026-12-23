import 'dart:math';

import 'package:flutter/material.dart';

import '../ads/ganchos_do_app.dart';
import '../core/fases.dart';
import '../core/lagoa.dart' show Ferramenta;
import '../core/missoes.dart';
import '../l10n/idioma.dart';
import '../ofertas/motor_ofertas.dart';
import '../recursos.dart';
import '../retencao/faixa_mapa.dart';
import '../services/progresso.dart';
import '../services/sons.dart';
import '../ui/ambiente.dart';
import '../ui/kit.dart';
import '../ui/palette.dart';
import '../ui/pilha_capi.dart';
import '../ui/trilha_mapa.dart';
import 'jogo/hud_jogo.dart' show IconeAguape, IconeTronco;
import 'jogo_screen.dart';
import 'missoes_sheet.dart';
import 'ofertas_telas.dart';
import 'rotas.dart';

const _frutas = ['acerola', 'caju', 'jabuticaba', 'limao', 'coco'];

/// Roteiro da comemoração de avanço, em frações do controlador da festa.
abstract final class _Roteiro {
  static const duracao = Duration(milliseconds: 1650);

  /// O nó vencido dá um pop com anel.
  static const pop = (0.0, 0.22);

  /// A medalha de prêmio gira e voa para o canto.
  static const medalha = (0.0, 0.38);

  /// Cada estrela cai do alto e carimba no arco do nó vencido.
  static const voo = 0.15;
  static double estrelaSai(int i) => 0.03 + 0.09 * i;
  static double estrelaPousa(int i) => estrelaSai(i) + voo;

  /// As pedrinhas até o próximo nó viram ouro, uma a uma.
  static const caminho = (0.34, 0.58);

  /// O cadeado balança, abre e cai girando.
  static const treme = (0.46, 0.6);
  static const cai = (0.6, 0.78);

  /// O nó seguinte vira ouro com pop e brilho.
  static const popOuro = (0.62, 0.76);

  /// O Capi salta em arco e, ao pousar, a vitória-régia ondula.
  static const pulo = (0.58, 0.84);
  static const onda = (0.84, 1.0);
}

/// Fração de [t] dentro do trecho [f], de 0 a 1.
double _em(double t, (double, double) f) =>
    ((t - f.$1) / (f.$2 - f.$1)).clamp(0.0, 1.0);

/// O caminho das fases: uma trilha de pedrinhas na lagoa, de baixo para
/// cima, com o Capi pulando na fase atual.
class MapaScreen extends StatefulWidget {
  const MapaScreen({super.key, required this.dados});
  final DadosApp dados;

  @override
  State<MapaScreen> createState() => _MapaScreenState();
}

class _MapaScreenState extends State<MapaScreen> with TickerProviderStateMixin {
  static const _h = alturaItemMapa;

  /// Folga em cima e embaixo da lista.
  static const _margem = 36.0;
  static const _capiAlt = 58.0;

  late final ScrollController _rolagem;

  /// Comemoração de avanço depois de vencer uma fase (ver [_Roteiro]).
  late final AnimationController _festa =
      AnimationController(vsync: this, duration: _Roteiro.duracao)
        ..addListener(_somDaFesta)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed && _emFesta && mounted) {
            setState(() => _emFesta = false);
          }
        });
  bool _emFesta = false;

  /// Fase vencida na comemoração, estrelas dela, sons já tocados e o
  /// prêmio que ela deu.
  int _venceu = 0, _estFesta = 0, _sons = 0;
  Ferramenta? _premioFesta;

  /// Pulinho de chegada ao abrir o mapa.
  late final AnimationController _chega = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  AnimationController? _quica;

  /// Onde o Capi está (ou para onde está indo) e de onde saiu.
  late int _noCapi;
  int _deCapi = 1;
  double _alturaVista = 0;

  /// Fase do cartão de pré-fase aberto, se houver.
  int? _preFase;

  Progresso get _p => widget.dados.progresso;
  int get _atual => min(_p.liberada, Fases.total);

  @override
  void initState() {
    super.initState();
    _noCapi = _atual;
    _deCapi = _noCapi;
    // Estimativa até a primeira medida; depois centraliza de verdade.
    _rolagem = ScrollController(
      initialScrollOffset: max(0, _centro(_noCapi) - 300),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _centraliza(_noCapi));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final anima = Kit.anima(context);
    if (anima && _quica == null) {
      _quica = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 820),
      )..repeat();
      _chega.forward(from: 0);
    } else if (!anima && _quica != null) {
      _quica!.dispose();
      _quica = null;
    }
    // Volta de uma partida: se uma fase nova abriu, comemora o avanço.
    // O mapa volta a ser a rota do topo (e o TickerMode é ligado de novo).
    final visivel =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    if (visivel) _confereAvanco();
  }

  void _confereAvanco() {
    final atual = _atual;
    if (atual == _noCapi) return;
    if (atual > _noCapi && Kit.anima(context)) {
      _deCapi = _noCapi;
      _noCapi = atual;
      _venceu = atual - 1;
      _estFesta = _p.estrelas(_venceu).clamp(0, 3);
      _premioFesta = Fases.premio(_venceu);
      _sons = 0;
      _emFesta = true;
      _festa.value = 0;
      _iniciaFesta();
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _centraliza(atual - 0.5, animado: true),
      );
    } else {
      _noCapi = atual;
      _deCapi = atual;
    }
  }

  /// Começa a festa quando a partida termina de sair da frente (a rota de
  /// cima ainda some em fade quando o mapa volta a ser o topo).
  void _iniciaFesta() {
    final sec = ModalRoute.of(context)?.secondaryAnimation;
    if (sec == null || sec.isDismissed) {
      _festa.forward(from: 0);
      return;
    }
    void ouve(AnimationStatus s) {
      if (!s.isDismissed) return;
      sec.removeStatusListener(ouve);
      if (mounted && _emFesta && _festa.value == 0) _festa.forward(from: 0);
    }

    sec.addStatusListener(ouve);
  }

  /// Toca o "plim" de cada estrela quando ela carimba no arco.
  void _somDaFesta() {
    final t = _festa.value;
    while (_sons < _estFesta && t >= _Roteiro.estrelaPousa(_sons)) {
      _sons++;
      Sons.toca('estrela.wav', volume: 0.7);
    }
  }

  /// Um toque pula a comemoração: vai direto ao estado final.
  void _pulaFesta() {
    if (!_emFesta) return;
    _sons = 3;
    _festa.value = 1;
  }

  @override
  void dispose() {
    _rolagem.dispose();
    _festa.dispose();
    _chega.dispose();
    _quica?.dispose();
    super.dispose();
  }

  /// Posição do centro do nó [n] na rolagem (medida a partir de baixo).
  double _centro(num n) => _margem + (n - 1) * _h + _h / 2;

  /// Centro do nó [n] na vista, já descontada a rolagem.
  double _yNaVista(num n) {
    final rolado = _rolagem.hasClients
        ? _rolagem.offset
        : _rolagem.initialScrollOffset;
    return _alturaVista - (_centro(n) - rolado);
  }

  void _centraliza(num n, {bool animado = false}) {
    if (!mounted || !_rolagem.hasClients) return;
    final pos = _rolagem.position;
    final alvo = (_centro(n) - pos.viewportDimension / 2).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    if (animado) {
      _rolagem.animateTo(
        alvo,
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _rolagem.jumpTo(alvo);
    }
  }

  void _abre(int n) {
    Navigator.of(context)
        .push(
          rotaCapi<void>(
            (_) => JogoScreen(
              numero: n,
              progresso: _p,
              ganchos: ganchosDoApp(context, widget.dados),
            ),
          ),
        )
        .then((_) {
          if (!mounted) return;
          _confereAvanco();
          setState(() {});
        });
  }

  /// Abre o cartão de pré-fase (nó vencido, nó atual, balão ou rodapé).
  void _mostraPreFase(int n) {
    if (n > _p.liberada || n > Fases.total) return;
    _pulaFesta();
    final v = widget.dados.vendas;
    final oferta = _p.estrelas(n) > 0 ? null : v?.ofertaPreFase(n);
    if (oferta != null) v!.exibiu(oferta, n);
    setState(() {
      _preFase = n;
      _ofertaPre = oferta;
    });
  }

  /// Oferta de reforço da pré-fase aberta (só fase difícil ainda não vencida).
  Oferta? _ofertaPre;

  void _fechaPreFase() => setState(() {
    final o = _ofertaPre, n = _preFase;
    // Fechar o cartão sem escolher conta como recusa.
    if (o != null && n != null) widget.dados.vendas?.recusou(o, n);
    _preFase = null;
    _ofertaPre = null;
  });

  void _abreMissoes() =>
      mostraMissoes(context, _p).then((_) => mounted ? setState(() {}) : null);

  @override
  Widget build(BuildContext context) {
    final pre = _preFase;
    return PopScope(
      canPop: pre == null,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu && _preFase != null) _fechaPreFase();
      },
      child: Scaffold(
        backgroundColor: Cores.fundoBase,
        body: FundoCena(
          cena: Cena.lagoa,
          escurecer: 0.12,
          child: AmbienteLagoa(
            child: Stack(
              fit: StackFit.expand,
              children: [
                SafeArea(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: larguraMaxTrilha,
                      ),
                      child: ListenableBuilder(
                        listenable: _p,
                        builder: (context, _) => Column(
                          children: [
                            _cabecalho(),
                            if (widget.dados.retencao case final r?)
                              FaixaRetencao(retencao: r),
                            if (Recursos.missoes && _p.missoesLiberadas)
                              _fichaMissoes(),
                            Expanded(child: _trilha()),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                              child: BotaoCapi(
                                texto:
                                    '${tr('Jogar')} · ${tr('Fase {n}', {'n': _atual})}',
                                rotulo:
                                    '${tr('Jogar')} ${tr('Fase {n}', {'n': _atual})}',
                                icone: Icons.play_arrow_rounded,
                                altura: 62,
                                tamanhoTexto: 26,
                                pulsar: true,
                                aoTocar: () => _mostraPreFase(_atual),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (pre != null) veu(child: _cartaoPreFase(pre)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cabecalho() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
    child: Row(
      children: [
        if (Navigator.of(context).canPop()) ...[
          BotaoRedondo(
            icone: Icons.arrow_back_rounded,
            rotulo: tr('Voltar'),
            tamanho: 44,
            aoTocar: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 10),
        ],
        const Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: TextoContorno(
              'CapiMatch!',
              tamanho: 30,
              cor: Color(0xFFFFF3CF),
              maxLinhas: 1,
            ),
          ),
        ),
        if (widget.dados.dinheiro != null) ...[
          const SizedBox(width: 8),
          BotaoRedondo(
            icone: Icons.storefront_rounded,
            rotulo: tr('Loja'),
            estilo: EstiloBotao.verde,
            tamanho: 50,
            aoTocar: () =>
                Rotas.abre(context, Rotas.loja, widget.dados).then((_) {
                  if (mounted) setState(() {});
                }),
          ),
        ],
        // As estrelas são só a nota de cada fase: não há saldo no topo.
        if (_p.liberada >= Recursos.faseDesafio) ...[
          const SizedBox(width: 8),
          Pulsando(
            child: BotaoRedondo(
              icone: Icons.event_available_rounded,
              rotulo: tr('Desafio do dia'),
              estilo: EstiloBotao.ouro,
              tamanho: 50,
              aoTocar: () =>
                  Rotas.abre(context, Rotas.desafio, widget.dados).then((_) {
                    if (mounted) setState(() {});
                  }),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _fichaMissoes() {
    final e = _p.missoes();
    final seq = e.sequenciaEm(indiceDia(DateTime.now()));
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
      child: Semantics(
        button: true,
        excludeSemantics: true,
        label: tr('Missões de hoje: {a} de 3. Sequência: {n}', {
          'a': e.concluidas,
          'n': textoDias(seq),
        }),
        onTap: _abreMissoes,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _abreMissoes,
          child: PainelCapi(
            raio: 18,
            padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
            child: Row(
              children: [
                const IconeFogo(tamanho: 26),
                const SizedBox(width: 4),
                TextoContorno(textoDias(seq), tamanho: 17, maxLinhas: 1),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${tr('Missões de hoje')} ${e.concluidas}/3',
                    style: corpo(14),
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                for (var i = 0; i < 3; i++)
                  Container(
                    width: 11,
                    height: 11,
                    margin: const EdgeInsets.only(left: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < e.concluidas
                          ? Cores.ouro
                          : Cores.contorno.withValues(alpha: 0.6),
                      border: Border.all(
                        color: i < e.concluidas
                            ? Colors.white
                            : Cores.borda.withValues(alpha: 0.6),
                        width: 1.5,
                      ),
                    ),
                  ),
                const Icon(Icons.chevron_right_rounded, color: Cores.suave),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _trilha() => LayoutBuilder(
    builder: (context, cons) {
      _alturaVista = cons.maxHeight;
      final largura = cons.maxWidth;
      final liberada = _p.liberada;
      final atual = _atual;
      return ClipRect(
        child: Stack(
          children: [
            ListView.builder(
              controller: _rolagem,
              reverse: true,
              padding: const EdgeInsets.symmetric(vertical: _margem),
              itemExtent: _h,
              itemCount: Fases.total,
              itemBuilder: (_, i) =>
                  _itemOuFesta(i + 1, atual, liberada, largura),
            ),
            if (_emFesta) _camadaFesta(largura),
            _capi(largura),
            _balao(largura),
            if (_emFesta)
              Positioned.fill(
                child: Semantics(
                  button: true,
                  label: tr('Pular comemoração'),
                  excludeSemantics: true,
                  onTap: _pulaFesta,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _pulaFesta,
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  /// Só os dois nós da comemoração redesenham a cada quadro.
  Widget _itemOuFesta(int n, int atual, int liberada, double largura) {
    if (_emFesta && (n == _venceu || n == _venceu + 1)) {
      return AnimatedBuilder(
        animation: _festa,
        builder: (_, _) =>
            _item(n, atual, liberada, largura, festa: _festa.value),
      );
    }
    return _item(n, atual, liberada, largura);
  }

  Widget _item(
    int n,
    int atual,
    int liberada,
    double largura, {
    double? festa,
  }) {
    final real = n == atual && n >= liberada
        ? EstadoNo.atual
        : (n > liberada ? EstadoNo.bloqueada : EstadoNo.vencida);
    final est = _p.estrelas(n);
    var estado = real;
    var estrelasVistas = est;
    var cadeado = true;
    var escala = 1.0;
    int? ligacao;
    var acende = 1.0;
    if (festa != null) {
      ligacao = _venceu;
      acende = _em(festa, _Roteiro.caminho);
      if (n == _venceu) {
        estrelasVistas = 0;
        for (var i = 0; i < min(est, 3); i++) {
          if (festa >= _Roteiro.estrelaPousa(i)) estrelasVistas++;
        }
        escala = 1 + 0.18 * sin(pi * _em(festa, _Roteiro.pop));
      } else if (festa < _Roteiro.popOuro.$1) {
        estado = EstadoNo.bloqueada;
        cadeado = false;
      } else {
        // Cresce do tamanho do nó bloqueado, passa um pouco e assenta.
        final k = _em(festa, _Roteiro.popOuro);
        const de = 62 / 84;
        escala = k < 0.55
            ? de + (1.14 - de) * Curves.easeOut.transform(k / 0.55)
            : 1.14 - 0.14 * Curves.easeInOut.transform((k - 0.55) / 0.45);
      }
    }
    final tam = NoFase.tamanho(estado);
    final x = xDoNo(n, largura);
    final c = _h / 2;
    final placa = n % 10 == 1;
    final premio = Fases.premio(n);
    final lado = xLivre(n, largura);
    final premioX = x + (x > largura / 2 ? -1 : 1) * (tam / 2 + 26);
    Widget no = NoFase(
      numero: n,
      estado: estado,
      estrelas: est,
      cadeado: cadeado,
      selo: estado == EstadoNo.vencida ? null : _seloTipo(n),
      rotulo: real == EstadoNo.bloqueada
          ? tr('Fase {n}, bloqueada', {'n': n})
          : tr('Fase {n}, {e} de 3 estrelas', {'n': n, 'e': est}),
      aoTocar: () => _mostraPreFase(n),
    );
    if (festa != null) no = Transform.scale(scale: escala, child: no);
    return RepaintBoundary(
      child: CustomPaint(
        painter: TrechoTrilhaPainter(
          n: n,
          total: Fases.total,
          liberada: liberada,
          tamNo: tam,
          decorar: !placa,
          ligacaoAcesa: ligacao,
          acende: acende,
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (placa)
              Positioned(
                left: lado - 70,
                width: 140,
                top: c - 22,
                child: Center(
                  child: PlacaTrecho(
                    texto: tr('Fases {a}–{b}', {
                      'a': n,
                      'b': min(n + 9, Fases.total),
                    }),
                  ),
                ),
              ),
            if (premio != null && n >= liberada)
              Positioned(
                left: premioX - 20,
                top: c - 44,
                child: ExcludeSemantics(
                  child: Flutuar(
                    amplitude: 4,
                    periodo: const Duration(milliseconds: 1800),
                    child: _Medalha(asset: assetFerramenta(premio)),
                  ),
                ),
              ),
            Positioned(left: x - tam / 2, top: c - tam / 2, child: no),
            if (estado != EstadoNo.vencida && _dificil(n))
              Positioned(
                left: x - 40,
                width: 80,
                top: c + tam / 2 - 8,
                child: const Center(
                  child: FittedBox(fit: BoxFit.scaleDown, child: SeloDificil()),
                ),
              ),
            if (estado == EstadoNo.vencida)
              Positioned(
                left: x - 19 * 3.1 / 2,
                top: c + tam / 2 - 6,
                child: ExcludeSemantics(
                  child: ArcoEstrelas(estrelas: estrelasVistas),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static bool _dificil(int n) =>
      Fases.numero(n).dificuldade == Dificuldade.dificil;

  /// Iconezinho do objetivo da fase: aguapé, tronco, filhote, lodo ou a
  /// fruta a colher.
  Widget? _seloTipo(int n) {
    final f = Fases.numero(n);
    final Widget dentro;
    if (f.limparAguape) {
      dentro = const IconeAguape(tamanho: 21);
    } else if (f.quebrarTroncos) {
      dentro = const IconeTronco(tamanho: 21);
    } else if (f.metaFilhotes != null) {
      dentro = Image.asset('assets/capi/filhote.webp', height: 19);
    } else if (f.limparLodo) {
      dentro = const Icon(
        Icons.blur_circular_rounded,
        size: 19,
        color: Color(0xFF7A5A2A),
      );
    } else if (f.coletarTipo != null) {
      dentro = Image.asset(
        'assets/frutas/${_frutas[f.coletarTipo! % _frutas.length]}.webp',
        height: 19,
      );
    } else {
      return null;
    }
    return ExcludeSemantics(
      child: Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          border: Border.all(color: Cores.contorno, width: 1.5),
          boxShadow: const [
            BoxShadow(color: Color(0x550B2A5C), offset: Offset(0, 2)),
          ],
        ),
        child: dentro,
      ),
    );
  }

  /// Estrelas voando, cadeado caindo, medalha indo embora e os anéis da
  /// comemoração, por cima da lista e sob o Capi.
  Widget _camadaFesta(double largura) => Positioned.fill(
    child: IgnorePointer(
      child: AnimatedBuilder(
        animation: Listenable.merge([_festa, _rolagem]),
        builder: (_, _) {
          final t = _festa.value;
          final xv = xDoNo(_venceu, largura), yv = _yNaVista(_venceu);
          final xs = xDoNo(_venceu + 1, largura), ys = _yNaVista(_venceu + 1);
          final filhos = <Widget>[
            Positioned.fill(
              child: CustomPaint(
                painter: _AneisFesta(
                  t: t,
                  vencido: Offset(xv, yv),
                  seguinte: Offset(xs, ys),
                  estrelas: _estFesta,
                  destinoEstrela: (i) => _destinoEstrela(i, xv, yv),
                ),
              ),
            ),
          ];
          // Medalha do prêmio: um giro no lugar e voo para o canto.
          final premio = _premioFesta;
          if (premio != null && t < _Roteiro.medalha.$2) {
            final k = _em(t, _Roteiro.medalha);
            final ox =
                xv +
                (xv > largura / 2 ? -1 : 1) *
                    (NoFase.tamanho(EstadoNo.atual) / 2 + 26);
            final oy = yv - 24;
            final voo = Curves.easeInCubic.transform(
              ((k - 0.4) / 0.6).clamp(0.0, 1.0),
            );
            final px = ox + (largura - 30 - ox) * voo;
            final py = oy + (6 - oy) * voo;
            filhos.add(
              Positioned(
                left: px - 20,
                top: py - 20,
                child: Opacity(
                  opacity: (1 - voo * voo).clamp(0.0, 1.0),
                  child: Transform.rotate(
                    angle:
                        Curves.easeInOut.transform(min(1, k / 0.45)) * pi * 2,
                    child: Transform.scale(
                      scale: 1 + 0.25 * sin(min(1, k / 0.45) * pi) - 0.45 * voo,
                      child: _Medalha(asset: assetFerramenta(premio)),
                    ),
                  ),
                ),
              ),
            );
          }
          // Estrelas: caem do alto da tela e carimbam no arco.
          for (var i = 0; i < _estFesta; i++) {
            final k = (t - _Roteiro.estrelaSai(i)) / _Roteiro.voo;
            if (k <= 0 || k >= 1.3) continue;
            final destino = _destinoEstrela(i, xv, yv);
            final double x, y, tam, giro;
            if (k < 1) {
              final e = Curves.easeIn.transform(k);
              final origem = Offset(largura / 2 + (i - 1) * 70, -40);
              x = origem.dx + (destino.dx - origem.dx) * e;
              y = origem.dy + (destino.dy - origem.dy) * e;
              tam = 46 - 18 * e;
              giro = (1 - e) * pi * 1.5 + (i - 1) * 0.3;
            } else {
              // Carimbo: chega grande e assenta no tamanho do arco.
              final u = (k - 1) / 0.3;
              x = destino.dx;
              y = destino.dy;
              tam = 19 * (1.5 - 0.5 * Curves.easeOut.transform(u));
              giro = (i - 1) * 0.3;
            }
            filhos.add(
              Positioned(
                left: x - tam / 2,
                top: y - tam / 2,
                child: Transform.rotate(
                  angle: giro,
                  child: EstrelaCapi(tamanho: tam),
                ),
              ),
            );
          }
          // Cadeado do próximo nó: parado, balança, abre e cai girando.
          if (t < _Roteiro.cai.$2) {
            final tr0 = _em(t, _Roteiro.treme);
            final queda = _em(t, _Roteiro.cai);
            const base = 62.0;
            final cx = xs - base / 2 + base + 5 - 12;
            final cy = ys - base / 2 + base + 5 + 3 - 12;
            final balanca = t >= _Roteiro.treme.$1 && t < _Roteiro.cai.$1
                ? sin(tr0 * pi * 6) * 0.45 * (1 - tr0 * 0.4)
                : 0.0;
            final cresce = 1 + 0.45 * sin(min(1, tr0 * 2) * pi / 2);
            filhos.add(
              Positioned(
                left: cx - 12,
                top: cy - 12 - 22 * sin(queda * pi * 0.6) + 70 * queda * queda,
                child: Opacity(
                  opacity: (1 - queda).clamp(0.0, 1.0),
                  child: Transform.rotate(
                    angle: balanca + queda * pi * 1.6,
                    child: Transform.scale(
                      scale: cresce,
                      child: SeloCadeado(aberto: t >= _Roteiro.cai.$1),
                    ),
                  ),
                ),
              ),
            );
          }
          return Stack(clipBehavior: Clip.none, children: filhos);
        },
      ),
    ),
  );

  /// Centro da estrela [i] do arco sob o nó vencido (ver [ArcoEstrelas]).
  Offset _destinoEstrela(int i, double xv, double yv) {
    const t = 19.0;
    final tam = NoFase.tamanho(EstadoNo.vencida);
    return Offset(
      xv - t * 3.1 / 2 + i * t * 1.05 + t / 2,
      yv + tam / 2 - 6 + (i == 1 ? t * 0.3 : 0) + t / 2,
    );
  }

  /// Topo do Capi (em pé sobre o nó) na vista.
  ({double x, double y, double achata}) _posCapi(double largura) {
    final t = _festa.value;
    final antes = _emFesta && t <= _Roteiro.pulo.$1;
    final pulando = _emFesta && !antes && t < _Roteiro.pulo.$2;
    final k = Curves.easeInOut.transform(_em(t, _Roteiro.pulo));
    final de = antes || pulando ? _deCapi : _noCapi;
    final x0 = xDoNo(de, largura), x1 = xDoNo(_noCapi, largura);
    final y0 = _yNaVista(de), y1 = _yNaVista(_noCapi);
    final f = pulando ? k : (antes ? 0.0 : 1.0);
    var x = x0 + (x1 - x0) * f;
    var y = y0 + (y1 - y0) * f;
    // Altura do nó sob os pés: o vencido é menor que o atual.
    final topo0 = antes || pulando
        ? NoFase.tamanho(EstadoNo.vencida) / 2
        : NoFase.tamanho(EstadoNo.atual) / 2;
    final topo1 = NoFase.tamanho(EstadoNo.atual) / 2;
    final topoNo = topo0 + (topo1 - topo0) * f;
    if (pulando) y -= sin(k * pi) * 58;
    // Quique parado sobre o nó; achata ao pousar do salto.
    var achata = 1.0;
    final quica = _quica;
    if (quica != null && !pulando) {
      final q = quica.value;
      final s = sin(q * pi);
      y -= s * s * 10;
      if (q > 0.9 || q < 0.06) achata = 0.9;
    }
    if (_emFesta && t >= _Roteiro.pulo.$2 && t < _Roteiro.pulo.$2 + 0.06) {
      achata = 0.82;
    }
    // Chegada: cai do alto com um quique.
    if (_chega.isAnimating) {
      y -= (1 - Curves.bounceOut.transform(_chega.value)) * 90;
    }
    x -= _capiAlt * 616 / 720 / 2;
    y -= topoNo + _capiAlt - 18;
    return (x: x, y: y, achata: achata);
  }

  /// O Capi por cima da lista, sempre sobre o nó atual: quica, chega com um
  /// pulo e salta até a fase nova na comemoração.
  Widget _capi(double largura) {
    final quica = _quica;
    return AnimatedBuilder(
      animation: Listenable.merge([_rolagem, _festa, _chega, ?quica]),
      builder: (_, filho) {
        final p = _posCapi(largura);
        final caindo = _chega.isAnimating;
        return Positioned(
          left: p.x,
          top: p.y,
          child: Opacity(
            opacity: caindo ? _chega.value.clamp(0.0, 1.0) : 1,
            child: Transform.scale(
              scaleY: p.achata,
              scaleX: 2 - p.achata,
              alignment: Alignment.bottomCenter,
              child: filho,
            ),
          ),
        );
      },
      child: IgnorePointer(
        child: RepaintBoundary(
          child: Image.asset(
            assetCapiFeliz,
            height: _capiAlt,
            gaplessPlayback: true,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }

  /// Balão "Jogar" quicando ao lado do Capi; abre o cartão da fase atual.
  Widget _balao(double largura) {
    final quica = _quica;
    // Fica ao lado do Capi, do lado oposto ao próximo nó (acima dele o
    // balão taparia a fase seguinte).
    final xNo = xDoNo(_noCapi, largura);
    final proximo = _noCapi < Fases.total
        ? xDoNo(_noCapi + 1, largura)
        : xNo + 1;
    final ladoLivreAEsquerda = proximo >= xNo;
    const w = _BalaoJogar.largura, h = _BalaoJogar.altura;
    const afastaDoCapi = _capiAlt * 616 / 720 / 2 + w / 2 - 2;
    final folga = ladoLivreAEsquerda ? xNo : largura - xNo;
    // Com a fase na beirada, o balão não cabe ali sem tapar o Capi: passa
    // para o outro lado, na altura do número (mais acima fica a próxima fase).
    final cabe = folga >= afastaDoCapi + w / 2 + 2;
    final aEsquerda = cabe == ladoLivreAEsquerda;
    final raioNo = NoFase.tamanho(EstadoNo.atual) / 2;
    final afasta = cabe ? afastaDoCapi : raioNo + w / 2 + 3;
    final cx = xNo + (aEsquerda ? -afasta : afasta);
    // Na altura da cabeça do Capi (à esquerda, um pouco abaixo, para não
    // encostar na próxima fase) ou, sem espaço, ao lado do número e abaixo da
    // plaquinha do trecho.
    final dy = cabe
        ? -raioNo - _capiAlt + 18 + (aEsquerda ? 14 : 4)
        : (_noCapi % 10 == 1 ? 30.0 : 6.0);
    return AnimatedBuilder(
      animation: Listenable.merge([_rolagem, _festa, _chega, ?quica]),
      builder: (_, filho) {
        if (_emFesta && _festa.value < 0.9) {
          return const Positioned(left: 0, top: 0, child: SizedBox.shrink());
        }
        final y = _yNaVista(_noCapi) + dy;
        final q = quica?.value ?? 0;
        final sobe = sin(((q + 0.3) % 1) * pi);
        final aparece = _emFesta
            ? ((_festa.value - 0.9) / 0.1).clamp(0.0, 1.0)
            : (_chega.isAnimating ? _chega.value : 1.0);
        return Positioned(
          left: cx - w / 2,
          top: y - sobe * sobe * 5,
          width: w,
          height: h,
          child: Opacity(
            opacity: aparece.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: 0.6 + 0.4 * aparece,
              alignment: aEsquerda
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: filho,
            ),
          ),
        );
      },
      child: _BalaoJogar(
        key: const ValueKey('balao-jogar'),
        rabichoADireita: aEsquerda,
        rotulo: tr('Jogar a fase {n}', {'n': _atual}),
        aoTocar: () => _mostraPreFase(_atual),
      ),
    );
  }

  /// Cartão de pré-fase: objetivo, metas, o melhor resultado e "Jogar".
  Widget _cartaoPreFase(int n) {
    final f = Fases.numero(n);
    final est = _p.estrelas(n);
    return CartaoCapi(
      titulo: tr('Fase {n}', {'n': n}),
      estiloTitulo: est > 0 ? EstiloBotao.verde : EstiloBotao.ouro,
      largura: 330,
      filhos: [
        Text(objetivo(f), style: corpo(18), textAlign: TextAlign.center),
        const SizedBox(height: 12),
        _metas(f),
        const SizedBox(height: 14),
        Semantics(
          label: tr('Seu melhor: {n} de 3 estrelas', {'n': est}),
          excludeSemantics: true,
          child: Column(
            children: [
              Text(tr('Seu melhor'), style: corpo(14, Cores.suave)),
              const SizedBox(height: 4),
              ArcoEstrelas(estrelas: est, tamanho: 30),
            ],
          ),
        ),
        if (_ofertaPre != null && widget.dados.vendas != null) ...[
          const SizedBox(height: 12),
          OfertaPreFase(
            vendas: widget.dados.vendas!,
            oferta: _ofertaPre!,
            fase: n,
            aoTerminar: () => setState(() => _ofertaPre = null),
          ),
        ],
        const SizedBox(height: 16),
        BotaoCapi(
          texto: tr('Jogar'),
          icone: Icons.play_arrow_rounded,
          altura: 60,
          tamanhoTexto: 26,
          pulsar: _ofertaPre == null,
          aoTocar: () {
            _fechaPreFase();
            _abre(n);
          },
        ),
        const SizedBox(height: 10),
        BotaoCapi(
          texto: tr('Fechar'),
          estilo: EstiloBotao.neutro,
          altura: 46,
          tamanhoTexto: 19,
          aoTocar: _fechaPreFase,
        ),
      ],
    );
  }

  /// Fichinhas das metas: jogadas, pontos, filhotes, lodo e fruta.
  Widget _metas(Fase f) {
    Widget ficha(Widget icone, String? texto) => Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(
        color: Cores.contorno.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Cores.borda.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 22, height: 22, child: Center(child: icone)),
          if (texto != null) ...[
            const SizedBox(width: 4),
            TextoContorno(texto, tamanho: 17, maxLinhas: 1),
          ],
        ],
      ),
    );
    return Semantics(
      label: tr('{n} jogadas', {'n': f.jogadas}),
      excludeSemantics: true,
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          ficha(
            const Icon(Icons.touch_app_rounded, size: 20, color: Colors.white),
            '${f.jogadas}',
          ),
          if (f.metaPontos != null)
            ficha(
              const Icon(
                Icons.emoji_events_rounded,
                size: 20,
                color: Cores.ouro,
              ),
              milhar(f.metaPontos!),
            ),
          if (f.metaFilhotes != null)
            ficha(
              Image.asset('assets/capi/filhote.webp', height: 20),
              '${f.metaFilhotes}',
            ),
          if (f.limparLodo)
            ficha(
              const Icon(
                Icons.blur_circular_rounded,
                size: 20,
                color: Color(0xFFC59A5A),
              ),
              null,
            ),
          if (f.quebrarTroncos)
            ficha(const IconeTronco(tamanho: 22), '${f.config.troncos.length}'),
          if (f.limparAguape)
            ficha(const IconeAguape(tamanho: 22), '${f.config.aguape.length}'),
          if (f.coletarTipo != null)
            ficha(
              Image.asset(
                'assets/frutas/${_frutas[f.coletarTipo! % _frutas.length]}.webp',
                height: 20,
              ),
              '${f.coletarQtd}',
            ),
        ],
      ),
    );
  }
}

/// Selo "Difícil" sob o nó das fases difíceis: pílula vermelha com chama.
class SeloDificil extends StatelessWidget {
  const SeloDificil({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr('Fase difícil'),
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.fromLTRB(5, 2, 8, 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFF8A5C), Cores.vermelho],
        ),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(color: Color(0x660B2A5C), offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_fire_department_rounded,
            size: 15,
            color: Color(0xFFFFE58A),
          ),
          const SizedBox(width: 2),
          TextoContorno(
            tr('Difícil'),
            tamanho: 13,
            contorno: const Color(0xFF6E1219),
            maxLinhas: 1,
          ),
        ],
      ),
    ),
  );
}

/// Anéis da comemoração: pop do nó vencido, carimbo das estrelas, brilho
/// do nó que virou ouro e a ondulação quando o Capi pousa.
class _AneisFesta extends CustomPainter {
  _AneisFesta({
    required this.t,
    required this.vencido,
    required this.seguinte,
    required this.estrelas,
    required this.destinoEstrela,
  });

  final double t;
  final Offset vencido, seguinte;
  final int estrelas;
  final Offset Function(int) destinoEstrela;

  static final _traco = Paint()..style = PaintingStyle.stroke;
  static final _raio = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  void _anel(Canvas c, Offset o, double r, double larg, Color cor) {
    _traco
      ..strokeWidth = larg
      ..color = cor;
    c.drawCircle(o, r, _traco);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Pop do nó vencido.
    final kp = _em(t, _Roteiro.pop);
    if (kp > 0 && kp < 1) {
      _anel(
        canvas,
        vencido,
        34 + 34 * Curves.easeOut.transform(kp),
        5 * (1 - kp),
        Color.fromRGBO(190, 255, 150, 1 - kp),
      );
    }
    // Carimbo de cada estrela.
    for (var i = 0; i < estrelas; i++) {
      final u = (t - _Roteiro.estrelaPousa(i)) / 0.08;
      if (u <= 0 || u >= 1) continue;
      _anel(
        canvas,
        destinoEstrela(i),
        8 + 16 * u,
        3 * (1 - u),
        Color.fromRGBO(255, 240, 170, 1 - u),
      );
    }
    // Brilho do nó que virou ouro: anel e raios.
    final ko = _em(t, _Roteiro.popOuro);
    if (ko > 0 && ko < 1) {
      final e = Curves.easeOut.transform(ko);
      _anel(
        canvas,
        seguinte,
        44 + 44 * e,
        6 * (1 - ko),
        Color.fromRGBO(255, 225, 120, 1 - ko),
      );
      _raio
        ..strokeWidth = 4 * (1 - ko)
        ..color = Color.fromRGBO(255, 248, 200, 1 - ko);
      for (var i = 0; i < 8; i++) {
        final a = i * pi / 4 + 0.2;
        final d = Offset(cos(a), sin(a));
        canvas.drawLine(
          seguinte + d * (40 + 30 * e),
          seguinte + d * (52 + 46 * e),
          _raio,
        );
      }
    }
    // Ondulação na vitória-régia quando o Capi pousa.
    final kw = _em(t, _Roteiro.onda);
    if (kw > 0 && kw < 1) {
      final folha = seguinte.translate(0, NoFase.tamanho(EstadoNo.atual) * 0.3);
      canvas
        ..save()
        ..translate(folha.dx, folha.dy)
        ..scale(1, 0.38);
      _anel(
        canvas,
        Offset.zero,
        48 + 40 * kw,
        4 * (1 - kw),
        Color.fromRGBO(255, 255, 255, 0.8 * (1 - kw)),
      );
      _anel(
        canvas,
        Offset.zero,
        36 + 26 * kw,
        3 * (1 - kw),
        Color.fromRGBO(255, 255, 255, 0.5 * (1 - kw)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_AneisFesta old) =>
      old.t != t || old.vencido != vencido || old.seguinte != seguinte;
}

/// Plaquinha "Jogar" ao lado do Capi, com o rabicho apontando para ele.
class _BalaoJogar extends StatelessWidget {
  const _BalaoJogar({
    super.key,
    required this.rotulo,
    required this.aoTocar,
    required this.rabichoADireita,
  });
  final String rotulo;
  final VoidCallback aoTocar;
  final bool rabichoADireita;

  static const largura = 86.0, altura = 34.0;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: rotulo,
    excludeSemantics: true,
    onTap: aoTocar,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Sons.toca('click.wav', volume: 0.5);
        aoTocar();
      },
      child: SizedBox(
        width: largura,
        height: altura,
        child: Row(
          children: [
            if (!rabichoADireita) _rabicho(1),
            Container(
              height: altura,
              width: largura - 8,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF9BF06A), Cores.verde, Cores.verdeEscuro],
                  stops: [0, 0.55, 1],
                ),
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x660B2A5C),
                    blurRadius: 4,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: TextoContorno(
                  tr('Jogar'),
                  tamanho: 18,
                  contorno: const Color(0xFF1C5E12),
                  maxLinhas: 1,
                ),
              ),
            ),
            if (rabichoADireita) _rabicho(3),
          ],
        ),
      ),
    ),
  );
}

/// Triângulo do balão; [giros] quartos de volta a partir de "para baixo".
Widget _rabicho(int giros) => RotatedBox(
  quarterTurns: giros,
  child: CustomPaint(size: const Size(16, 8), painter: _Rabicho()),
);

class _Rabicho extends CustomPainter {
  static final _branco = Paint()..color = Colors.white;
  static final _verde = Paint()..color = Cores.verdeEscuro;

  @override
  void paint(Canvas canvas, Size s) {
    canvas
      ..drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(s.width, 0)
          ..lineTo(s.width / 2, s.height)
          ..close(),
        _branco,
      )
      ..drawPath(
        Path()
          ..moveTo(3.5, 0)
          ..lineTo(s.width - 3.5, 0)
          ..lineTo(s.width / 2, s.height - 3.5)
          ..close(),
        _verde,
      );
  }

  @override
  bool shouldRepaint(_Rabicho old) => false;
}

/// Medalha da ferramenta de prêmio, num disco claro com brilho.
class _Medalha extends StatelessWidget {
  const _Medalha({required this.asset});
  final String asset;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const RadialGradient(
        colors: [Color(0xFFFFF6D0), Color(0xFFFFC93C)],
      ),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [
        BoxShadow(
          color: Color(0x880B2A5C),
          blurRadius: 5,
          offset: Offset(0, 3),
        ),
        BoxShadow(color: Color(0x88FFF1B0), blurRadius: 12),
      ],
    ),
    child: Image.asset(asset, fit: BoxFit.contain),
  );
}
