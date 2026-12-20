import 'notificacoes_stub.dart'
    if (dart.library.io) 'notificacoes_nativo.dart'
    as impl;

/// Um lembrete agendado: quando, o texto e um rótulo curto para o registro.
typedef Agendamento = ({DateTime quando, String texto, String chave});

/// Notificações locais, sem servidor. No Android e no iPhone usa o
/// `flutter_local_notifications`; na web e nos testes não faz nada.
abstract class Notificacoes {
  /// Prepara o plugin. Devolve a chave da mensagem se o jogo foi aberto por
  /// um lembrete.
  Future<String?> inicia();

  /// Pede a permissão do sistema; true se pode mostrar.
  Future<bool> pedePermissao();

  /// Troca tudo o que está agendado por [lista].
  Future<void> agenda(List<Agendamento> lista);

  Future<void> cancelaTudo();

  bool get disponivel;

  static Notificacoes daPlataforma() =>
      impl.criaNotificacoes() ?? SemNotificacoes();
}

class SemNotificacoes implements Notificacoes {
  @override
  bool get disponivel => false;

  @override
  Future<String?> inicia() async => null;

  @override
  Future<bool> pedePermissao() async => false;

  @override
  Future<void> agenda(List<Agendamento> lista) async {}

  @override
  Future<void> cancelaTudo() async {}
}

/// Para os testes: guarda o que foi agendado.
class NotificacoesMemoria implements Notificacoes {
  NotificacoesMemoria({this.permite = true});

  final bool permite;
  var agendados = <Agendamento>[];
  int pedidos = 0;

  @override
  bool get disponivel => true;

  @override
  Future<String?> inicia() async => null;

  @override
  Future<bool> pedePermissao() async {
    pedidos++;
    return permite;
  }

  @override
  Future<void> agenda(List<Agendamento> lista) async => agendados = [...lista];

  @override
  Future<void> cancelaTudo() async => agendados = [];
}
