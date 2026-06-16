import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();
final StreamController<NotificationResponse> selectNotificationStream =
    StreamController<NotificationResponse>.broadcast();

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse notificationResponse) {
  // ignore: avoid_print
  print(
    'notification(${notificationResponse.id}) action tapped: '
    '${notificationResponse.actionId} with'
    ' payload: ${notificationResponse.payload}',
  );
  if (notificationResponse.input?.isNotEmpty ?? false) {
    // ignore: avoid_print
    print(
      'notification action tapped with input: ${notificationResponse.input}',
    );
  }
}

int _notificationId = 0;

class Notifications {
  static bool _isWorkingCache = false;

  static Future<void> setup() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/app_icon');

    const settings = InitializationSettings(android: androidSettings);

    await flutterLocalNotificationsPlugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: selectNotificationStream.add,
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    final details =
        await flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();

    _isWorkingCache = (details?.didNotificationLaunchApp ?? false) != false;
  }

  static Future<bool> requestPermission() async {
    final android = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    final granted = await android?.requestNotificationsPermission();

    if (granted ?? false) {
      _isWorkingCache = true;
      return true;
    }

    return false;
  }

  static bool get isWorking => _isWorkingCache;

  static Future<void> sendProgress(
    String title,
    String description,
    String descriptionDone,
    int total,
    int Function() getProgress,
  ) async {
    _notificationId++;
    final int progressId = _notificationId;

    Future<void> call(title, description) async {
      await Future<void>.delayed(const Duration(seconds: 1), () async {
        final androidDetails = AndroidNotificationDetails(
          title,
          title,
          channelDescription: description,
          channelShowBadge: false,
          importance: Importance.max,
          priority: Priority.high,
          onlyAlertOnce: true,
          showProgress: true,
          maxProgress: total,
          progress: getProgress(),
        );
        final details = NotificationDetails(android: androidDetails);
        await flutterLocalNotificationsPlugin.show(
          id: progressId,
          title: title,
          body: description,
          notificationDetails: details,
          payload: "item x",
        );
      });
    }

    while (getProgress() < total) {
      await call(title, description);
    }

    await call(title, descriptionDone);
  }
}
