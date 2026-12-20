import '../analise/analise.dart';
import '../l10n/idioma.dart';
import '../ofertas/perfil.dart';
import '../services/ajustes.dart';
import 'lembrete.dart';
import 'notificacoes.dart';

/// O lembrete diário no app: pede a permissão na hora certa, reagenda a cada
/// abertura e obedece ao interruptor de Ajustes (ligado por padrão).
class Lembretes {
  Lembretes({
    required this.notificacoes,
    required this.ajustes,
    required this.perfil,
    required this.analise,
    this.relogio = DateTime.now,
  });

  final Notificacoes notificacoes;
  final Ajustes ajustes;
  final PerfilJogador perfil;
  final Analise analise;
  final DateTime Function() relogio;

  /// Dá para pedir a permissão (aparelho com notificações e interruptor
  /// ligado).
  bool get podePedir => notificacoes.disponivel && ajustes.lembrete;

  /// Prepara as notificações, registra a abertura por lembrete e reagenda.
  Future<void> inicia() async {
    final chave = await notificacoes.inicia();
    if (chave != null) analise.notificacaoAberta(chave);
    await reagenda();
  }

  /// Só agenda depois que a permissão já foi pedida (não incomoda antes).
  Future<void> reagenda() async {
    if (!ajustes.lembrete || !perfil.permissaoLembretePedida) {
      await notificacoes.cancelaTudo();
      return;
    }
    final agora = relogio();
    await notificacoes.agenda([
      for (final (i, quando) in Lembrete.horarios(
        agora,
        horaPreferida: perfil.horaPreferida,
      ).indexed)
        (
          quando: quando,
          texto: tr(Lembrete.mensagemDo(quando)),
          chave:
              'lembrete_${Lembrete.mensagens.indexOf(Lembrete.mensagemDo(quando))}_$i',
        ),
    ]);
  }

  /// Pede a permissão (depois de uma vitória, a partir da 3ª sessão).
  Future<bool> pede() async {
    perfil.marcaPermissaoPedida();
    final ok = await notificacoes.pedePermissao();
    if (!ok) {
      await ajustes.defineLembrete(false);
      return false;
    }
    await reagenda();
    return true;
  }

  /// Interruptor de Ajustes.
  Future<void> define(bool ligado) async {
    await ajustes.defineLembrete(ligado);
    if (ligado) {
      await pede();
      return;
    }
    await reagenda();
  }
}
