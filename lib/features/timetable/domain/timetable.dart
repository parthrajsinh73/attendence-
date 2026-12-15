import '../../academics/domain/semester.dart';

const weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

String clockTime(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

class WeeklySlot {
  const WeeklySlot({
    required this.id,
    required this.cycleId,
    required this.subjectId,
    required this.weekday,
    required this.startMinute,
    required this.endMinute,
    this.venue = '',
    required this.version,
  });

  final String id, cycleId, subjectId;
  final int weekday, startMinute, endMinute, version;
  final String venue;
  String venueFor(Subject? subject) =>
      venue.isEmpty ? (subject?.venue ?? '') : venue;
  String get timeRange => '${clockTime(startMinute)} – ${clockTime(endMinute)}';

  factory WeeklySlot.fromMap(String id, Map<String, dynamic> data) =>
      WeeklySlot(
        id: id,
        cycleId: data['cycleId'] as String,
        subjectId: data['subjectId'] as String,
        weekday: data['weekday'] as int,
        startMinute: data['startMinute'] as int,
        endMinute: data['endMinute'] as int,
        venue: (data['venue'] as String? ?? '').trim(),
        version: data['version'] as int,
      );
}

class DateChange {
  const DateChange({
    required this.cycleId,
    required this.date,
    required this.slotId,
    required this.reason,
    required this.version,
  });
  final String cycleId, reason;
  final String? slotId;
  final DateTime date;
  final int version;
  bool get holiday => slotId == null;

  factory DateChange.fromMap(Map<String, dynamic> data) => DateChange(
    cycleId: data['cycleId'] as String,
    date: parseDay(data['date'] as String),
    slotId: data['slotId'] as String?,
    reason: data['reason'] as String,
    version: data['version'] as int,
  );
}

class Lecture {
  const Lecture(this.day, this.slot, this.subject, this.cancellation);
  final DateTime day;
  final WeeklySlot slot;
  final Subject subject;
  final DateChange? cancellation;
  String get occurrenceId => '${slot.id}_${dayKey(day)}';
  String get venue => slot.venueFor(subject);
  bool get cancelled => cancellation != null;
  DateTime get startsAtUtc =>
      day.add(Duration(minutes: slot.startMinute - 330));
  DateTime get endsAtUtc => day.add(Duration(minutes: slot.endMinute - 330));
}

class DaySchedule {
  const DaySchedule(this.day, this.holiday, this.lectures);
  final DateTime day;
  final DateChange? holiday;
  final List<Lecture> lectures;
  Iterable<Lecture> get occurring =>
      lectures.where((lecture) => !lecture.cancelled);
}

class Timetable {
  Timetable(
    this.subjects,
    List<WeeklySlot> entries,
    List<DateChange> exceptions,
  ) : slots = List.of(entries)
        ..sort((a, b) => a.startMinute.compareTo(b.startMinute)),
      changes = List.of(exceptions)..sort((a, b) => a.date.compareTo(b.date));

  final List<Subject> subjects;
  final List<WeeklySlot> slots;
  final List<DateChange> changes;
  late final Map<String, Subject> bySubject = {
    for (final subject in subjects) subject.id!: subject,
  };
  late final Map<String, WeeklySlot> byId = {
    for (final slot in slots) slot.id: slot,
  };
  late final Map<(String, String?), DateChange> _overrides = {
    for (final change in changes) (dayKey(change.date), change.slotId): change,
  };

  List<WeeklySlot> weekday(int number) =>
      slots.where((slot) => slot.weekday == number).toList();
  int assigned(String subjectId) =>
      slots.where((slot) => slot.subjectId == subjectId).length;

  DaySchedule onDate(Semester cycle, DateTime date) {
    final day = DateTime.utc(date.year, date.month, date.day);
    if (day.isBefore(cycle.start) || day.isAfter(cycle.end)) {
      return DaySchedule(day, null, const []);
    }
    final key = dayKey(day);
    final holiday = _overrides[(key, null)];
    if (holiday != null) return DaySchedule(day, holiday, const []);
    return DaySchedule(day, null, [
      for (final slot in weekday(day.weekday))
        if (slot.cycleId == cycle.id && bySubject.containsKey(slot.subjectId))
          Lecture(
            day,
            slot,
            bySubject[slot.subjectId]!,
            _overrides[(key, slot.id)],
          ),
    ]);
  }
}
