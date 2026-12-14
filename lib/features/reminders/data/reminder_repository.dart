import 'package:cloud_firestore/cloud_firestore.dart';
import '../../academics/domain/semester.dart';
import '../../timetable/domain/timetable.dart';
import '../domain/reminder_plan.dart';

class ReminderRepository {
  ReminderRepository(this.db);
  final FirebaseFirestore db;

  Stream<ReminderSettings> watch(String uid) => db
      .doc('notificationSettings/$uid')
      .snapshots()
      .map((snapshot) => ReminderSettings.read(snapshot.data()));

  Future<void> save(String uid, ReminderSettings settings) =>
      db.doc('notificationSettings/$uid').set({
        'userId': uid,
        'reminders': settings.toMap(),
      }, SetOptions(merge: true));

  // Background refresh requires a complete server snapshot. Keep already
  // scheduled local alarms intact if connectivity fails partway through.
  Future<ReminderPlan?> fetch(String uid) async {
    const remote = GetOptions(source: Source.server);
    final account = await db.doc('users/$uid').get(remote);
    if (account.data()?['disabled'] != false ||
        account.data()?['role'] != 'student') {
      return null;
    }
    final prefs = ReminderSettings.read(
      (await db.doc('notificationSettings/$uid').get(remote)).data(),
    );
    final today = campusToday();
    final plan = ReminderPlan(uid, prefs, today);
    if (!prefs.enabled) return plan;
    final cycles = await db.collection('cycles').get(remote);
    for (final doc in cycles.docs) {
      final cycle = Semester.fromMap(doc.id, doc.data());
      if (!relevant(cycle, today)) continue;
      Query<Map<String, dynamic>> scoped(String path) =>
          db.collection(path).where('cycleId', isEqualTo: cycle.id);
      final results = await Future.wait([
        scoped('subjects').get(remote),
        scoped('timetableSlots').get(remote),
        scoped('timetableExceptions').get(remote),
        scoped('attendanceRecords').where('userId', isEqualTo: uid).get(remote),
      ]);
      final timetable = Timetable(
        [
          for (final row in results[0].docs)
            Subject.fromMap(row.id, row.data()),
        ],
        [
          for (final row in results[1].docs)
            WeeklySlot.fromMap(row.id, row.data()),
        ],
        [for (final row in results[2].docs) DateChange.fromMap(row.data())],
      );
      final marked = results[3].docs.map((row) => row.id).toSet();
      plan.include(
        cycle,
        timetable,
        (l) => marked.contains('${uid}_${l.occurrenceId}'),
      );
    }
    return plan;
  }
}
