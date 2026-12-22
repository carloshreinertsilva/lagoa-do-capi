import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../game/capi_gestos_dados.dart';
import '../../game/capi_reacoes.dart';
import '../../ui/kit.dart';
import 'folhas_gestos.dart';

/// Para onde o Capi olha (de -1 a 1 em cada eixo) quando algo acontece em
/// [ponto]. Ele mora no canto de baixo, então o ganho lateral é maior: a
/// coluna do meio da lagoa já conta como "à direita".
Offset direcaoDoOlhar(Offset capi, Offset ponto, Size tela) {
  final d = ponto - capi;
  return Offset(
    (d.dx / (tela.width * 0.45)).clamp(-1.0, 1.0),
    (d.dy / (tela.height * 0.45)).clamp(-1.0, 1.0),
  );
}

/// O Capi do canto da tela, desenhado conforme [reacoes]. Só ele se redesenha
/// por quadro; a tela não é reconstruída. Com as animações desligadas não há
/// tique: a imagem troca e volta sozinha.
class CapiReativo extends StatefulWidget {
  const CapiReativo({super.key, required this.reacoes});
  final CapiReacoes reacoes;

  @override
  State<CapiReativo> createState() => _CapiReativoState();
}

class _CapiReativoState extends State<CapiReativo>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _tique = createTicker(_quadro);
  Duration _antes = Duration.zero;
  Timer? _volta;
  bool _anima = false, _emCena = true;

  /// Relógio do respiro, que não para nem quando a partida recomeça.
  double _respiro = 0;
  final _folhas = <String, _Folha>{};
  final _gestos = FolhasGestos();
  double _confere = 0;
  ReacaoCapi? _ultima;
  final _carregou = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.reacoes
      ..gestoPronto = _gestos.pronta
      ..addListener(_mudou);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _anima = Kit.anima(context);
    widget.reacoes.animado = _anima;
    final conf = createLocalImageConfiguration(context);
    for (final n in [
      for (final i in ImagemCapi.values) i.name,
      for (final o in _olhos.values) o.arquivo,
    ]) {
      _folhas.putIfAbsent(
        n,
        () => _Folha(AssetImage('assets/capi/$n.webp').resolve(conf), () {
          if (mounted) _carregou.value++;
        }),
      );
    }
    _liga();
  }

  @override
  void didUpdateWidget(CapiReativo old) {
    super.didUpdateWidget(old);
    if (old.reacoes == widget.reacoes) return;
    old.reacoes
      ..gestoPronto = null
      ..removeListener(_mudou);
    widget.reacoes
      ..animado = _anima
      ..gestoPronto = _gestos.pronta
      ..addListener(_mudou);
    _mudou();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    _emCena = estado == AppLifecycleState.resumed;
    _liga();
  }

  /// O tique só roda com animação e com o app em cena.
  void _liga() {
    if (_anima && _emCena) {
      _volta?.cancel();
      _volta = null;
      if (!_tique.isActive) {
        _antes = Duration.zero;
        _tique.start();
      }
    } else {
      _tique.stop();
      _mudou();
    }
  }

  void _quadro(Duration agora) {
    // Quadro atrasado não vira um salto.
    final dt = min(0.05, (agora - _antes).inMicroseconds / 1e6);
    _antes = agora;
    _respiro = (_respiro + dt / 2.4) % 1;
    widget.reacoes.avanca(dt);
    // Abre com antecedência as folhas dos próximos gestos.
    _confere -= dt;
    final a = widget.reacoes.atual;
    if (_confere > 0 && a == _ultima) return;
    _confere = 0.1;
    _ultima = a;
    _gestos.prepara(widget.reacoes.provaveis);
  }

  /// Sem animação, um único timer devolve a imagem de sempre.
  void _mudou() {
    if (_anima) return;
    _volta?.cancel();
    _volta = null;
    final a = widget.reacoes.atual;
    if (a == null || a.fim || !_emCena) return;
    _volta = Timer(
      Duration(milliseconds: (a.segundos * 1000).round()),
      () => widget.reacoes.avanca(a.segundos),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.reacoes
      ..gestoPronto = null
      ..removeListener(_mudou);
    _volta?.cancel();
    _tique.dispose();
    _gestos.dispose();
    for (final f in _folhas.values) {
      f.dispose();
    }
    _carregou.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _Pintor(
        widget.reacoes,
        _folhas,
        _gestos,
        () => _anima ? _respiro : null,
        Listenable.merge([widget.reacoes, _carregou]),
      ),
    ),
  );
}

