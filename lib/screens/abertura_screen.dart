import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../l10n/idioma.dart';
import '../ui/logo_capimatch.dart';
import '../ui/pilha_capi.dart';
import 'menu_screen.dart';
import 'rotas.dart';

/// Depois da tela nativa: logo, Capi entrando e frutas subindo em bolhas,
/// enquanto progresso e sons carregam. Um toque pula.
class AberturaScreen extends StatefulWidget {
  const AberturaScreen({super.key, this.carregar = DadosApp.carrega});
  final Future<DadosApp> Function() carregar;

  /// Tempo da animação. Somado à passagem para o menu, fica em até 2,5 s.
  static const duracao = Duration(milliseconds: 2250);
  static const duracaoReduzida = Duration(milliseconds: 700);

  @override
  State<AberturaScreen> createState() => _AberturaScreenState();
}

class _AberturaScreenState extends State<AberturaScreen>
    with SingleTickerProviderStateMixin {
  static const _frutas = ['acerola', 'caju', 'jabuticaba', 'limao', 'coco'];
  static const _fundoNativo = Color(0xFF1A1C52);

  late final AnimationController _tempo = AnimationController(
    vsync: this,
    duration: AberturaScreen.duracao,
  );
  Timer? _espera;
  DadosApp? _dados;
  bool _podeSeguir = false;
  bool _foi = false;
  bool _iniciou = false;
  late bool _reduzido;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_iniciou) return;
    _iniciou = true;
    _reduzido = MediaQuery.disableAnimationsOf(context);
    _carrega();
    if (_reduzido) {
      _tempo.value = 1;
    } else {
      _tempo.forward();
    }
    _espera = Timer(
      _reduzido ? AberturaScreen.duracaoReduzida : AberturaScreen.duracao,
      _libera,
    );
  }

  Future<void> _carrega() async {
    DadosApp? d;
    try {
      d = await widget.carregar();
    } catch (e) {
      debugPrint('Abertura: $e');
    }
    // A carga padrão nunca falha; uma falha aqui ainda assim não prende a tela.
    d ??= await DadosApp.carrega();
    _dados = d;
    if (mounted) {
      // A arte do menu já vem pronta, sem atrasar a passagem.
      final chapeu = d.colecao.chapeuUsado;
      unawaited(precacheImage(const AssetImage(assetCapiFeliz), context));
      if (chapeu != null) {
        unawaited(precacheImage(AssetImage(chapeu.asset), context));
      }
    }
    _segue();
  }

  void _libera() {
    _podeSeguir = true;
    _segue();
  }

  void _segue() {
    final d = _dados;
    if (_foi || !_podeSeguir || d == null || !mounted) return;
    _foi = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        settings: const RouteSettings(name: '/menu'),
        transitionDuration: _reduzido
            ? Duration.zero
            : const Duration(milliseconds: 220),
        pageBuilder: (_, _, _) => MenuScreen(dados: d),
        transitionsBuilder: (_, a, _, filho) =>
            FadeTransition(opacity: a, child: filho),
      ),
    );
  }

  @override
  void dispose() {
    _espera?.cancel();
    _tempo.dispose();
    super.dispose();
  }

  double _trecho(double de, double ate, [Curve curva = Curves.easeOutCubic]) =>
      curva.transform(((_tempo.value - de) / (ate - de)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tr('Pular abertura'),
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _libera,
      child: Material(
        color: _fundoNativo,
        child: LayoutBuilder(
          builder: (_, box) => AnimatedBuilder(
            animation: _tempo,
            builder: (_, _) => _cena(box.biggest),
          ),
        ),
      ),
    ),
  );

  Widget _cena(Size tela) {
    final capiAlt = min(tela.height * 0.42, tela.width * 0.8);
    final logoAlt = min(tela.height * 0.16, tela.width * 0.26);
    final entrada = _trecho(0.08, 0.5, Curves.easeOutBack);
    return Stack(
      children: [
        if (!_reduzido)
          for (var i = 0; i < 9; i++) _bolha(i, tela),
        Positioned(
          left: 0,
          right: 0,
          top: tela.height * 0.13,
          child: Opacity(
            opacity: _trecho(0, 0.25),
            child: Transform.scale(
              scale: 0.82 + 0.18 * _trecho(0, 0.35, Curves.easeOutBack),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Center(child: LogoCapiMatch(altura: logoAlt)),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: tela.height * 0.1 - (1 - entrada) * tela.height * 0.55,
          child: Center(
            child: Image.asset(
              assetCapiFeliz,
              height: capiAlt,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ],
    );
  }

  Widget _bolha(int i, Size tela) {
    const tam = 58.0;
    final inicio = 0.05 + i * 0.07;
    final t = ((_tempo.value - inicio) / 0.55).clamp(0.0, 1.0);
    if (t <= 0 || t >= 1) return const SizedBox.shrink();
    final x =
        tela.width * (0.1 + (i * 0.37) % 0.8) + sin(t * 2 * pi + i) * 12 - 29;
    return Positioned(
      left: x,
      top: tela.height + tam - t * (tela.height + tam * 2),
      child: Opacity(
        opacity: min(1, (1 - t) * 3),
        child: SizedBox(
          width: tam,
          height: tam,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(10),
                child: Image.asset(
                  'assets/frutas/${_frutas[i % _frutas.length]}.webp',
                ),
              ),
              Image.asset('assets/frutas/bolha.webp'),
            ],
          ),
        ),
      ),
    );
  }
}
