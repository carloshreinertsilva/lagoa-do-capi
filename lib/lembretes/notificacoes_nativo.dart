import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../l10n/idioma.dart';
import 'notificacoes.dart';

Notificacoes? criaNotificacoes() =>
    Platform.isAndroid || Platform.isIOS ? NotificacoesNativas() : null;

/// Lembretes agendados no próprio aparelho. Os horários vão em UTC (o
/// instante é o mesmo), então não precisa da base de fusos.
class NotificacoesNativas implements Notificacoes {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _pronto = false;

  static const _primeiroId = 100;
  static AndroidNotificationDetails get _canal => AndroidNotificationDetails(
    'lembrete_diario',
    tr('Lembrete diário'),
    channelDescription: tr('Um convite por dia para jogar.'),
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  @override
  bool get disponivel => _pronto;

  @override
  Future<String?> inicia() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _pronto = true;
      final abriu = await _plugin.getNotificationAppLaunchDetails();
      if (abriu?.didNotificationLaunchApp ?? false) {
        return abriu?.notificationResponse?.payload ?? 'lembrete';
      }
    } catch (e) {
      debugPrint('Notificações: $e');
    }
    return null;
  }

  @override
  Future<bool> pedePermissao() async {
    if (!_pronto) return false;
    try {
      if (Platform.isAndroid) {
        final a = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await a?.requestNotificationsPermission() ?? false;
      }
      final i = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await i?.requestPermissions(alert: true, sound: true) ?? false;
    } catch (e) {
      debugPrint('Permissão de notificação: $e');
      return false;
    }
  }

  @override
  Future<void> agenda(List<Agendamento> lista) async {
    if (!_pronto) return;
    try {
      await _plugin.cancelAllPendingNotifications();
      for (final (i, a) in lista.indexed) {
        await _plugin.zonedSchedule(
          id: _primeiroId + i,
          title: 'CapiMatch!',
          body: a.texto,
          payload: a.chave,
          scheduledDate: tz.TZDateTime.from(a.quando, tz.UTC),
          notificationDetails: NotificationDetails(
            android: _canal,
            iOS: const DarwinNotificationDetails(),
          ),
          // Sem alarme exato: não precisa de permissão especial.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('Agendar lembrete: $e');
    }
  }

  @override
  Future<void> cancelaTudo() async {
    if (!_pronto) return;
    try {
      await _plugin.cancelAllPendingNotifications();
    } catch (_) {}
  }
}