/// Uma imagem do pacote, solta no fim.
class _Folha {
  _Folha(this._fonte, VoidCallback aoChegar) {
    _ouvinte = ImageStreamListener((info, _) {
      _info?.dispose();
      _info = info;
      aoChegar();
    }, onError: (e, _) => debugPrint('Capi: $e'));
    _fonte.addListener(_ouvinte);
  }
  final ImageStream _fonte;
  late final ImageStreamListener _ouvinte;
  ImageInfo? _info;

  ui.Image? get imagem => _info?.image;

  void dispose() {
    _fonte.removeListener(_ouvinte);
    _info?.dispose();
    _info = null;
  }
}

/// Onde ficam os olhos numa pintura (pixels da imagem original) e a folha com
/// as camadas deles, gerada por `tool/arte/olhos_capi.py`.
class _Olhos {
  const _Olhos(this.arquivo, this.origens, this.caixas, this.passo);
  final String arquivo;

  /// Canto da célula de cada olho e a caixa do olho todo, com os cílios.
  final List<Offset> origens;
  final List<Rect> caixas;

  /// Quanto a íris anda quando o olhar chega a 1.
  final Offset passo;

  static const celula = Size(112, 128);
  static const fundo = 0, iris = 1, moldura = 2, palpebra = 3;

  static Rect fonte(int olho, int camada) => Rect.fromLTWH(
    camada * celula.width,
    olho * celula.height,
    celula.width,
    celula.height,
  );
}

/// A triste fica sem olhos móveis: as lágrimas cobrem parte deles.
const _olhos = {
  ImagemCapi.feliz: _Olhos(
    'olhos_feliz',
    [Offset(117, 94), Offset(386, 94)],
    [Rect.fromLTRB(141, 120, 205, 197), Rect.fromLTRB(411, 120, 473, 196)],
    Offset(9, 7),
  ),
  ImagemCapi.comemora: _Olhos(
    'olhos_comemora',
    [Offset(176, 67), Offset(410, 67)],
    [Rect.fromLTRB(204, 95, 260, 159), Rect.fromLTRB(440, 95, 494, 159)],
    Offset(8, 6),
  ),
};

class _Pintor extends CustomPainter {
  _Pintor(
    this.reacoes,
    this.folhas,
    this.gestos,
    this.respiro,
    Listenable quando,
  ) : super(repaint: quando);
  final CapiReacoes reacoes;
  final Map<String, _Folha> folhas;
  final FolhasGestos gestos;

  /// 0 a 1 no ciclo do respiro; nulo = parado.
  final double? Function() respiro;

