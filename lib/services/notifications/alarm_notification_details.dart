part of 'alarm_service.dart';

AndroidNotificationDetails _buildAndroidDetails({required String body, String? groupKey}) {
  return AndroidNotificationDetails(
    'oneapp_scadenze_channel',
    'Scadenze e Sveglie OneApp',
    channelDescription: 'Notifiche e sveglie per scadenze, ritardi e attività',
    importance: Importance.max,
    priority: Priority.high,
    playSound: true,
    groupKey: groupKey,
    styleInformation: BigTextStyleInformation(body),
  );
}

NotificationDetails _buildNotificationDetails({required String body, String? groupKey}) {
  return NotificationDetails(
    android: _buildAndroidDetails(body: body, groupKey: groupKey),
    iOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
    macOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
  );
}

int _notificationIdFor(int scadenzaId, {int offset = 0}) {
  return scadenzaId * 10 + offset;
}
