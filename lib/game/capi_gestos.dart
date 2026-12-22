import 'dart:ui';

/// Os gestos animados do Capi: folhas de quadros feitas a partir do modelo 3D
/// por `tool/arte/capi3d`, em `assets/capi/gestos/<nome>.webp`.
enum GestoCapi {
  aplaudir,
  pulo,
  festa,
  vitoria,
  espanto,
  confuso,
  aceno,
  torcendo,
  nervoso,
  espreguica,
  derrota;

  String get arquivo => 'assets/capi/gestos/$name.webp';
}

/// Uma folha de quadros. Os quadros foram desenhados com a mesma câmera da
/// pintura `feliz.webp`, na metade do tamanho: por isso entrar e sair do
/// gesto não dá salto.
class FolhaGesto {
  const FolhaGesto(this.largura, this.altura, this.segundos, this._n);
  final int largura, altura;

  /// Duração do gesto, ou de uma volta quando ele é um ciclo.
  final double segundos;

  /// Seis números por quadro: x, y, largura e altura na folha, e o canto dele
  /// em relação ao canto da pintura.
  final List<int> _n;

  /// Quantos pixels da pintura valem um da folha.
  static const escala = 2.0;

  int get quadros => _n.length ~/ 6;

  /// Memória da folha aberta.
  int get bytes => largura * altura * 4;

  Rect fonte(int q) => Rect.fromLTWH(
    _n[q * 6].toDouble(),
    _n[q * 6 + 1].toDouble(),
    _n[q * 6 + 2].toDouble(),
    _n[q * 6 + 3].toDouble(),
  );

  /// Onde o quadro entra, em pixels da pintura.
  Rect lugar(int q) => Rect.fromLTWH(
    _n[q * 6 + 4] * escala,
    _n[q * 6 + 5] * escala,
    _n[q * 6 + 2] * escala,
    _n[q * 6 + 3] * escala,
  );
}
