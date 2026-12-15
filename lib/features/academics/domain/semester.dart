enum Phase { active, upcoming, archived }

enum SubjectType { lecture, lab }

// Calendar dates are encoded as ISO days, independent of the device time zone.
DateTime campusToday() {
  final time = DateTime.now().toUtc().add(const Duration(minutes: 330));
  return DateTime.utc(time.year, time.month, time.day);
}

String dayKey(DateTime day) => DateTime.utc(
  day.year,
  day.month,
  day.day,
).toIso8601String().substring(0, 10);
DateTime parseDay(String value) => DateTime.parse('${value}T00:00:00Z');

class Semester {
  const Semester(this.id, this.name, this.start, this.end);
  final String id, name;
  final DateTime start, end;
  // Keep a sortable upper bound for existing date filters and reminders.
  static final openEnd = DateTime.utc(2199, 12, 31);
  bool get openEnded => end == openEnd;
  Phase phase(DateTime today) => today.isAfter(end)
      ? Phase.archived
      : today.isBefore(start)
      ? Phase.upcoming
      : Phase.active;

  factory Semester.fromMap(String id, Map<String, dynamic> data) => Semester(
    id,
    data['name'] as String,
    parseDay(data['startDate'] as String),
    parseDay(data['endDate'] as String),
  );
}

class Subject {
  const Subject({
    this.id,
    required this.cycleId,
    required this.name,
    required this.code,
    required this.type,
    required this.weeklyCount,
    required this.minimum,
    this.venue = '',
  });
  final String? id;
  final String cycleId, name, code, venue;
  static const maxVenueLength = 80;
  final SubjectType type;
  final int weeklyCount, minimum;

  factory Subject.fromMap(String id, Map<String, dynamic> data) => Subject(
    id: id,
    cycleId: data['cycleId'] as String,
    name: data['name'] as String,
    code: data['code'] as String,
    venue: (data['venue'] as String? ?? '').trim(),
    type: SubjectType.values.byName(data['type'] as String),
    weeklyCount: data['weeklyCount'] as int,
    minimum: data['minimum'] as int,
  );
  Map<String, dynamic> toMap() => {
    'id': id,
    'cycleId': cycleId,
    'name': name,
    'code': code,
    'venue': venue.trim(),
    'type': type.name,
    'weeklyCount': weeklyCount,
    'minimum': minimum,
  };
}
