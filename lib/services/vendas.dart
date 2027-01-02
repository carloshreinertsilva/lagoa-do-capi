import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../analise/analise.dart';
import '../core/fases.dart';
import '../game/ganchos.dart';
import '../lembretes/lembretes.dart';
import '../ofertas/motor_ofertas.dart';
import '../ofertas/perfil.dart';
import '../shop/carteira.dart';
import '../shop/dinheiro.dart';
import '../shop/loja_service.dart';
import '../shop/produtos.dart';

/// Liga o [MotorOfertas] à loja, aos anúncios e ao registro. Guarda o
/// [PerfilJogador] no aparelho a cada mudança.
class Vendas implements VendasDoJogo {
  Vendas({
    required this.perfil,
    required this.analise,
    required this.dinheiro,
    this.lembretes,
    this.relogio = DateTime.now,
  }) {
    dinheiro.loja.aoComprar = _comprou;
    dinheiro.loja.aoFalhar = (p, motivo) =>
        analise.compraErro(produto: p.id, motivo: motivo);
  }

  /// Carrega o perfil salvo e passa a salvá-lo.
  factory Vendas.carrega(
    SharedPreferences prefs, {
    required Analise analise,
    required Dinheiro dinheiro,
    Lembretes? lembretes,
  }) {
    PerfilJogador perfil;
    try {
      final j = prefs.getString(_chave);
      perfil = j == null
          ? PerfilJogador()
          : PerfilJogador.deJson(jsonDecode(j) as Map<String, Object?>);
    } catch (_) {
      perfil = PerfilJogador();
    }
    perfil.aoMudar = () =>
        unawaited(prefs.setString(_chave, jsonEncode(perfil.paraJson())));
    return Vendas(
      perfil: perfil,
      analise: analise,
      dinheiro: dinheiro,
      lembretes: lembretes,
    );
  }

  static const _chave = 'perfil_jogador';

  final PerfilJogador perfil;
  @override
  final Analise analise;
  final Dinheiro dinheiro;
  Lembretes? lembretes;
  final DateTime Function() relogio;

  Carteira get _c => dinheiro.carteira;
  LojaService get _loja => dinheiro.loja;

  Disponivel get disponivel => Disponivel(
    loja: _loja.disponivel,
    video:
        dinheiro.anuncios.temVideo &&
        perfil.videosDeJogadasHoje(relogio()) <
            MotorOfertas.videosJogadasPorDia,
    videoFerramenta: temVideoFerramenta,
    guardadas: _c.continuacoes,
    martelos: _c.ferramenta(FerramentaLoja.martelo),
  );

  /// Ainda dá para ganhar uma ferramenta por vídeo hoje.
  bool get temVideoFerramenta =>
      dinheiro.anuncios.temVideo &&
      perfil.videosDeFerramentaHoje(relogio()) <
          MotorOfertas.videosFerramentaPorDia;

  @override
  bool get repoeFerramenta => _loja.disponivel || temVideoFerramenta;

  /// Mostra o vídeo e conta no limite do dia; true se foi visto até o fim.
  Future<bool> _assiste(
    BuildContext context,
    String tipo, {
    required bool ferramenta,
  }) async {
    final visto = await dinheiro.anuncios.video(context);
    analise.anuncio(tipo: tipo, completo: visto);
    perfil.video(completo: visto);
    if (visto) perfil.contaVideoPremiado(relogio(), ferramenta: ferramenta);
    return visto;
  }

  /// Uma ferramenta por um vídeo, no meio da fase ou na loja.
  Future<bool> videoFerramenta(BuildContext context, FerramentaLoja f) async {
    if (!temVideoFerramenta) return false;
    if (!await _assiste(context, 'videoFerramenta', ferramenta: true)) {
      return false;
    }
    await _c.somaFerramenta(f, 1);
    return true;
  }

  void _comprou(Produto p) {
    analise.compra(produto: p.id, centavos: p.centavos);
    perfil.comprou(p.centavos);
  }

  // VendasDoJogo.

  @override
  int get guardadas => _c.continuacoes;

  @override
  int iniciaFase(int fase) => perfil.iniciaFase(fase);

