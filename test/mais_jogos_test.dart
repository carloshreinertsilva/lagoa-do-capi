import 'dart:io';

import 'package:capimatch/promo/mais_jogos.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no iPhone, só jogos da App Store, sem link da Play', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(jogosNaLoja.map((j) => j.link), [
      'https://apps.apple.com/app/id6844103334',
      'https://apps.apple.com/app/id6845125037',
      'https://apps.apple.com/app/id6845837345',
    ]);
  });

  test('no Android, links da Play e ícones existentes', () {
    expect(jogosNaLoja.map((j) => j.id), [
      'capiblocks',
      'capiwisp',
      'capifind',
    ]);
    for (final j in jogosDoCapi) {
      expect(j.link, startsWith('https://play.google.com/'));
      expect(File(j.icone).existsSync(), isTrue, reason: j.id);
    }
  });
}
