import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/design/glass.dart';

import '../../academics/domain/semester.dart';
import '../domain/timetable.dart';

class DayList extends StatelessWidget {
  const DayList({
    super.key,
    required this.schedule,
    this.actions,
    this.holidayAction,
  });
  final DaySchedule schedule;
  final Widget? Function(Lecture lecture)? actions;
  final Widget? holidayAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final holiday = schedule.holiday;
    if (holiday != null) {
      return GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              LucideIcons.calendarOff,
              size: 26,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              holiday.reason,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            const Text(
              'Holiday · No scheduled classes',
              textAlign: TextAlign.center,
            ),
            if (holidayAction != null) ...[
              const SizedBox(height: 16),
              holidayAction!,
            ],
          ],
        ),
      );
    }
    if (schedule.lectures.isEmpty) {
      return const GlassCard(
        child: Text(
          'No classes scheduled for this day.',
          textAlign: TextAlign.center,
        ),
      );
    }
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, lecture) in schedule.lectures.indexed) ...[
            if (index != 0)
              Divider(
                height: 1,
                color: theme.colorScheme.onSurface.withValues(alpha: .12),
              ),
            _LectureRow(lecture, actions?.call(lecture)),
          ],
        ],
      ),
    );
  }
}

class _LectureRow extends StatelessWidget {
  const _LectureRow(this.lecture, this.actions);
  final Lecture lecture;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = t.colorScheme;
    final subject = lecture.subject;
    final reason = lecture.cancellation?.reason ?? '';
    final muted = c.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    clockTime(lecture.slot.startMinute),
                    style: t.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: lecture.cancelled ? muted : c.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    clockTime(lecture.slot.endMinute),
                    style: t.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ],
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject.name,
                      style: t.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        decoration: lecture.cancelled
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${subject.code}  ·  ${subject.type == SubjectType.lab ? 'Lab' : 'Lecture'}',
                      style: t.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                    if (lecture.venue.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              LucideIcons.mapPin,
                              size: 15,
                              color: muted,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              lecture.venue,
                              semanticsLabel: 'Venue, ${lecture.venue}',
                              style: t.textTheme.bodyMedium?.copyWith(
                                color: muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (lecture.cancelled) ...[
                      const SizedBox(height: 8),
                      Text(
                        reason.isEmpty ? 'Cancelled' : 'Cancelled · $reason',
                        style: t.textTheme.labelLarge?.copyWith(color: muted),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (actions != null) ...[const SizedBox(height: 12), actions!],
        ],
      ),
    );
  }
}
