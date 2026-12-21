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
    this.sequenciaNoDia,
  });

  final Notificacoes notificacoes;
  final Ajustes ajustes;
  final PerfilJogador perfil;
  final Analise analise;
  final DateTime Function() relogio;

  /// Dias seguidos que esperam o jogador em uma data (0 se nenhum). Com
  /// sequência esperando, o lembrete daquele dia fala dela.
  final int Function(DateTime dia)? sequenciaNoDia;

  /// Texto e chave (para as estatísticas) do lembrete de [quando].
  (String, String) _mensagem(DateTime quando, int i) {
    final n = sequenciaNoDia?.call(quando) ?? 0;
    if (n > 0) {
      return (
        n == 1
            ? tr('Sua sequência de 1 dia está esperando, Capi!')
            : tr('Sua sequência de {n} dias está esperando, Capi!', {'n': n}),
        'lembrete_sequencia_$i',
      );
    }
    final m = Lembrete.mensagemDo(quando);
    return (tr(m), 'lembrete_${Lembrete.mensagens.indexOf(m)}_$i');
  }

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
        if (_mensagem(quando, i) case (final texto, final chave))
          (quando: quando, texto: texto, chave: chave),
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
