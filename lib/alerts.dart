import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

class Alerts {
  final plugin = FlutterLocalNotificationsPlugin();
  bool ready = false;
  int? scheduled;
  bool? audible;
  Future<void> queue = Future.value();

  Future<void> init() async {
    // Windows notification registration can fail outside Dart in locked-down environments.
    if (Platform.isWindows &&
        Platform.environment['HITOKOMA_NO_NOTIFICATIONS'] == '1') {
      return;
    }
    try {
      ready =
          await plugin.initialize(
            const InitializationSettings(
              android: AndroidInitializationSettings('ic_timer'),
              iOS: DarwinInitializationSettings(
                requestAlertPermission: false,
                requestBadgePermission: false,
                requestSoundPermission: false,
              ),
              windows: WindowsInitializationSettings(
                appName: 'ひとコマ',
                appUserModelId: 'jp.tkwebse.hitokoma',
                guid: '881fa197-8324-402e-9915-01c23553be80',
              ),
            ),
          ) ??
          false;
    } catch (_) {
      ready = false;
    }
  }

  NotificationDetails details(bool sound) => NotificationDetails(
    android: AndroidNotificationDetails(
      sound ? 'timer_sound' : 'timer_quiet',
      sound ? '終了のお知らせ' : '終了のお知らせ（消音）',
      importance: Importance.high,
      priority: Priority.high,
      playSound: sound,
      enableVibration: sound,
    ),
    iOS: DarwinNotificationDetails(presentSound: sound),
    windows: WindowsNotificationDetails(
      audio: sound ? null : WindowsNotificationAudio.silent(),
    ),
  );

  // Serialize changes so a late permission response cannot undo a reset.
  void sync(int? end, String label, bool sound, {bool request = false}) {
    queue = queue
        .then((_) async {
          if (!ready || Platform.isWindows) return;
          if (end != null && scheduled == end && sound == audible) return;
          scheduled = null;
          await plugin.cancel(1);
          if (end == null) return;
          final android = plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >();
          final ios = plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >();
          if (request) {
            if (await android?.requestNotificationsPermission() == false) {
              return;
            }
            if (await ios?.requestPermissions(
                  alert: true,
                  sound: true,
                  badge: false,
                ) ==
                false) {
              return;
            }
          }
          if (await android?.areNotificationsEnabled() == false) return;
          if (ios != null &&
              (await ios.checkPermissions())?.isEnabled == false) {
            return;
          }
          if (end <= DateTime.now().millisecondsSinceEpoch) return;
          final exact = await android?.canScheduleExactNotifications() ?? false;
          await plugin.zonedSchedule(
            1,
            'ひとコマ',
            '$labelが終わりました',
            tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, end),
            details(sound),
            androidScheduleMode: exact
                ? AndroidScheduleMode.exactAllowWhileIdle
                : AndroidScheduleMode.inexactAllowWhileIdle,
          );
          scheduled = end;
          audible = sound;
        })
        .catchError((Object _) {
          scheduled = null;
        });
  }

  void finish(int end, String label, bool sound) {
    queue = queue
        .then((_) async {
          if (scheduled == end) {
            scheduled = null;
            return;
          }
          if (Platform.isWindows && ready) {
            try {
              await plugin.show(1, 'ひとコマ', '$labelが終わりました', details(sound));
              return;
            } catch (_) {}
          }
          if (sound) await SystemSound.play(SystemSoundType.alert);
        })
        .catchError((Object _) {});
  }
}
