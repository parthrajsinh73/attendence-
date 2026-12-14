import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:workmanager/workmanager.dart';
import 'alarm_service.dart';
import 'reminder_repository.dart';

const refreshTask = 'daymark.reminderRefresh';

@pragma('vm:entry-point')
void reminderWorker() {
  Workmanager().executeTask((task, data) async {
    try {
      await Firebase.initializeApp();
      final user = await FirebaseAuth.instance.authStateChanges().first;
      if (user == null || user.uid != data?['uid']) return true;
      final plan = await ReminderRepository(
        FirebaseFirestore.instance,
      ).fetch(user.uid);
      if (FirebaseAuth.instance.currentUser?.uid == user.uid) {
        await AlarmService.instance.replace(plan, force: true);
      }
      return true;
    } on FirebaseException catch (error) {
      if ([
        'permission-denied',
        'user-disabled',
        'user-not-found',
      ].contains(error.code)) {
        await AlarmService.instance.replace(null);
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  });
}

class ReminderWorker {
  static final _ready = Workmanager().initialize(reminderWorker);
  static Future<void> configure(String? uid) async {
    await _ready;
    if (uid == null) {
      await Workmanager().cancelByUniqueName(refreshTask);
    } else {
      await Workmanager().registerPeriodicTask(
        refreshTask,
        refreshTask,
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
        frequency: const Duration(hours: 6),
        initialDelay: const Duration(hours: 1),
        inputData: {'uid': uid},
      );
    }
  }
}
