import 'dart:math';

import 'package:flutter/material.dart';

import '../services/colecao.dart';
import 'palette.dart';

const assetCapiFeliz = 'assets/capi/feliz.webp';
const assetCapiBoia = 'assets/capi/boia.webp';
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
  static const alturaCapi = 100.0 * 720 / 616;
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

/// O Capi recostado na boia (o do menu), em unidades em que a imagem tem 100
/// de largura e a origem fica no canto de cima dela. O chapéu usa os mesmos
/// números do [Chapeu] (em distâncias entre os olhos), girados com a cabeça,
/// que é inclinada; os bichos ficam ao redor da boia, cada um no seu lugar.
class GeometriaBoia {
  GeometriaBoia(this.chapeu, this.bichos) {
    var esq = 0.0, topo = 0.0, dir = larguraCapi, baixo = alturaCapi;
    final c = chapeu;
    if (c != null) {
      final w = c.largura * _dist;
      final h = w / c.aspecto;
      final x = c.dx * _dist, y = c.dy * _dist;
      final cs = cos(inclinacao), sn = sin(inclinacao);
      final bx = _cabecaX + x * cs - y * sn;
      final by = _cabecaY + x * sn + y * cs;
      retChapeu = Rect.fromLTWH(bx - w / 2, by - h, w, h);
      // Cantos do chapéu girados em torno da base, para os limites.
      for (final (px, py) in [(-w / 2, -h), (w / 2, -h), (-w / 2, 0.0)]) {
        for (final sx in [1.0, -1.0]) {
          final qx = bx + px * sx * cs - py * sn;
          final qy = by + px * sx * sn + py * cs;
          esq = min(esq, qx);
          dir = max(dir, qx);
          topo = min(topo, qy);
        }
      }
    }
    retBichos = [
      for (var i = 0; i < min(bichos, _lugares.length); i++)
        Rect.fromLTWH(
          (_lugares[i].$1 - _lugares[i].$3 / 2) * _px,
          (_lugares[i].$2 - _lugares[i].$3) * _px,
          _lugares[i].$3 * _px,
          _lugares[i].$3 * _px,
        ),
    ];
    for (final r in retBichos) {
      esq = min(esq, r.left);
      dir = max(dir, r.right);
      topo = min(topo, r.top);
      baixo = max(baixo, r.bottom);
    }
    limites = Rect.fromLTRB(esq - 2, topo - 2, dir + 2, baixo + 1);
  }

  /// Unidades por pixel da imagem (903 x 820).
  static const _px = 100 / 903;
  static const larguraCapi = 100.0;
  static const alturaCapi = 100.0 * 820 / 903;

  /// Giro da cabeça (horário), em radianos.
  static const inclinacao = 15 * pi / 180;

  /// Ponto médio "virtual" dos olhos e a distância entre eles: o rosto está
  /// de três-quartos, então a medida vem da largura da cabeça.
  static const _cabecaX = 518 * _px;
  static const _cabecaY = 178 * _px;
  static const _dist = 190 * _px;

  /// Lugar de cada bicho, na ordem de [Colecao.bichos]: (centro x, base y,
  /// tamanho), em pixels da imagem.
  static const _lugares = [
    (760.0, 455.0, 140.0), // tucano na borda da boia, à direita
    (85.0, 615.0, 150.0), // tatu na beira da água, à esquerda
    (210.0, 795.0, 150.0), // jabuti na água, na frente
    (665.0, 730.0, 120.0), // sapinho na vitória-régia
    (140.0, 470.0, 140.0), // arara na borda da boia, à esquerda
    (850.0, 615.0, 140.0), // lontra na água, à direita
    (520.0, 815.0, 150.0), // boto nadando na frente
    (360.0, 700.0, 140.0), // onça na frente da boia
  ];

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
