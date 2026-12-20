import 'dart:math';

import 'package:flutter/material.dart';

import '../ads/ganchos_do_app.dart';
import '../core/fases.dart';
import '../core/missoes.dart';
import '../l10n/idioma.dart';
import '../services/progresso.dart';
import '../ui/kit.dart';
import '../ui/palette.dart';
import '../ui/pilha_capi.dart';
import '../ui/trilha_mapa.dart';
import 'jogo_screen.dart';
import 'missoes_sheet.dart';
import 'rotas.dart';

const _frutas = ['acerola', 'caju', 'jabuticaba', 'limao', 'coco'];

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

  /// Caminhada do Capi de um nó ao outro depois de vencer uma fase.
  late final AnimationController _anda = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );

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
    // Volta de uma partida: a rota fica visível de novo e o TickerMode
    // muda. Se uma fase nova abriu, o Capi anda até ela.
    if (TickerMode.valuesOf(context).enabled) _confereAvanco();
  }

  void _confereAvanco() {
    final atual = _atual;
    if (atual == _noCapi) return;
    if (atual > _noCapi && Kit.anima(context)) {
      _deCapi = _noCapi;
      _noCapi = atual;
      _anda.forward(from: 0);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _centraliza(atual, animado: true),
      );
    } else {
      _noCapi = atual;
      _deCapi = atual;
    }
  }

  @override
  void dispose() {
    _rolagem.dispose();
    _anda.dispose();
    _chega.dispose();
    _quica?.dispose();
    super.dispose();
  }

  /// Posição do centro do nó [n] na rolagem (medida a partir de baixo).
  double _centro(num n) => _margem + (n - 1) * _h + _h / 2;

  void _centraliza(int n, {bool animado = false}) {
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

  void _abreMissoes() =>
      mostraMissoes(context, _p).then((_) => mounted ? setState(() {}) : null);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Cores.fundoBase,
    body: FundoCena(
      cena: Cena.lagoa,
      escurecer: 0.12,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: larguraMaxTrilha),
            child: ListenableBuilder(
              listenable: _p,
              builder: (context, _) => Column(
                children: [
                  _cabecalho(),
                  if (_p.missoesLiberadas) _fichaMissoes(),
                  Expanded(child: _trilha()),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                    child: BotaoCapi(
                      texto:
                          '${tr('Jogar')} · ${tr('Fase {n}', {'n': _atual})}',
                      rotulo: '${tr('Jogar')} ${tr('Fase {n}', {'n': _atual})}',
                      icone: Icons.play_arrow_rounded,
                      altura: 62,
                      tamanhoTexto: 26,
                      pulsar: true,
                      aoTocar: () => _abre(_atual),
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
        const SizedBox(width: 8),
        Semantics(
          label: tr('{n} estrelas', {'n': _p.totalEstrelas}),
          excludeSemantics: true,
          child: PainelCapi(
            raio: 22,
            padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const EstrelaCapi(tamanho: 26),
                const SizedBox(width: 5),
                TextoContorno(
                  milhar(_p.totalEstrelas),
                  tamanho: 20,
                  maxLinhas: 1,
                ),
              ],
            ),
          ),
        ),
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
              itemBuilder: (_, i) => _item(i + 1, atual, liberada, largura),
            ),
            _capi(largura),
          ],
        ),
      );
    },
  );

  Widget _item(int n, int atual, int liberada, double largura) {
    final estado = n == atual && n >= liberada
        ? EstadoNo.atual
        : (n > liberada ? EstadoNo.bloqueada : EstadoNo.vencida);
    final tam = NoFase.tamanho(estado);
    final x = xDoNo(n, largura);
    final c = _h / 2;
    final placa = n % 10 == 1;
    final premio = Fases.premio(n);
    final lado = xLivre(n, largura);
    final premioX = x + (x > largura / 2 ? -1 : 1) * (tam / 2 + 26);
    final est = _p.estrelas(n);
    return RepaintBoundary(
      child: CustomPaint(
        painter: TrechoTrilhaPainter(
          n: n,
          total: Fases.total,
          liberada: liberada,
          tamNo: tam,
          decorar: !placa,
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
            Positioned(
              left: x - tam / 2,
              top: c - tam / 2,
              child: NoFase(
                numero: n,
                estado: estado,
                estrelas: est,
                selo: estado == EstadoNo.vencida ? null : _seloTipo(n),
                rotulo: estado == EstadoNo.bloqueada
                    ? tr('Fase {n}, bloqueada', {'n': n})
                    : tr('Fase {n}, {e} de 3 estrelas', {'n': n, 'e': est}),
                aoTocar: () => _abre(n),
              ),
            ),
            if (estado == EstadoNo.vencida)
              Positioned(
                left: x - 19 * 3.1 / 2,
                top: c + tam / 2 - 6,
                child: ExcludeSemantics(child: ArcoEstrelas(estrelas: est)),
              ),
          ],
        ),
      ),
    );
  }

  /// Iconezinho do objetivo da fase: filhote, lodo ou a fruta a colher.
  Widget? _seloTipo(int n) {
    final f = Fases.numero(n);
    final Widget dentro;
    if (f.metaFilhotes != null) {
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

  /// O Capi por cima da lista, sempre sobre o nó atual: quica, chega com um
  /// pulo e anda até a fase nova depois de uma vitória.
  Widget _capi(double largura) {
    final quica = _quica;
    return AnimatedBuilder(
      animation: Listenable.merge([_rolagem, _anda, _chega, ?quica]),
      builder: (_, filho) {
        final rolado = _rolagem.hasClients
            ? _rolagem.offset
            : _rolagem.initialScrollOffset;
        final t = Curves.easeInOut.transform(
          const Interval(0.25, 1).transform(_anda.value),
        );
        final andando = _anda.isAnimating;
        final de = andando ? _deCapi : _noCapi;
        final x0 = xDoNo(de, largura), x1 = xDoNo(_noCapi, largura);
        final y0 = _alturaVista - (_centro(de) - rolado);
        final y1 = _alturaVista - (_centro(_noCapi) - rolado);
        var x = x0 + (x1 - x0) * t;
        var y = y0 + (y1 - y0) * t;
        // Pulos durante a caminhada: um arco grande com dois quiques.
        if (andando) {
          y -= sin(t * pi) * 46 + (sin(t * pi * 3)).abs() * 10;
        }
        // Quique parado sobre o nó.
        var achata = 1.0;
        if (quica != null && !andando) {
          final q = quica.value;
          final s = sin(q * pi);
          y -= s * s * 10;
          if (q > 0.9 || q < 0.06) achata = 0.9;
        }
        // Chegada: cai do alto com um quique.
        final ch = _chega.value;
        final caindo = _chega.isAnimating;
        if (caindo) {
          y -= (1 - Curves.bounceOut.transform(ch)) * 90;
        }
        final topoNo = NoFase.tamanho(EstadoNo.atual) / 2;
        x -= _capiAlt * 615 / 720 / 2;
        y -= topoNo + _capiAlt - 18;
        return Positioned(
          left: x,
          top: y,
          child: Opacity(
            opacity: caindo ? ch.clamp(0.0, 1.0) : 1,
            child: Transform.scale(
              scaleY: achata,
              scaleX: 2 - achata,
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
