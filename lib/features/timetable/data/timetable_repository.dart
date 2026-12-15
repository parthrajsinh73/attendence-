import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../../core/backend.dart';
import '../../academics/data/spark_schedule_writer.dart';
import '../../academics/domain/semester.dart';
import '../domain/timetable.dart';

class TimetableRepository {
  TimetableRepository(this.db, this.functions);
  final FirebaseFirestore db;
  final FirebaseFunctions functions;

  Stream<List<WeeklySlot>> slots(String cycleId) => db
      .collection('timetableSlots')
      .where('cycleId', isEqualTo: cycleId)
      .snapshots()
      .map(
        (batch) => [
          for (final d in batch.docs) WeeklySlot.fromMap(d.id, d.data()),
        ],
      );

  Stream<List<DateChange>> changes(String cycleId) => db
      .collection('timetableExceptions')
      .where('cycleId', isEqualTo: cycleId)
      .snapshots()
      .map(
        (batch) => [for (final d in batch.docs) DateChange.fromMap(d.data())],
      );

  Future<void> _write(
    String action,
    String cycleId,
    Map<String, Object?> input,
  ) async {
    if (!useCloudFunctions) {
      return SparkScheduleWriter(
        db,
      ).write(action, {'cycleId': cycleId, ...input});
    }
    await functions.httpsCallable('manageTimetable').call({
      'action': action,
      'cycleId': cycleId,
      ...input,
    });
  }

  Future<void> saveSlot({
    required String cycleId,
    WeeklySlot? previous,
    required String subjectId,
    required int weekday,
    required String venue,
    required int start,
    required int end,
  }) => _write('saveSlot', cycleId, {
    'slotId': previous?.id,
    'version': previous?.version,
    'subjectId': subjectId,
    'weekday': weekday,
    'startMinute': start,
    'endMinute': end,
    'venue': venue.trim(),
  });

  Future<void> deleteSlot(WeeklySlot slot) => _write(
    'deleteSlot',
    slot.cycleId,
    {'slotId': slot.id, 'version': slot.version},
  );

  Future<void> changeDate(
    String cycleId,
    DateTime day,
    String reason, {
    WeeklySlot? slot,
    DateChange? previous,
  }) => _write('exception', cycleId, {
    'date': dayKey(day),
    'reason': reason.trim(),
    'slotId': slot?.id,
    'slotVersion': slot?.version,
    'version': previous?.version,
  });

  Future<void> restore(DateChange change) => _write('restore', change.cycleId, {
    'date': dayKey(change.date),
    'slotId': change.slotId,
    'version': change.version,
  });
}
