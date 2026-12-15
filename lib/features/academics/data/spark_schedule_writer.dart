import 'package:cloud_firestore/cloud_firestore.dart';
import '../domain/semester.dart';

typedef _Data = Map<String, dynamic>;
typedef _Doc = QueryDocumentSnapshot<_Data>;

/// Serializes online admin changes. Flutter transactions can only read individual
/// documents, so every editor reads the shared revision before server queries
/// and advances it atomically with its change. Concurrent edits trigger a retry.
class SparkScheduleWriter {
  SparkScheduleWriter(this.db);
  final FirebaseFirestore db;
  static const server = GetOptions(source: Source.server);

  Future<List<_Doc>> _rows(String collection, String cycle) async =>
      (await db
              .collection(collection)
              .where('cycleId', isEqualTo: cycle)
              .get(server))
          .docs;

  Future<void> _unused(
    String field,
    String value,
    List<String> collections,
  ) async {
    for (final name in collections) {
      final found = await db
          .collection(name)
          .where(field, isEqualTo: value)
          .limit(1)
          .get(server);
      if (found.docs.isNotEmpty) {
        throw StateError(
          'Remove linked schedule entries first. Saved attendance must be preserved.',
        );
      }
    }
  }

  Future<void> write(String action, Map<String, dynamic> data) =>
      db.runTransaction<void>((tx) async {
        final guard = db.doc('catalogState/cycles');
        await tx.get(guard);
        if (action.endsWith('Cycle')) {
          await _cycle(tx, action, data);
        } else {
          final id = data['cycleId'] as String;
          final doc = await tx.get(db.doc('cycles/$id'));
          if (!doc.exists) throw StateError('Semester no longer exists.');
          final cycle = Semester.fromMap(id, doc.data()!);
          if (cycle.phase(campusToday()) == Phase.archived) {
            throw StateError('Archived semesters are read-only.');
          }
          if (action.endsWith('Subject')) {
            await _subject(tx, action, data, id);
          } else if (action.endsWith('Slot')) {
            await _slot(tx, action, data, cycle);
          } else {
            await _exception(tx, action, data, cycle);
          }
        }
        tx.set(guard, {
          'changedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });

  bool _hasDay(DateTime start, DateTime end, int weekday) =>
      start.add(Duration(days: (weekday - start.weekday) % 7)).compareTo(end) <=
      0;

  Future<void> _cycle(Transaction tx, String action, _Data data) async {
    final cycles = db.collection('cycles');
    final ref = cycles.doc(data['id'] as String?);
    final all = (await cycles.get(
      server,
    )).docs.map((d) => Semester.fromMap(d.id, d.data())).toList();
    final old = all.where((s) => s.id == ref.id).firstOrNull;
    final today = campusToday();
    if (data['id'] != null && (old == null || old.end.isBefore(today))) {
      throw StateError('This semester is no longer editable.');
    }
    if (action == 'deleteCycle') {
      if (old == null || !old.start.isAfter(today)) {
        throw StateError('Only upcoming semesters can be deleted.');
      }
      await _unused('cycleId', ref.id, [
        'subjects',
        'timetableSlots',
        'timetableExceptions',
        'attendanceRecords',
        'attendanceAdjustments',
      ]);
      tx.delete(ref);
      return;
    }
    final start = parseDay(data['startDate'] as String);
    final end = parseDay(data['endDate'] as String);
    if (end.isBefore(start) || end.isBefore(today)) {
      throw StateError('Check the semester dates.');
    }
    if (old != null && !old.start.isAfter(today) && start.isAfter(old.start)) {
      throw StateError('Keep the days already in progress.');
    }
    for (final other in all) {
      if (other.id != ref.id &&
          !other.start.isAfter(end) &&
          !other.end.isBefore(start)) {
        throw StateError(
          'Dates overlap ${other.name}. Set an end date before the next semester starts.',
        );
      }
    }
    if (old != null && (old.start != start || old.end != end)) {
      for (final row in await _rows('timetableExceptions', ref.id)) {
        final day = parseDay(row['date'] as String);
        if (day.isBefore(start) || day.isAfter(end)) {
          throw StateError(
            'Restore holidays or cancellations outside the new dates first.',
          );
        }
      }
      for (final row in await _rows('timetableSlots', ref.id)) {
        if (!_hasDay(start, end, row['weekday'] as int)) {
          throw StateError('This date range excludes a scheduled weekday.');
        }
      }
    }
    tx.set(ref, {
      ...(Map<String, dynamic>.of(data)..remove('id')),
      'startAt': Timestamp.fromDate(
        start.subtract(const Duration(minutes: 330)),
      ),
      'endExclusive': Timestamp.fromDate(
        end.add(const Duration(minutes: 1110)),
      ),
      if (old == null) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _subject(
    Transaction tx,
    String action,
    _Data data,
    String cycle,
  ) async {
    final ref = db.collection('subjects').doc(data['id'] as String?);
    final rows = await _rows('subjects', cycle);
    final exists = rows.any((s) => s.id == ref.id);
    if (data['id'] != null && !exists) {
      throw StateError('Subject no longer exists.');
    }
    if (action == 'deleteSubject') {
      await _unused('subjectId', ref.id, [
        'timetableSlots',
        'attendanceRecords',
        'attendanceAdjustments',
      ]);
      tx.delete(ref);
      return;
    }
    if (rows.any((s) => s.id != ref.id && s['code'] == data['code'])) {
      throw StateError('That subject code is already taken.');
    }
    final limit = data['weeklyCount'] as int;
    if (exists &&
        limit > 0 &&
        (await _rows(
              'timetableSlots',
              cycle,
            )).where((s) => s['subjectId'] == ref.id).length >
            limit) {
      throw StateError(
        'Remove extra weekly classes before lowering the limit.',
      );
    }
    tx.set(ref, {
      ...(Map<String, dynamic>.of(data)..remove('id')),
      if (!exists) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _slot(
    Transaction tx,
    String action,
    _Data data,
    Semester cycle,
  ) async {
    final ref = db.collection('timetableSlots').doc(data['slotId'] as String?);
    final slots = await _rows('timetableSlots', cycle.id);
    final old = slots.where((s) => s.id == ref.id).firstOrNull;
    if ((data['slotId'] != null && old == null) ||
        old?.data()['version'] != data['version']) {
      throw StateError('The timetable changed. Reopen the class.');
    }
    final removing = action == 'deleteSlot';
    if (old != null &&
        (removing ||
            old['subjectId'] != data['subjectId'] ||
            old['weekday'] != data['weekday'])) {
      await _unused('slotId', ref.id, [
        'attendanceRecords',
        'timetableExceptions',
      ]);
    }
    if (removing) {
      tx.delete(ref);
      return;
    }
    final weekday = data['weekday'] as int;
    if (!_hasDay(cycle.start, cycle.end, weekday)) {
      throw StateError('This weekday is outside the semester.');
    }
    final subject = await tx.get(db.doc('subjects/${data['subjectId']}'));
    if (!subject.exists || subject['cycleId'] != cycle.id) {
      throw StateError('Select a subject in this semester.');
    }
    final limit = subject['weeklyCount'] as int;
    final others = slots.where((s) => s.id != ref.id);
    if (limit > 0 &&
        others.where((s) => s['subjectId'] == subject.id).length >= limit) {
      throw StateError('Increase the weekly limit or use automatic counting.');
    }
    if (others.any(
      (s) =>
          s['weekday'] == weekday &&
          (s['startMinute'] as int) < (data['endMinute'] as int) &&
          (s['endMinute'] as int) > (data['startMinute'] as int),
    )) {
      throw StateError('Another class already uses this time.');
    }
    tx.set(ref, {
      for (final key in [
        'cycleId',
        'subjectId',
        'weekday',
        'startMinute',
        'endMinute',
        'venue',
      ])
        key: data[key],
      'version': (data['version'] as int? ?? 0) + 1,
      if (old == null) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _exception(
    Transaction tx,
    String action,
    _Data data,
    Semester cycle,
  ) async {
    final day = parseDay(data['date'] as String);
    if (day.isBefore(cycle.start) || day.isAfter(cycle.end)) {
      throw StateError('Select a date in this semester.');
    }
    final slot = data['slotId'] as String?;
    final prefix = 'timetableExceptions/${cycle.id}_${dayKey(day)}_';
    final ref = db.doc('$prefix${slot ?? 'holiday'}');
    final old = await tx.get(ref);
    if (old.data()?['version'] != data['version']) {
      throw StateError('The schedule changed. Reopen this date.');
    }
    if (action == 'restore') {
      tx.delete(ref);
      return;
    }
    if (slot != null) {
      final row = await tx.get(db.doc('timetableSlots/$slot'));
      if (!row.exists ||
          row['cycleId'] != cycle.id ||
          row['weekday'] != day.weekday ||
          row['version'] != data['slotVersion']) {
        throw StateError('Reopen this class to see its current schedule.');
      }
      if ((await tx.get(db.doc('${prefix}holiday'))).exists) {
        throw StateError('This date is a holiday.');
      }
    }
    tx.set(ref, {
      for (final key in ['cycleId', 'date', 'slotId', 'reason']) key: data[key],
      'kind': slot == null ? 'holiday' : 'cancellation',
      'version': (data['version'] as int? ?? 0) + 1,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