  @override
  void terminaFase(
    int fase, {
    required bool venceu,
    required int restantes,
    required int faltou,
    required int estrelas,
    required bool continuou,
  }) {
    perfil.terminaFase(venceu: venceu);
    analise.faseFim(
      fase: fase,
      venceu: venceu,
      jogadasRestantes: restantes,
      faltou: faltou,
      estrelas: estrelas,
      continuou: continuou,
    );
  }

  @override
  void desistiu(int fase, {required int restantes}) {
    perfil.desistiu();
    analise.desistiu(fase: fase, jogadasRestantes: restantes);
  }

  @override
  Oferta? ofertaDerrota(int fase, {required bool jaOfereceu}) =>
      MotorOfertas.derrota(
        perfil,
        fase: fase,
        jaOfereceuNaTentativa: jaOfereceu,
        d: disponivel,
      );

  /// Oferta da pré-fase (só nas fases difíceis).
  Oferta? ofertaPreFase(int fase) => MotorOfertas.preFase(
    perfil,
    fase: fase,
    dificil: Fases.numero(fase).dificuldade == Dificuldade.dificil,
    d: disponivel,
  );

  @override
  void exibiu(Oferta oferta, int fase) {
    perfil.ofertaExibida();
    analise.ofertaExibida(_nome(oferta), fase);
  }

  @override
  void recusou(Oferta oferta, int fase) {
    perfil.ofertaRecusada();
    analise.ofertaRecusada(_nome(oferta), fase);
  }

  /// `derrota_compra`, `pre_fase_video`...: o tipo e o destaque.
  static String _nome(Oferta o) =>
      '${o.tipo}_${_ehVideo(o.principal) ? 'video' : 'compra'}';

  static bool _ehVideo(Opcao o) =>
      o == Opcao.videoJogadas || o == Opcao.videoMartelo;

  @override
  String? preco(Opcao opcao) => switch (opcao) {
    Opcao.comprarJogadas => _loja.preco(Produto.jogadas5),
    Opcao.comprarMartelos => _loja.preco(Produto.martelos3),
    _ => null,
  };

  /// O [BuildContext] onde o vídeo aparece; quem monta as telas preenche.
  BuildContext? Function()? contexto;

  @override
  Future<Pagamento> executa(Opcao opcao, int fase) async {
    final r = await _executa(opcao);
    if (r == Pagamento.ok) {
      perfil.ofertaAceita();
      analise.ofertaAceita(opcao.name, fase);
    }
    return r;
  }

  Future<Pagamento> _executa(Opcao opcao) async {
    switch (opcao) {
      case Opcao.usarGuardada:
        return await _c.usaContinuacao() ? Pagamento.ok : Pagamento.falhou;
      case Opcao.comprarJogadas:
        final r = await _loja.comprar(Produto.jogadas5);
        if (r == ResultadoCompra.pendente) return Pagamento.pendente;
        if (r != ResultadoCompra.ok) return Pagamento.falhou;
        // A compra entrou como um uso guardado: usa agora.
        return await _c.usaContinuacao() ? Pagamento.ok : Pagamento.falhou;
      case Opcao.comprarMartelos:
        final r = await _loja.comprar(Produto.martelos3);
        if (r == ResultadoCompra.pendente) return Pagamento.pendente;
        return r == ResultadoCompra.ok ? Pagamento.ok : Pagamento.falhou;
      case Opcao.videoJogadas || Opcao.videoMartelo:
        final ctx = contexto?.call();
        if (ctx == null || !ctx.mounted) return Pagamento.falhou;
        final ferramenta = opcao == Opcao.videoMartelo;
        if (!await _assiste(ctx, opcao.name, ferramenta: ferramenta)) {
          return Pagamento.falhou;
        }
        if (ferramenta) {
          await _c.somaFerramenta(FerramentaLoja.martelo, 1);
        }
        return Pagamento.ok;
    }
  }

  /// O que mostrar ao sair de uma fase vencida.
  AposVitoria aposVitoria({bool intersticial = false}) =>
      MotorOfertas.aposVitoria(
        perfil,
        agora: relogio(),
        lojaDisponivel: _loja.disponivel,
        jaTemBoasVindas: _c.possui(Produto.pacoteBoasVindas.id),
        lembreteDisponivel: lembretes?.podePedir ?? false,
        intersticial: intersticial,
      );
}
