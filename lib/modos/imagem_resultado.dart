import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../l10n/idioma.dart';
import '../ui/imagem_pilha.dart';
import '../ui/palette.dart';
import '../ui/pilha_capi.dart';

/// O resultado do Desafio do dia em um PNG quadrado de 1080 px.
Future<Uint8List> geraImagemDoDesafio({
  required int pontos,
  required String data,
}) async {
  const lado = 1080.0;
  final gravador = ui.PictureRecorder();
  final c = Canvas(gravador);

  c.drawRect(
    const Rect.fromLTWH(0, 0, lado, lado),
    Paint()
      ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, lado), const [
        Cores.fundoTopo,
        Cores.fundoBase,
      ]),
  );
  c.drawRect(
    const Rect.fromLTWH(0, lado - 220, lado, 220),
    Paint()..color = Cores.agua.withValues(alpha: 0.32),
  );

  final logo = await imagemDoAsset('assets/marca/logo.webp');
  if (logo == null) {
    textoCentrado(
      c,
      'CapiMatch!',
      130,
      const Color(0xFFFFE08A),
      50,
      lado,
      'Lilita',
    );
  } else {
    const h = 190.0;
    final w = h * logo.width / logo.height;
    desenhaImagem(c, logo, Rect.fromLTWH((lado - w) / 2, 40, w, h));
  }

  textoCentrado(c, tr('Desafio do dia'), 72, Cores.ouro, 260, lado, 'Lilita');
  textoCentrado(c, data, 44, Cores.suave, 345, lado, 'Fredoka');
  textoCentrado(c, milhar(pontos), 170, Cores.texto, 415, lado, 'Lilita');
  textoCentrado(c, tr('pontos'), 52, Cores.suave, 610, lado, 'Fredoka');

  final capi = await imagemDoAsset(assetCapiFeliz);
  if (capi != null) {
    const h = 300.0;
    final w = h * capi.width / capi.height;
    desenhaImagem(c, capi, Rect.fromLTWH((lado - w) / 2, 690, w, h));
  }
  textoCentrado(
    c,
    tr('Consegue fazer mais?'),
    48,
    Cores.texto,
    995,
    lado,
    'Fredoka',
  );

  final imagem = await gravador.endRecording().toImage(
    lado.toInt(),
    lado.toInt(),
  );
  final dados = await imagem.toByteData(format: ui.ImageByteFormat.png);
  if (dados == null) throw StateError('PNG vazio');
  return dados.buffer.asUint8List();
}
