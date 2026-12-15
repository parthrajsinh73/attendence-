import 'dart:io';
import 'package:attendance/features/academics/domain/semester.dart';
import 'package:attendance/features/attendance/domain/attendance.dart';
import 'package:attendance/features/timetable/domain/timetable.dart';

SnapshotBatch<T> batch<T>(List<T> items) =>
    SnapshotBatch(items, cached: false, pending: false);
void check(bool condition, String message) {
  if (!condition) {
    throw StateError(message);
  }
}

void main() {
  final start = DateTime.utc(2026, 12, 7);
  DateTime day(int offset) => start.add(Duration(days: offset));
  final term = Semester('c', 'Fall', start, day(9));
  final schedule = Timetable(
    [
      for (final id in ['a', 'b'])
        Subject(
          id: id,
          cycleId: 'c',
          name: id,
          code: id,
          type: SubjectType.lecture,
          weeklyCount: 0,
          minimum: 75,
        ),
    ],
    [
      for (final id in ['a', 'b'])
        for (int d = 1; d <= 7; d++)
          WeeklySlot(
            id: '$id$d',
            cycleId: 'c',
            subjectId: id,
            weekday: d,
            startMinute: 540,
            endMinute: 600,
            version: 1,
          ),
    ],
    [
      DateChange(
        cycleId: 'c',
        date: day(3),
        slotId: null,
        reason: 'Holiday',
        version: 1,
      ),
      DateChange(
        cycleId: 'c',
        date: day(4),
        slotId: 'a5',
        reason: 'Cancelled',
        version: 1,
      ),
    ],
  );
  AttendanceRecord mark(String uid, String id, int offset, Mark status) =>
      AttendanceRecord(
        userId: uid,
        cycleId: 'c',
        subjectId: id,
        slotId: '$id${day(offset).weekday}',
        date: day(offset),
        status: status,
      );
  Adjustment edit(String uid, int n, int attended, int total) => Adjustment(
    id: '$n',
    userId: uid,
    cycleId: 'c',
    subjectId: 'a',
    total: total,
    attended: attended,
    at: day(n),
    pending: false,
  );
  final marks = [
    mark('s', 'a', 0, Mark.present),
    mark('s', 'b', 1, Mark.absent),
    mark('s', 'a', 2, Mark.cancelled),
    mark('s', 'a', 3, Mark.present),
    mark('s', 'a', 4, Mark.absent),
    mark('s', 'a', 7, Mark.present),
    mark('s', 'a', 9, Mark.absent),
  ];
  final edits = [edit('s', 1, 40, 50), edit('s', 2, 6, 7)];
  final summary = AttendanceBook(
    term,
    schedule,
    day(8),
    batch(marks),
    batch(edits),
  ).summary;
  check(
    summary.overall.label == '80%' &&
        summary.overall.total == 10 &&
        summary.overall.absent == 2,
    'weighted total and latest starting counts',
  );
  check(
    summary.subjects['a']?.present == 8 &&
        summary.subjects['a']?.total == 9 &&
        summary.subjects['b']?.label == '0%',
    'subject totals',
  );
  final group = AttendanceSummary.group(
    term,
    schedule,
    day(8),
    batch([...marks, mark('t', 'a', 7, Mark.absent)]),
    batch([...edits, edit('t', 1, 1, 1)]),
  );
  check(
    group.overall.present == 9 &&
        group.overall.total == 12 &&
        group.overall.label == '75%' &&
        group.subjects['a']?.total == 11,
    'separate student histories and same lecture',
  );
  final past = AttendanceBook(
    term,
    schedule,
    day(99),
    batch(marks),
    batch(edits),
  ).summary;
  check(past.overall.total == 11, 'archive');
  check(
    const ClassCount(0, 3).label == '0%' && const ClassCount().label == '—',
    'zero and empty',
  );
  stdout.writeln(
    'PASS: semester totals, manual revisions, exclusions, subject totals, archived dates and group counts',
  );
}
