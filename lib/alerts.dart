import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'model.dart';
import 'stages.dart';

/// Stage and goal notifications, handed to Android's alarm manager when a
/// fast starts or changes. Nothing runs in the background: alarms are
/// inexact, so Android batches them with other wake-ups to save battery and
/// may deliver one a few minutes late.
class Alerts {
  final _n = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  String? _planned;

  /// Expands to show the whole message.
  static NotificationDetails _details(String body) => NotificationDetails(
    android: AndroidNotificationDetails(
      'stages',
      'Stages and goal',
      icon: 'ic_stat_fast',
      styleInformation: BigTextStyleInformation(body),
    ),
  );

  Future<void> init() async {
    try {
      _ready =
          await _n.initialize(
            settings: const InitializationSettings(
              android: AndroidInitializationSettings('ic_stat_fast'),
            ),
          ) ??
          false;
    } catch (e) {
      debugPrint('alerts: $e');
    }
  }

  /// Asks for permission on Android 13 and later. Once is enough: Android
  /// remembers the answer.
  Future<void> ask() async {
    if (!_ready) return;
    try {
      await _n
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('alerts: $e');
    }
  }

  /// Replaces the planned alerts with those for [f]. Does nothing when [f]
  /// has not changed since the last call.
  Future<void> plan(Fast? f) async {
    if (!_ready) return;
    final key = f == null ? '' : '${f.id} ${f.start} ${f.goal} ${f.preset}';
    if (key == _planned) return;
    _planned = key;
    try {
      await _n.cancelAll();
      if (f == null) return;
      final now = DateTime.now();
      Future<void> at(int id, DateTime t, String title, String body) async {
        if (!t.isAfter(now)) return;
        await _n.zonedSchedule(
          id: id,
          scheduledDate: tz.TZDateTime.from(t.toUtc(), tz.UTC),
          notificationDetails: _details(body),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: title,
          body: body,
        );
      }

      // A Daniel fast eats vegetables: the fasting stages don't apply.
      for (var i = 1; !f.daniel && i < stages.length; i++) {
        final st = stages[i];
        final h = st.startH.round();
        await at(i, f.start.add(Duration(hours: h)), st.name, switch (h) {
          >= 72 =>
            '$h hours. Drink water and replenish electrolytes. '
                'Fasting this long should be supervised.',
          >= 24 => '$h hours. Drink water and replenish electrolytes.',
          _ => '$h hours',
        });
      }
      if (f.goal != null) {
        await at(100, f.start.add(f.goal!), 'Goal reached', '');
      }
    } catch (e) {
      debugPrint('alerts: $e');
    }
  }
}
