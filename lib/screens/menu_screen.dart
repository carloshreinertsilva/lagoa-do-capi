import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../ads/ganchos_do_app.dart';
import '../core/fases.dart';
import '../core/missoes.dart';
import '../l10n/idioma.dart';
import '../modos/duelo.dart';
import '../promo/mais_jogos.dart';
import '../recursos.dart';
import '../retencao/visual.dart' show mostraAvisosDeAbertura;
import '../services/colecao.dart';
import '../services/sons.dart';
import '../ui/ambiente.dart';
import '../ui/kit.dart';
import '../ui/logo_capimatch.dart';
import '../ui/palette.dart';
import '../ui/pilha_capi.dart';
import 'jogo_screen.dart';
import 'missoes_sheet.dart';
import 'rotas.dart';

/// A tela inicial: a lagoa de dia, o Capi na boia no centro (com o chapéu e
/// os bichos da coleção ao redor), o Jogar e seis atalhos.
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, required this.dados});
  final DadosApp dados;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  DadosApp get _d => widget.dados;
  StreamSubscription<DueloConvite>? _convites;

  @override
  void initState() {
    super.initState();
    _convites = _d.convites?.call().listen(
      _abreConvite,
      onError: (Object e) => debugPrint('Link de duelo: $e'),
    );
    // Entrega da virada da semana e, uma vez por dia, a sequência de dias.
    final r = _d.retencao;
    if (r != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        mostraAvisosDeAbertura(context, r).then((_) => _atualiza());
      });
    }
  }

  @override
  void dispose() {
    _convites?.cancel();
    super.dispose();
  }

  void _abreConvite(DueloConvite c) {
    if (!mounted) return;
    Navigator.of(context).push(
      rotaCapi<void>(
        (_) => DueloScreen(dados: _d, convite: c),
        settings: const RouteSettings(name: Rotas.duelo),
      ),
    );
  }

  void _atualiza() {
    if (mounted) setState(() {});
  }

  void _abre(String rota) => Rotas.abre(context, rota, _d).then((_) {
    _atualiza();
  });

  /// O mapa fica por baixo da partida: é para onde o jogo volta ao terminar.
  void _joga(int fase) {
    final nav = Navigator.of(context);
    nav.push(Rotas.rota(Rotas.mapa, _d)).then((_) => _atualiza());
    nav.push(
      rotaCapi<void>(
        (_) => JogoScreen(
          numero: fase,
          progresso: _d.progresso,
          ganchos: ganchosDoApp(context, _d),
        ),
      ),
    );
  }

  void _abreMissoes() {
    if (!_d.progresso.missoesLiberadas) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(tr('As missões chegam depois da fase 3.'))),
        );
      return;
    }
    mostraMissoes(context, _d.progresso).then((_) => _atualiza());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Cores.fundoBase,
    body: FundoCena(
      cena: Cena.lagoa,
      child: AmbienteLagoa(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  _d.progresso,
                  _d.ajustes,
                  _d.colecao,
                ]),
                builder: (context, _) => LayoutBuilder(
                  builder: (context, tela) => _conteudo(tela.maxHeight),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _conteudo(double altura) {
    final baixa = altura < 640;
    final muitoBaixa = altura < 540;
    final logoAlt = muitoBaixa
        ? 50.0
        : (baixa ? 70.0 : min(altura * 0.15, 128.0));
    final jogarAlt = muitoBaixa ? 54.0 : (baixa ? 60.0 : 68.0);
    final ladrilhoAlt = muitoBaixa ? 60.0 : (baixa ? 70.0 : 88.0);
    Duration ordem(int i) => Duration(milliseconds: 60 * i);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: Column(
        children: [
          Entrada(
            de: const Offset(0, -16),
            child: Recursos.menuCompleto ? _fichas() : _topo(),
          ),
          Entrada(
            atraso: ordem(1),
            child: _LogoBalanca(altura: logoAlt),
          ),
          Expanded(
            child: Entrada(
              atraso: ordem(2),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Semantics(
                  label: tr('Capi com {n} bichos na pilha', {
                    'n': _d.colecao.bichosGanhos,
                  }),
                  excludeSemantics: true,
                  child: _CapiDoMenu(colecao: _d.colecao),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Entrada(atraso: ordem(3), child: _botaoJogar(jogarAlt)),
          SizedBox(height: muitoBaixa ? 8 : 12),
          if (Recursos.menuCompleto)
            _gradeAtalhos(ladrilhoAlt, muitoBaixa ? 8 : 10, ordem)
          else ...[
            EntradaQuique(
              atraso: ordem(4),
              child: BotaoCapi(
                texto: tr('Ajustes'),
                icone: Icons.settings_rounded,
                estilo: EstiloBotao.azul,
                altura: muitoBaixa ? 44 : 50,
                tamanhoTexto: 20,
                aoTocar: () => _abre(Rotas.ajustes),
              ),
            ),
            if (!muitoBaixa) ...[
              SizedBox(height: baixa ? 8 : 12),
              Entrada(
                atraso: ordem(5),
                child: CartaoMaisJogos(
                  analise: _d.analise,
                  onde: 'menu',
                  compacto: true,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  /// Topo do menu simples: a lojinha, discreta, no canto (com "Restaurar
  /// compras" lá dentro, como a Apple pede).
  Widget _topo() => Align(
    alignment: Alignment.centerRight,
    child: Semantics(
      button: true,
      label: tr('Loja'),
      excludeSemantics: true,
      onTap: () => _abre(Rotas.loja),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _abre(Rotas.loja),
        child: _Ficha(
          children: [
            const Icon(
              Icons.storefront_rounded,
              size: 24,
              color: Color(0xFFFFE58A),
            ),
            const SizedBox(width: 5),
            TextoContorno(tr('Loja'), tamanho: 18, maxLinhas: 1),
          ],
        ),
      ),
    ),
  );

  /// Fichas do topo: sequência de dias (se as missões já chegaram) e o
  /// total de estrelas.
  Widget _fichas() {
    final p = _d.progresso;
    final total = p.totalEstrelas;
    final estrelas = Semantics(
      label: tr('{n} estrelas', {'n': total}),
      excludeSemantics: true,
      child: _Ficha(
        children: [
          const EstrelaCapi(tamanho: 26),
          const SizedBox(width: 5),
          TextoContorno(milhar(total), tamanho: 20, maxLinhas: 1),
        ],
      ),
    );
    if (!p.missoesLiberadas) {
      return Align(alignment: Alignment.centerRight, child: estrelas);
    }
    final e = p.missoes();
    final seq = e.sequenciaEm(indiceDia(DateTime.now()));
    return Row(
      children: [
        Semantics(
          button: true,
          label: tr('Missões de hoje: {a} de 3. Sequência: {n}', {
            'a': e.concluidas,
            'n': textoDias(seq),
          }),
          excludeSemantics: true,
          onTap: _abreMissoes,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _abreMissoes,
            child: _Ficha(
              children: [
                const IconeFogo(tamanho: 26),
                const SizedBox(width: 3),
                TextoContorno('$seq', tamanho: 20, maxLinhas: 1),
              ],
            ),
          ),
        ),
        const Spacer(),
        estrelas,
      ],
    );
  }

  Widget _botaoJogar(double altura) {
    final fase = min(_d.progresso.liberada, Fases.total);
    // Reflexo que varre o botão a cada ~3 s, por fora do kit.
    return ReflexoVarre(
      periodo: const Duration(milliseconds: 3200),
      varredura: const Duration(milliseconds: 700),
      forca: 0.5,
      atraso: const Duration(milliseconds: 1200),
      child: BotaoCapi(
        texto: '${tr('Jogar')} · ${tr('Fase {n}', {'n': fase})}',
        icone: Icons.play_arrow_rounded,
        altura: altura,
        tamanhoTexto: altura * 0.42,
        pulsar: true,
        aoTocar: () => _joga(fase),
      ),
    );
  }

  Widget _gradeAtalhos(
    double altura,
    double vao,
    Duration Function(int) ordem,
  ) {
    final p = _d.progresso;
    final hoje = indiceDia(DateTime.now());
    final missoes = p.missoesLiberadas ? p.missoes() : null;
    final seq = missoes?.sequenciaEm(hoje) ?? 0;
    final itens = <Widget>[
      LadrilhoMenu(
        icone: Icons.today_rounded,
        texto: tr('Desafio do dia'),
        cor: const Color(0xFFFF9A3C),
        altura: altura,
        selo: p.pontosDesafio(hoje) == null,
        aoTocar: () => _abre(Rotas.desafio),
      ),
      LadrilhoMenu(
        icone: Icons.sports_kabaddi_rounded,
        texto: tr('Duelo'),
        cor: const Color(0xFFFF6FA8),
        altura: altura,
        aoTocar: () => _abre(Rotas.duelo),
      ),
      LadrilhoMenu(
        icone: Icons.local_fire_department_rounded,
        texto: tr('Missões'),
        cor: const Color(0xFFFFC23C),
        altura: altura,
        selo: missoes != null && missoes.concluidas < missoes.lista.length,
        rotulo: seq > 0
            ? tr('Missões. Sequência: {n}', {'n': textoDias(seq)})
            : null,
        aoTocar: _abreMissoes,
      ),
      LadrilhoMenu(
        icone: Icons.storefront_rounded,
        texto: tr('Loja'),
        cor: const Color(0xFF52CC4A),
        altura: altura,
        aoTocar: () => _abre(Rotas.loja),
      ),
      LadrilhoMenu(
        icone: Icons.checkroom_rounded,
        texto: tr('Guarda-roupa'),
        cor: const Color(0xFFA77BF3),
        altura: altura,
        aoTocar: () => _abre(Rotas.colecao),
      ),
      LadrilhoMenu(
        icone: Icons.settings_rounded,
        texto: tr('Ajustes'),
        cor: const Color(0xFF3FB2F5),
        altura: altura,
        aoTocar: () => _abre(Rotas.ajustes),
      ),
    ];
    Widget linha(int de) => Row(
      children: [
        for (var i = de; i < de + 3; i++) ...[
          if (i > de) SizedBox(width: vao),
          Expanded(
            child: EntradaQuique(atraso: ordem(4 + i), child: itens[i]),
          ),
        ],
      ],
    );
    return Column(
      children: [
        linha(0),
        SizedBox(height: vao),
        linha(3),
      ],
    );
  }
}

/// Ficha em pílula do topo do menu.
class _Ficha extends StatelessWidget {
  const _Ficha({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => PainelCapi(
    raio: 22,
    padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
    child: Row(mainAxisSize: MainAxisSize.min, children: children),
  );
}

/// O logo com um balanço suave (rotação de ±1,5° e respiro) e um brilho
/// que o atravessa na diagonal a cada ~5 s.
class _LogoBalanca extends StatefulWidget {
  const _LogoBalanca({required this.altura});
  final double altura;

  @override
  State<_LogoBalanca> createState() => _LogoBalancaState();
}

class _LogoBalancaState extends State<_LogoBalanca>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Kit.anima(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, filho) {
      final a = _c.value * pi * 2;
      return Transform.rotate(
        angle: sin(a) * 0.026,
        child: Transform.scale(scale: 1 + 0.018 * sin(a * 2), child: filho),
      );
    },
    child: ReflexoVarre(
      periodo: const Duration(milliseconds: 5200),
      varredura: const Duration(milliseconds: 900),
      forca: 0.65,
      atraso: const Duration(milliseconds: 700),
      child: LogoCapiMatch(altura: widget.altura),
    ),
  );
}

/// O Capi do menu recostado na boia, com o chapéu e os bichos da coleção
/// ao redor ([GeometriaBoia]). Boia na lagoa: flutua, balança devagar (±2°)
/// e, a cada ~6 s, dá um balanço um pouco maior enquanto sobe uma bolha. No
/// toque ele comemora com um quique na água (a pose da boia fica: o Capi em
/// pé de "comemora" não combinaria com a poça e a boia).
class _CapiDoMenu extends StatefulWidget {
  const _CapiDoMenu({required this.colecao});
  final Colecao colecao;

  @override
  State<_CapiDoMenu> createState() => _CapiDoMenuState();
}

class _CapiDoMenuState extends State<_CapiDoMenu>
    with TickerProviderStateMixin {
  late final AnimationController _pulo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );
  late final AnimationController _balanco = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  /// Ciclo de 12 s: dois balanços lentos da boia, dois balanços maiores
  /// (um para cada lado) e duas bolhas.
  late final AnimationController _olhar = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  bool _preparou = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_preparou) {
      _preparou = true;
      unawaited(precacheImage(const AssetImage(assetCapiBoia), context));
    }
    if (Kit.anima(context)) {
      if (!_balanco.isAnimating) _balanco.repeat();
      if (!_olhar.isAnimating) _olhar.repeat();
    } else {
      for (final c in [_balanco, _olhar, _pulo]) {
        c
          ..stop()
          ..value = 0;
      }
    }
  }

  @override
  void dispose() {
    _pulo.dispose();
    _balanco.dispose();
    _olhar.dispose();
    super.dispose();
  }

  /// Inclinação da boia (radianos): ±2° lentos e, duas vezes por ciclo, um
  /// balanço extra de 2° que vai, segura e volta.
  static double _inclina(double v) {
    double olhada(double inicio, double lado) {
      final k = (v - inicio) / 0.09;
      if (k <= 0 || k >= 1) return 0;
      final forma = k < 0.3
          ? Curves.easeOut.transform(k / 0.3)
          : (k < 0.65 ? 1.0 : Curves.easeInOut.transform((1 - k) / 0.35));
      return lado * forma * 2 * pi / 180;
    }

    return sin(v * 4 * pi) * 2 * pi / 180 + olhada(0.03, 1) + olhada(0.53, -1);
  }

  /// Bolha que sobe ao lado da boia: (fração 0..1 da subida, lado) ou null.
  static (double, double)? _bolha(double v) {
    for (final (inicio, lado) in const [(0.27, 1.0), (0.79, -1.0)]) {
      final k = (v - inicio) / 0.15;
      if (k > 0 && k < 1) return (k, lado);
    }
    return null;
  }

  void _toca() {
    if (_pulo.isAnimating) return;
    Sons.toca('praise2.wav', volume: 0.6);
    if (Kit.anima(context)) _pulo.forward(from: 0);
  }

  /// Altura do quique em px (um pulinho e um quiquezinho na água).
  double _altura(double t, double escala) {
    if (t <= 0 || t >= 1) return 0;
    final grande = escala * 42, pequeno = escala * 12;
    if (t < 0.55) return sin(t / 0.55 * pi) * grande;
    if (t < 0.85) return sin((t - 0.55) / 0.3 * pi) * pequeno;
    return 0;
  }

  /// Achatamento da boia ao bater na água (1 = normal).
  static double _achata(double t) {
    if (t <= 0 || t >= 1) return 1;
    if (t < 0.08) return 1 - 0.06 * sin(t / 0.08 * pi);
    if (t > 0.5 && t < 0.62) return 1 - 0.07 * sin((t - 0.5) / 0.12 * pi);
    if (t > 0.82 && t < 0.92) return 1 - 0.03 * sin((t - 0.82) / 0.1 * pi);
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final col = widget.colecao;
    final geo = GeometriaBoia(col.chapeuUsado, col.bichosGanhos);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toca,
      child: LayoutBuilder(
        builder: (context, box) {
          final l = geo.limites;
          // Embaixo, o reflexo da poça; em cima, folga para o Flutuar.
          const folgaSombra = 8.0, folgaTopo = 6.0;
          final escala = max(
            0.1,
            min(
              4.6,
              min(
                box.maxWidth / l.width,
                (box.maxHeight - folgaSombra - folgaTopo) / l.height,
              ),
            ),
          );
          Rect tela(Rect r) => Rect.fromLTWH(
            (r.left - l.left) * escala,
            (r.top - l.top) * escala,
            r.width * escala,
            r.height * escala,
          );
          final capi = tela(
            const Rect.fromLTWH(
              0,
              0,
              GeometriaBoia.larguraCapi,
              GeometriaBoia.alturaCapi,
            ),
          );
          // A boia gira em torno do meio dela, na linha d'água.
          final pivo = Offset(
            capi.left + capi.width * 0.52,
            capi.top + capi.height * 0.72,
          );
          final w = l.width * escala, h = l.height * escala;
          // O que não muda a cada quadro fica pronto aqui fora.
          final corpo = Positioned.fill(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fromRect(
                  rect: capi,
                  child: Image.asset(assetCapiBoia, fit: BoxFit.contain),
                ),
                if (geo.retChapeu != null)
                  Positioned.fromRect(
                    rect: tela(geo.retChapeu!),
                    child: Transform.rotate(
                      angle: GeometriaBoia.inclinacao,
                      alignment: Alignment.bottomCenter,
                      child: Image.asset(
                        geo.chapeu!.asset,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
              ],
            ),
          );
          final bichos = [
            for (final (i, r) in geo.retBichos.indexed)
              (
                tela(r),
                ImagemBicho(id: Colecao.bichos[i], tam: r.width * escala),
              ),
          ];
          final quadro = Listenable.merge([_pulo, _balanco, _olhar]);
          return Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: w,
              height: h + folgaSombra,
              child: AnimatedBuilder(
                animation: quadro,
                builder: (_, _) {
                  final t = _pulo.value;
                  final festa = _pulo.isAnimating && t < 0.97;
                  final sobe = _altura(t, escala / 4);
                  final k = (1 - sobe / (escala * 30)).clamp(0.6, 1.0);
                  final agita = festa ? 3.0 : 1.0;
                  final balanca = festa
                      ? sin(t * 4 * pi) * 4 * pi / 180 * (1 - t)
                      : _inclina(_olhar.value);
                  final achata = _achata(t);
                  final bolha = festa ? null : _bolha(_olhar.value);
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Reflexo escuro embaixo da poça, menor no ar.
                      Positioned(
                        left: capi.left + capi.width * (0.5 - 0.4 * k),
                        width: capi.width * 0.8 * k,
                        top: capi.bottom - capi.height * 0.1,
                        height: capi.height * 0.1 + folgaSombra,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.all(
                              Radius.elliptical(200, 40),
                            ),
                            gradient: RadialGradient(
                              colors: [Color(0x440B2A5C), Color(0x000B2A5C)],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        top: 0,
                        width: w,
                        height: h,
                        child: Flutuar(
                          amplitude: 4,
                          periodo: const Duration(milliseconds: 3200),
                          child: Transform.translate(
                            offset: Offset(0, -sobe),
                            child: Transform(
                              alignment: Alignment.topLeft,
                              transform: Matrix4.identity()
                                ..translateByDouble(pivo.dx, pivo.dy, 0, 1)
                                ..rotateZ(balanca)
                                ..scaleByDouble(2 - achata, achata, 1, 1)
                                ..translateByDouble(-pivo.dx, -pivo.dy, 0, 1),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  corpo,
                                  for (var i = 0; i < bichos.length; i++)
                                    Positioned.fromRect(
                                      rect: bichos[i].$1,
                                      child: Transform.rotate(
                                        angle:
                                            sin(
                                              _balanco.value * 2 * pi * agita +
                                                  i * 0.9,
                                            ) *
                                            (0.03 + i * 0.004) *
                                            agita,
                                        alignment: Alignment.bottomCenter,
                                        child: bichos[i].$2,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (bolha != null)
                        _bolhaCapi(capi, bolha.$1, bolha.$2, escala),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Bolha de ar subindo da água ao lado da boia até a altura da cabeça,
/// balançando e sumindo.
Widget _bolhaCapi(Rect capi, double k, double lado, double escala) {
  final tam = (7 + 7 * k) * (escala / 3).clamp(0.6, 1.6);
  final x =
      capi.center.dx + lado * capi.width * 0.4 + sin(k * pi * 3) * 4 - tam / 2;
  final y = capi.top + capi.height * 0.6 - k * capi.height * 0.55;
  return Positioned(
    left: x,
    top: y,
    child: IgnorePointer(
      child: Opacity(
        opacity: (k < 0.15 ? k / 0.15 : (1 - k) / 0.85).clamp(0.0, 0.9),
        child: Container(
          width: tam,
          height: tam,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0x33BFF3FF),
            border: Border.all(color: const Color(0xCCFFFFFF), width: 1.4),
          ),
          alignment: const Alignment(-0.4, -0.4),
          child: Container(
            width: tam * 0.28,
            height: tam * 0.28,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xDDFFFFFF),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Atalho gordinho em 3D do menu: quadrado arredondado com degradê, lábio
/// escuro, ícone grande num círculo claro e o rótulo com contorno. Desce ao
/// apertar e volta com mola, como o [BotaoCapi].
class LadrilhoMenu extends StatefulWidget {
  const LadrilhoMenu({
    super.key,
    required this.icone,
    required this.texto,
    required this.cor,
    required this.altura,
    required this.aoTocar,
    this.rotulo,
    this.selo = false,
  });

  final IconData icone;
  final String texto;

  /// Cor de destaque do ladrilho.
  final Color cor;
  final double altura;
  final VoidCallback aoTocar;

  /// Rótulo de acessibilidade; padrão = [texto].
  final String? rotulo;

  /// Bolinha vermelha de "tem algo para fazer aqui".
  final bool selo;

  @override
  State<LadrilhoMenu> createState() => _LadrilhoMenuState();
}

class _LadrilhoMenuState extends State<LadrilhoMenu>
    with SingleTickerProviderStateMixin {
  static const _labio = 5.0;

  late final AnimationController _aperto = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 80),
    reverseDuration: const Duration(milliseconds: 260),
  );
  late final Animation<double> _curva = CurvedAnimation(
    parent: _aperto,
    curve: Curves.easeOut,
    reverseCurve: Curves.elasticIn,
  );

  @override
  void dispose() {
    _aperto.dispose();
    super.dispose();
  }

  void _sobe() {
    if (_aperto.value > 0 || _aperto.isAnimating) _aperto.reverse();
  }

  void _toca() {
    Sons.toca('click.wav', volume: 0.5);
    widget.aoTocar();
  }

  @override
  Widget build(BuildContext context) {
    final cor = widget.cor;
    final claro = Color.lerp(cor, Colors.white, 0.42)!;
    final escuro = Color.lerp(cor, const Color(0xFF0B2A5C), 0.42)!;
    final a = widget.altura;
    final raio = BorderRadius.circular(a * 0.26);
    final circulo = a * 0.48;
    final conteudo = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: circulo,
            height: circulo,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Color(0xFFE3F1FF)],
              ),
              border: Border.all(color: escuro.withValues(alpha: 0.5)),
              boxShadow: [
                BoxShadow(
                  color: escuro.withValues(alpha: 0.45),
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(widget.icone, color: escuro, size: circulo * 0.64),
          ),
          SizedBox(height: a * 0.05),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: TextoContorno(
                widget.texto,
                tamanho: a < 66 ? 13 : 15,
                maxLinhas: 1,
              ),
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      label: widget.rotulo ?? widget.texto,
      hint: widget.selo ? tr('Tem novidade') : null,
      excludeSemantics: true,
      onTap: _toca,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _aperto.forward(),
        onTapUp: (_) => _sobe(),
        onTapCancel: _sobe,
        onTap: _toca,
        child: SizedBox(
          height: a + _labio,
          child: AnimatedBuilder(
            animation: _curva,
            builder: (_, filho) {
              final desce = 4 * _curva.value.clamp(-0.4, 1.0);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: _labio,
                    height: a,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: escuro,
                        borderRadius: raio,
                        border: Border.all(
                          color: Cores.contorno.withValues(alpha: 0.55),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Cores.contorno.withValues(alpha: 0.35),
                            blurRadius: 6,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: desce,
                    height: a,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: raio,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [claro, cor, cor],
                          stops: const [0, 0.6, 1],
                        ),
                        border: Border.all(
                          color: Cores.contorno.withValues(alpha: 0.55),
                          width: 1.5,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            left: a * 0.14,
                            right: a * 0.14,
                            top: a * 0.05,
                            height: a * 0.3,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(a * 0.2),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.white.withValues(alpha: 0.5),
                                    Colors.white.withValues(alpha: 0.04),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(child: filho!),
                        ],
                      ),
                    ),
                  ),
                  if (widget.selo)
                    Positioned(
                      right: -5,
                      top: desce - 6,
                      child: const Pulsando(child: _SeloVermelho()),
                    ),
                ],
              );
            },
            child: conteudo,
          ),
        ),
      ),
    );
  }
}

/// Bolinha vermelha de notificação com "!".
class _SeloVermelho extends StatelessWidget {
  const _SeloVermelho();

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFF8A8E), Cores.vermelho],
      ),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [
        BoxShadow(color: Color(0x660B2A5C), offset: Offset(0, 2)),
      ],
    ),
    child: const TextoContorno('!', tamanho: 13, contorno: Color(0xFF6E1219)),
  );
}