  static final _tinta = Paint()..filterQuality = FilterQuality.medium;
  // A folha do gesto já está perto do tamanho da tela.
  static final _tintaGesto = Paint()..filterQuality = FilterQuality.low;
  static final _cilio = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas c, Size s) {
    if (s.isEmpty) return;
    final p = reacoes.pose;
    _capi(c, s, p, p);
    // O desenho que sai some por cima, no mesmo lugar do que entrou.
    if (reacoes.saindo case (final antes, final resta)) {
      c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, resta));
      _capi(c, s, antes, p);
      c.restore();
    }
  }

  static const _pintura = Size(616, 720);

  /// Desenha a imagem (ou o quadro do gesto) de [p] com o corpo em [corpo].
  void _capi(Canvas c, Size s, PoseCapi p, PoseCapi corpo) {
    final folhaGesto = p.gesto == null ? null : gestos[p.gesto!];
    // A folha fechou? A pintura da reação segura o lugar.
    final im = folhaGesto == null ? folhas[p.imagem.name]?.imagem : null;
    if (im == null && folhaGesto == null) return;
    final t = im == null
        ? _pintura
        : Size(im.width.toDouble(), im.height.toDouble());
    final h = s.height;
    final k = min(s.width / t.width, h / t.height);

    // Boia e respira, como sempre fez.
    final r = respiro();
    var dy = corpo.dy * h, sx = corpo.sx, sy = corpo.sy;
    if (r != null) {
      final a = r * 2 * pi;
      dy -= 4 * sin(a);
      sx *= 1 + 0.012 * sin(a * 2);
      sy *= 1 + 0.02 * sin(a * 2 + pi / 2);
    }
    c
      ..save()
      ..translate(s.width / 2 + corpo.dx * h, h + dy)
      // O corpo acompanha o olhar: inclina para o lado e estica para cima.
      ..rotate(corpo.giro + 0.06 * corpo.olharX)
      ..scale(k * sx, k * sy * (1 - 0.025 * corpo.olharY))
      ..translate(-t.width / 2, -t.height);
    if (folhaGesto != null) {
      final f = folhasDosGestos[p.gesto!]!;
      c.drawImageRect(
        folhaGesto,
        f.fonte(p.quadro),
        f.lugar(p.quadro),
        _tintaGesto,
      );
    } else {
      c.drawImage(im!, Offset.zero, _tinta);
      final o = _olhos[p.imagem];
      final folha = o == null ? null : folhas[o.arquivo]?.imagem;
      if (o != null && folha != null) {
        for (var i = 0; i < o.origens.length; i++) {
          _olho(c, o, folha, i, p);
        }
      }
    }
    c.restore();
  }

  void _olho(Canvas c, _Olhos o, ui.Image folha, int i, PoseCapi p) {
    final lugar = o.origens[i] & _Olhos.celula;
    void camada(int n, Rect onde) =>
        c.drawImageRect(folha, _Olhos.fonte(i, n), onde, _tinta);

    // Em repouso vale a pintura original, sem nada por cima.
    if (p.olharX != 0 || p.olharY != 0 || p.iris != 1) {
      final centro = o.caixas[i].center;
      camada(_Olhos.fundo, lugar);
      camada(
        _Olhos.iris,
        Rect.fromLTWH(
          centro.dx + (lugar.left - centro.dx) * p.iris,
          centro.dy + (lugar.top - centro.dy) * p.iris,
          lugar.width * p.iris,
          lugar.height * p.iris,
        ).translate(p.olharX * o.passo.dx, p.olharY * o.passo.dy),
      );
      camada(_Olhos.moldura, lugar);
    }
    if (p.palpebra > 0.01) _palpebra(c, o, i, p, camada, lugar);
  }

  /// A pálpebra de cima desce e a de baixo sobe um pouco até se encontrarem;
  /// os cílios vão na borda da de cima.
  void _palpebra(
    Canvas c,
    _Olhos o,
    int i,
    PoseCapi p,
    void Function(int, Rect) camada,
    Rect lugar,
  ) {
    final q = o.caixas[i], k = p.palpebra;
    final fecha = q.top + q.height * 0.66;
    final cima = ui.lerpDouble(q.top, fecha, k)!;
    final baixo = ui.lerpDouble(q.bottom + 8, fecha, k * k)!;
    // Aberta a borda é convexa; fechada vira U, ou ^ quando ele sorri.
    final fechada = ui.lerpDouble(0.17, -0.30, p.sorrisoOlho)!;
    final arco = q.height * ui.lerpDouble(-0.16, fechada, k * k * k)!;

    // Meia largura do olho na altura da borda.
    final v = ((cima - q.center.dy) / (q.height / 2)).clamp(-1.0, 1.0);
    final meia = q.width / 2 * max(0.45, sqrt(1 - v * v));
    final x0 = q.center.dx - meia, x1 = q.center.dx + meia;
    final yp = cima - arco * 0.5, yc = cima + arco * 1.5;

    final pele = Path()
      ..moveTo(lugar.left, lugar.top)
      ..lineTo(lugar.right, lugar.top)
      ..lineTo(lugar.right, yp)
      ..lineTo(x1, yp)
      ..quadraticBezierTo(q.center.dx, yc, x0, yp)
      ..lineTo(lugar.left, yp)
      ..close();
    if (k > 0.05) {
      final d = baixo - cima;
      pele
        ..moveTo(lugar.left, lugar.bottom)
        ..lineTo(lugar.left, yp + d)
        ..lineTo(x0, yp + d)
        ..quadraticBezierTo(q.center.dx, yc + d, x1, yp + d)
        ..lineTo(lugar.right, yp + d)
        ..lineTo(lugar.right, lugar.bottom)
        ..close();
    }
    c
      ..save()
      ..clipPath(pele);
    camada(_Olhos.palpebra, lugar);
    c.restore();
    _cilio
      ..color = const Color(0xFF2A1410).withValues(alpha: min(1, k * 5))
      ..strokeWidth = q.height * 0.1;
    c.drawPath(
      Path()
        ..moveTo(x0, yp)
        ..quadraticBezierTo(q.center.dx, yc, x1, yp),
      _cilio,
    );
  }

  @override
  bool shouldRepaint(_Pintor old) => old.reacoes != reacoes;
}
