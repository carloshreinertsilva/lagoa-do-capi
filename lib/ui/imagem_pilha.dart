import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../l10n/idioma.dart';
import '../services/colecao.dart';
import 'palette.dart';
import 'pilha_capi.dart';

/// Desenha a pilha do jogador com o logo em um PNG de 1080 x 1350.
Future<Uint8List> geraImagemDaPilha(Colecao colecao) async {
  const largura = 1080.0, altura = 1350.0;
  final geo = GeometriaPilha(colecao.chapeuUsado, colecao.bichosGanhos);
  final gravador = ui.PictureRecorder();
  final c = Canvas(gravador);

  c.drawRect(
    const Rect.fromLTWH(0, 0, largura, altura),
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        const Offset(0, altura),
        const [Cores.fundoTopo, Cores.fundoBase],
      ),
  );
  c.drawRect(
    const Rect.fromLTWH(0, altura - 300, largura, 300),
    Paint()..color = Cores.agua.withValues(alpha: 0.32),
  );

  final logo = await imagemDoAsset('assets/marca/logo.webp');
  if (logo == null) {
    textoCentrado(
      c,
      'CapiMatch!',
      150,
      const Color(0xFFFFE08A),
      60,
      largura,
      'Lilita',
    );
  } else {
    const h = 220.0;
    final w = h * logo.width / logo.height;
    desenhaImagem(c, logo, Rect.fromLTWH((largura - w) / 2, 40, w, h));
  }

  // A pilha ocupa o espaço entre o logo e a legenda.
  const area = Rect.fromLTWH(70, 270, largura - 140, 900);
  final l = geo.limites;
  final e = min(7.0, min(area.width / l.width, area.height / l.height));
  final ox = area.center.dx - l.center.dx * e;
  final oy = area.bottom - l.bottom * e;
  Rect tela(Rect r) =>
      Rect.fromLTWH(ox + r.left * e, oy + r.top * e, r.width * e, r.height * e);

  final capi = await imagemDoAsset(assetCapiFeliz);
  if (capi != null) {
    desenhaImagem(
      c,
      capi,
      tela(
        const Rect.fromLTWH(
          0,
          0,
          GeometriaPilha.larguraCapi,
          GeometriaPilha.alturaCapi,
        ),
      ),
    );
  }
  if (geo.retChapeu != null) {
    final img = await imagemDoAsset(geo.chapeu!.asset);
    if (img != null) desenhaImagem(c, img, tela(geo.retChapeu!));
  }
  for (var i = 0; i < geo.retBichos.length; i++) {
    final id = Colecao.bichos[i];
    final r = tela(geo.retBichos[i]);
    final img = await imagemDoAsset(assetBicho(id));
    if (img != null) {
      desenhaImagem(c, img, r);
    } else {
      c.drawCircle(r.center, r.width / 2, Paint()..color = corDoBicho(id));
      _textoEm(c, id[0].toUpperCase(), r);
    }
  }

  textoCentrado(
    c,
    tr('Minha pilha tem {n} de {t} bichos!', {
      'n': geo.bichos,
      't': Colecao.bichos.length,
    }),
    54,
    Cores.texto,
    1215,
    largura,
    'Fredoka',
  );

  final imagem = await gravador.endRecording().toImage(
    largura.toInt(),
    altura.toInt(),
  );
  final dados = await imagem.toByteData(format: ui.ImageByteFormat.png);
  if (dados == null) throw StateError('PNG vazio');
  return dados.buffer.asUint8List();
}

Future<ui.Image?> imagemDoAsset(String asset) async {
  try {
    final dados = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(dados.buffer.asUint8List());
    return (await codec.getNextFrame()).image;
  } catch (_) {
    return null;
  }
}

void desenhaImagem(Canvas c, ui.Image img, Rect destino) => c.drawImageRect(
  img,
  Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
  destino,
  Paint()..filterQuality = FilterQuality.medium,
);

void textoCentrado(
  Canvas c,
  String s,
  double tam,
  Color cor,
  double y,
  double largura,
  String fonte,
) {
  final p = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(fontFamily: fonte, fontSize: tam, color: cor),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: largura - 80);
  p.paint(c, Offset((largura - p.width) / 2, y));
}

void _textoEm(Canvas c, String s, Rect r) {
  final p = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontFamily: 'Lilita',
        fontSize: r.width * 0.5,
        color: Cores.texto,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  p.paint(c, r.center - Offset(p.width / 2, p.height / 2));
}
