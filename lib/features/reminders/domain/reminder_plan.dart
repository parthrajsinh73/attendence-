import '../../academics/domain/semester.dart';
import '../../timetable/domain/timetable.dart';

class ReminderSettings {
  const ReminderSettings({
    this.classes = false,
    this.evening = false,
    this.lead = 10,
    this.minute = 1200,
  });
  final bool classes, evening;
  final int lead, minute;
  bool get enabled => classes || evening;
  factory ReminderSettings.read(Map<String, dynamic>? data) {
    final raw = data?['reminders'] as Map?;
    return ReminderSettings(
      classes: raw?['classes'] == true,
      evening: raw?['evening'] == true,
      lead: raw?['lead'] as int? ?? 10,
      minute: raw?['minute'] as int? ?? 1200,
    );
  }
  Map<String, dynamic> toMap() => {
    'classes': classes,
    'evening': evening,
    'lead': lead,
    'minute': minute,
  };
}

typedef Alert = ({
  String key,
  DateTime at,
  String title,
  String body,
  bool evening,
});
const horizon = 28;

bool relevant(Semester cycle, DateTime today) =>
    !cycle.end.isBefore(today) &&
    cycle.start.isBefore(today.add(const Duration(days: horizon)));

class ReminderPlan {
  ReminderPlan(this.uid, this.settings, this.today);
  final String uid;
  final ReminderSettings settings;
  final DateTime today;
  final alerts = <Alert>[];

  void include(
    Semester cycle,
    Timetable timetable,
    bool Function(Lecture) marked,
  ) {
    for (int i = 0; i < horizon; i++) {
      final day = today.add(Duration(days: i));
      final classes = timetable
          .onDate(cycle, day)
          .occurring
          .where((l) => !marked(l))
          .toList();
      if (classes.isEmpty) continue;
      if (settings.classes) {
        for (final lecture in classes) {
          alerts.add((
            key: lecture.occurrenceId,
            at: lecture.startsAtUtc.subtract(Duration(minutes: settings.lead)),
            title: lecture.subject.name,
            body: [
              lecture.subject.code,
              'Starts at ${clockTime(lecture.slot.startMinute)} IST',
              if (lecture.venue.isNotEmpty) lecture.venue,
            ].join(' · '),
            evening: false,
          ));
        }
      }
      if (settings.evening) {
        alerts.add((
          key: 'evening_${dayKey(day)}',
          at: day.add(Duration(minutes: settings.minute - 330)),
          title: 'Check your attendance',
          body: classes.length == 1
              ? 'One class is unmarked today.'
              : '${classes.length} classes are unmarked today.',
          evening: true,
        ));
      }
    }
  }
}
