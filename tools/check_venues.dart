import '../lib/features/academics/domain/semester.dart';
import '../lib/features/timetable/domain/timetable.dart';
import '../lib/features/reminders/domain/reminder_plan.dart';

void main() {
  final start = DateTime.utc(2026, 12, 14);
  final cycle = Semester(
    'c',
    'Term',
    start,
    start.add(const Duration(days: 6)),
  );
  const subject = Subject(
    id: 's',
    cycleId: 'c',
    name: 'Math',
    code: 'MA',
    type: SubjectType.lecture,
    weeklyCount: 0,
    minimum: 75,
  );
  WeeklySlot slot(int day, [String? venue]) => WeeklySlot.fromMap('slot$day', {
    'cycleId': 'c',
    'subjectId': 's',
    'weekday': day,
    'startMinute': 540,
    'endMinute': 600,
    'version': 1,
    if (venue != null) 'venue': venue,
  });
  final table = Timetable(
    [subject],
    [slot(1), slot(2, '  Hall A  '), slot(3, 'Lab 3'), slot(4, '')],
    [],
  );
  final plan = ReminderPlan(
    'student',
    const ReminderSettings(classes: true),
    start,
  );
  plan.include(cycle, table, (_) => false);
  const base = 'MA · Starts at 09:00 IST';
  final expected = [base, '$base · Hall A', '$base · Lab 3', base];
  if (plan.alerts.length != expected.length) {
    throw StateError('Unexpected reminder count');
  }
  for (final (index, body) in expected.indexed) {
    if (plan.alerts[index].body != body) {
      throw StateError('Wrong venue for day $index');
    }
  }
  final legacy = subject.toMap()..remove('venue');
  if (Subject.fromMap('s', legacy).venue.isNotEmpty)
    throw StateError('Legacy subject has a room');
  final changed = Subject.fromMap('s', {...legacy, 'venue': '  Room 204 '});
  if (changed.toMap()['venue'] != 'Room 204')
    throw StateError('Room lost during save');
  final newPlan = ReminderPlan(
    'student',
    const ReminderSettings(classes: true),
    start,
  );
  newPlan.include(cycle, Timetable([changed], table.slots, []), (_) => false);
  final rooms = ['Room 204', 'Hall A', 'Lab 3', 'Room 204'];
  for (final (index, room) in rooms.indexed) {
    if (newPlan.alerts[index].body != '$base · $room')
      throw StateError('Wrong subject fallback or override');
  }
  print(
    'PASS: subject defaults, separate rooms, legacy slots and cleared overrides',
  );
}
