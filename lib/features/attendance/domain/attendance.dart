import '../../academics/domain/semester.dart';
import '../../timetable/domain/timetable.dart';

enum Mark {
  present('Present'),
  absent('Absent'),
  cancelled('Cancelled');

  const Mark(this.label);
  final String label;
}

enum DayProgress { noClass, future, unmarked, partial, complete }

typedef AttendanceKey = ({String uid, String cycleId});

class AttendanceRecord {
  const AttendanceRecord({
    required this.userId,
    required this.cycleId,
    required this.subjectId,
    required this.slotId,
    required this.date,
    required this.status,
  });
  final String userId, cycleId, subjectId, slotId;
  final DateTime date;
  final Mark status;
  String get occurrenceId => '${slotId}_${dayKey(date)}';

  factory AttendanceRecord.fromMap(Map<String, dynamic> data) =>
      AttendanceRecord(
        userId: data['userId'] as String,
        cycleId: data['cycleId'] as String,
        subjectId: data['subjectId'] as String,
        slotId: data['slotId'] as String,
        date: parseDay(data['date'] as String),
        status: Mark.values.byName(data['status'] as String),
      );
}

class Adjustment {
  const Adjustment({
    required this.id,
    required this.userId,
    required this.cycleId,
    required this.subjectId,
    required this.total,
    required this.attended,
    required this.at,
    required this.pending,
  });
  final String id, userId, cycleId, subjectId;
  final int total, attended;
  final DateTime at;
  final bool pending;

  // An offline edit is visible immediately. Committed edits use the server clock.
  static int newestFirst(Adjustment a, Adjustment b) {
    if (a.pending != b.pending) return a.pending ? -1 : 1;
    final byTime = b.at.compareTo(a.at);
    return byTime != 0 ? byTime : b.id.compareTo(a.id);
  }
}

class SnapshotBatch<T> {
  const SnapshotBatch(
    this.items, {
    required this.cached,
    required this.pending,
  });
  final List<T> items;
  final bool cached, pending;
}

class SubjectAttendance {
  const SubjectAttendance(
    this.subject,
    this.history,
    this.present,
    this.absent,
  );
  final Subject subject;
  final List<Adjustment> history;
  final int present, absent;
  int get baseAttended => history.firstOrNull?.attended ?? 0;
  int get baseTotal => history.firstOrNull?.total ?? 0;
  int get attended => baseAttended + present;
  int get total => baseTotal + present + absent;
  int get minimum => subject.minimum;
  int get _margin => attended * 100 - total * minimum;
  bool get below => _margin < 0;
  double? get percentage => total == 0 ? null : attended * 100 / total;

  // All eligibility decisions use exact integer ratios, including the boundary.
  int? get canMiss => minimum == 0
      ? null
      : below
      ? 0
      : _margin ~/ minimum;
  int? get mustAttend {
    if (!below) return 0;
    if (minimum == 100) return null;
    final gain = 100 - minimum;
    return (-_margin + gain - 1) ~/ gain;
  }

  String get percentText {
    final value = percentage;
    if (value == null) return '—';
    if (attended * 100 % total == 0) return '${value.toInt()}%';
    final rounded = value.toStringAsFixed(1);
    if (below && double.parse(rounded) >= minimum) return '<$minimum%';
    if (rounded == '100.0') return '<100%';
    return '$rounded%';
  }

  String get guidance {
    if (minimum == 0) return 'No minimum required';
    if (total == 0) return 'No lectures counted yet';
    if (below) {
      final n = mustAttend;
      if (n == null) return 'An absence puts 100% out of reach';
      return n == 1
          ? 'Attend the next class to reach $minimum%'
          : 'Attend the next $n classes to reach $minimum%';
    }
    final n = canMiss!;
    if (n == 0) return 'Attend the next class to stay at or above $minimum%';
    return n == 1 ? 'You can miss 1 class' : 'You can miss $n classes';
  }
}

// A single projection drives marking, monthly indicators and attendance totals.
class AttendanceBook {
  AttendanceBook(
    this.cycle,
    this.timetable,
    this.today,
    SnapshotBatch<AttendanceRecord> records,
    SnapshotBatch<Adjustment> adjustments,
  ) : pending = records.pending || adjustments.pending,
      cached = records.cached || adjustments.cached {
    final history = <String, List<Adjustment>>{};
    for (final edit in adjustments.items) {
      (history[edit.subjectId] ??= []).add(edit);
    }
    final held = <String, int>{}, attended = <String, int>{};
    final scheduleByDay = <DateTime, DaySchedule>{};
    for (final record in records.items) {
      if (record.date.isAfter(today)) continue;
      final day = scheduleByDay.putIfAbsent(
        record.date,
        () => timetable.onDate(cycle, record.date),
      );
      final valid = day.occurring.any(
        (item) =>
            item.slot.id == record.slotId &&
            item.slot.subjectId == record.subjectId,
      );
      if (!valid) continue;
      _marks[record.occurrenceId] = record.status;
      if (record.status == Mark.cancelled) continue;
      final key = record.subjectId;
      held[key] = (held[key] ?? 0) + 1;
      if (record.status == Mark.present) {
        attended[key] = (attended[key] ?? 0) + 1;
      }
    }
    for (final subject in timetable.subjects) {
      final id = subject.id!;
      final list = history[id] ?? <Adjustment>[];
      list.sort(Adjustment.newestFirst);
      final present = attended[id] ?? 0;
      totals[id] = SubjectAttendance(
        subject,
        list,
        present,
        (held[id] ?? 0) - present,
      );
    }
  }

  final Semester cycle;
  final Timetable timetable;
  final DateTime today;
  final bool pending, cached;
  final _marks = <String, Mark>{};
  final totals = <String, SubjectAttendance>{};
  bool get active => cycle.phase(today) == Phase.active;
  bool canEdit(DateTime day) =>
      active && !day.isAfter(today) && !day.isBefore(cycle.start);
  Mark? markFor(Lecture lecture) => _marks[lecture.occurrenceId];
  DaySchedule onDate(DateTime day) => timetable.onDate(cycle, day);

  DayProgress progress(DateTime day) {
    final classes = onDate(day).occurring.toList();
    if (classes.isEmpty) return DayProgress.noClass;
    if (day.isAfter(today)) return DayProgress.future;
    final count = classes.where((lecture) => markFor(lecture) != null).length;
    if (count == 0) return DayProgress.unmarked;
    return count == classes.length ? DayProgress.complete : DayProgress.partial;
  }
}
