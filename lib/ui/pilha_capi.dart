import 'dart:math';

import 'package:flutter/material.dart';

import '../services/colecao.dart';
import 'palette.dart';

const assetCapiFeliz = 'assets/capi/feliz.webp';
String assetBicho(String id) => 'assets/bichos/$id.webp';

/// Posições da pilha em unidades em que o Capi tem 100 de largura e a origem
/// fica no canto de cima da imagem dele. Serve à tela e à imagem compartilhada.
class GeometriaPilha {
  GeometriaPilha(this.chapeu, this.bichos) {
    final c = chapeu;
    if (c != null) {
      final w = c.largura * _distOlhos;
      final h = w / c.aspecto;
      final base = _olhoY + c.dy * _distOlhos;
      retChapeu = Rect.fromLTWH(
        _olhoX + c.dx * _distOlhos - w / 2,
        base - h,
        w,
        h,
      );
    }
    final apoio = retChapeu == null
        ? 6.0
        : retChapeu!.top + retChapeu!.height * 0.2;
    final tops = <Rect>[];
    for (var i = 0; i < bichos; i++) {
      final desvio = i.isEven ? -_zigue : _zigue;
      tops.add(
        Rect.fromLTWH(
          50 + desvio - tamBicho / 2,
          apoio - tamBicho * 0.84 - i * _passo,
          tamBicho,
          tamBicho,
        ),
      );
    }
    retBichos = tops;
    var topo = 0.0, esq = 0.0, dir = larguraCapi;
    for (final r in [?retChapeu, ...retBichos]) {
      topo = min(topo, r.top);
      esq = min(esq, r.left);
      dir = max(dir, r.right);
    }
    limites = Rect.fromLTRB(esq - 5, topo - 5, dir + 5, alturaCapi + 2);
  }

  static const larguraCapi = 100.0;
  static const alturaCapi = 100.0 * 720 / 615;
  static const tamBicho = 54.0;
  static const _passo = 37.0;
  static const _zigue = 6.0;
  static const _olhoX = 49.96;
  static const _olhoY = alturaCapi * 379.5 / 1640;
  static const _distOlhos = 100.0 * 609 / 1400;

  final Chapeu? chapeu;
  final int bichos;
  Rect? retChapeu;
  late final List<Rect> retBichos;
  late final Rect limites;
}

/// O bicho pintado ou, enquanto a arte não chega, um círculo com a inicial.
class ImagemBicho extends StatelessWidget {
  const ImagemBicho({super.key, required this.id, required this.tam});
  final String id;
  final double tam;

  @override
  Widget build(BuildContext context) => Image.asset(
    assetBicho(id),
    width: tam,
    height: tam,
    fit: BoxFit.contain,
    errorBuilder: (_, _, _) => Container(
      width: tam,
      height: tam,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: corDoBicho(id),
        border: Border.all(color: const Color(0xAAFFFFFF), width: tam * 0.05),
      ),
      child: Text(id[0].toUpperCase(), style: titulo(tam * 0.5)),
    ),
  );
}

Color corDoBicho(String id) => const [
  Color(0xFF2E7D6B),
  Color(0xFF8D6E63),
  Color(0xFF558B2F),
  Color(0xFF43A047),
  Color(0xFFD84343),
  Color(0xFF6D4C41),
  Color(0xFFD86FA0),
  Color(0xFFE0912F),
][max(0, Colecao.bichos.indexOf(id))];

/// O Capi com o chapéu escolhido e a pilha de bichos, balançando de leve.
class PilhaCapi extends StatefulWidget {
  const PilhaCapi({super.key, required this.colecao});
  final Colecao colecao;

  @override
  State<PilhaCapi> createState() => _PilhaCapiState();
}

class _PilhaCapiState extends State<PilhaCapi>
    with SingleTickerProviderStateMixin {
  late final AnimationController _balanco = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _balanco.stop();
    } else if (!_balanco.isAnimating) {
      _balanco.repeat();
    }
  }

  @override
  void dispose() {
    _balanco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final col = widget.colecao;
    final geo = GeometriaPilha(col.chapeuUsado, col.bichosGanhos);
    return LayoutBuilder(
      builder: (context, box) {
        final l = geo.limites;
        final escala = min(
          2.6,
          min(box.maxWidth / l.width, box.maxHeight / l.height),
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
            GeometriaPilha.larguraCapi,
            GeometriaPilha.alturaCapi,
          ),
        );
        return Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            width: l.width * escala,
            height: l.height * escala,
            child: AnimatedBuilder(
              animation: _balanco,
              builder: (_, _) => Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fromRect(
                    rect: capi,
                    child: Image.asset(assetCapiFeliz, fit: BoxFit.contain),
                  ),
                  if (geo.retChapeu != null)
                    Positioned.fromRect(
                      rect: tela(geo.retChapeu!),
                      child: Image.asset(
                        geo.chapeu!.asset,
                        fit: BoxFit.contain,
                      ),
                    ),
                  for (var i = 0; i < geo.retBichos.length; i++)
                    Positioned.fromRect(
                      rect: tela(geo.retBichos[i]),
                      child: Transform.rotate(
                        angle:
                            sin(_balanco.value * 2 * pi + i * 0.9) *
                            (0.025 + i * 0.006),
                        alignment: Alignment.bottomCenter,
                        child: ImagemBicho(
                          id: Colecao.bichos[i],
                          tam: geo.retBichos[i].width * escala,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
