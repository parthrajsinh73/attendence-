import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;
import '../domain/reminder_plan.dart';

typedef PermissionState = ({bool allowed, bool exact});

class AlarmService {
  static final instance = AlarmService._();
  AlarmService._();
  final _plugin = FlutterLocalNotificationsPlugin();
  AndroidFlutterLocalNotificationsPlugin get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()!;
  late final Future<void> ready = _init();
  void Function()? onTap;
  static const _lectures = AndroidNotificationChannel(
    'classes',
    'Upcoming classes',
    description: 'Before lectures and labs',
    importance: Importance.high,
  );
  static const _evening = AndroidNotificationChannel(
    'attendance',
    'Attendance check',
    description: 'Evening reminder for unmarked classes',
  );

  Future<void> _init() async {
    zones.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notice'),
      ),
      onDidReceiveNotificationResponse: (_) => onTap?.call(),
    );
    for (final channel in [_lectures, _evening]) {
      await _android.createNotificationChannel(channel);
    }
  }

  Future<PermissionState> permissions() async {
    await ready;
    return (
      allowed: await _android.areNotificationsEnabled() ?? false,
      exact: await _android.canScheduleExactNotifications() ?? false,
    );
  }

  Future<bool> requestNotifications() async {
    await ready;
    await _android.requestNotificationsPermission();
    return (await permissions()).allowed;
  }

  Future<void> requestExact() async {
    await ready;
    await _android.requestExactAlarmsPermission();
  }

  Future<void> _tail = Future.value();
  int _revision = 0;
  Future<void> replace(ReminderPlan? plan, {bool force = false}) {
    final revision = ++_revision;
    final work = _tail.then((_) => _sync(plan, revision, force));
    _tail = work.catchError((Object _) {});
    return work;
  }

  Future<void> _sync(ReminderPlan? plan, int revision, bool force) async {
    final permission = await permissions();
    bool current() =>
        revision == _revision &&
        (plan == null || FirebaseAuth.instance.currentUser?.uid == plan.uid);
    if (!current()) return;
    final pending = await _plugin.pendingNotificationRequests();
    final old = {
      for (final item in pending)
        if (item.payload?.startsWith('daymark:') == true) item.id: item.payload,
    };
    final now = DateTime.now().toUtc();
    final upcoming = plan == null || !permission.allowed
        ? <Alert>[]
        : (plan.alerts.where((a) => a.at.isAfter(now)).toList()
            ..sort((a, b) => a.at.compareTo(b.at)));
    final wanted = <int, Alert>{};
    for (final alert in upcoming.take(350)) {
      int id = 17;
      for (final unit in alert.key.codeUnits) {
        id = (id * 31 + unit) & 0x3fffffff;
      }
      while (wanted.containsKey(id)) {
        id++;
      }
      wanted[id] = alert;
    }
    for (final id in old.keys.where((id) => !wanted.containsKey(id))) {
      if (!current()) return;
      await _plugin.cancel(id: id);
    }
    for (final entry in wanted.entries) {
      if (!current()) return;
      final a = entry.value;
      final channel = a.evening ? _evening : _lectures;
      Future<void> schedule(bool exact) async {
        final payload =
            'daymark:${jsonEncode([plan!.uid, a.key, a.at.millisecondsSinceEpoch, a.title, a.body, exact])}';
        if (!force && old[entry.key] == payload) return;
        if (!a.at.isAfter(DateTime.now().toUtc())) return;
        await _plugin.zonedSchedule(
          id: entry.key,
          title: a.title,
          body: a.body,
          payload: payload,
          scheduledDate: tz.TZDateTime.from(
            a.at,
            tz.getLocation('Asia/Kolkata'),
          ),
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              channel.id,
              channel.name,
              channelDescription: channel.description,
              importance: channel.importance,
              priority: a.evening ? Priority.defaultPriority : Priority.high,
              icon: 'ic_notice',
            ),
          ),
        );
      }

      try {
        await schedule(permission.exact);
      } on PlatformException catch (e) {
        if (!permission.exact || !e.code.contains('exact')) rethrow;
        await schedule(false);
      }
    }
  }
}
