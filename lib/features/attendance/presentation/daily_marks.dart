import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/glass.dart';
import '../../../core/design/sections.dart';
import '../../academics/domain/semester.dart';
import '../../timetable/domain/timetable.dart';
import '../../timetable/presentation/day_list.dart';
import '../domain/attendance.dart';
import 'attendance_providers.dart';

class SyncLine extends StatelessWidget {
  const SyncLine({super.key, required this.book});
  final AttendanceBook book;

  @override
  Widget build(BuildContext context) {
    if (!book.pending && !book.cached) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(
              book.pending ? LucideIcons.clock3 : LucideIcons.cloudOff,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                book.pending
                    ? 'Saved on this device · Waiting to sync'
                    : 'Showing cached attendance',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DailyMarks extends ConsumerWidget {
  const DailyMarks({
    super.key,
    required this.request,
    required this.book,
    required this.day,
    this.readOnly = false,
  });
  final BookRequest request;
  final AttendanceBook book;
  final DateTime day;
  final bool readOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final agenda = book.onDate(day);
    final count = agenda.occurring.length;
    final marked = agenda.occurring
        .where((l) => book.markFor(l) != null)
        .length;
    final editable = !readOnly && book.canEdit(day);
    final archived = book.cycle.phase(book.today) == Phase.archived;
    final future = day.isAfter(book.today);
    final caption = agenda.holiday != null
        ? 'Holiday'
        : count == 0
        ? 'No classes'
        : future
        ? (count == 1 ? '1 class' : '$count classes')
        : '$marked of $count marked';
    void save(Lecture lecture, Mark? mark) {
      try {
        ref
            .read(attendanceRepositoryProvider)
            .mark(request.uid, request.cycle, lecture, mark);
      } catch (error) {
        notice(context, failureText(error));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 12),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              Text(
                '${weekdayNames[day.weekday - 1].substring(0, 3)}, ${shortDate(day)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Semantics(
                liveRegion: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!future && count > 0) ...[
                      SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(
                          value: marked / count,
                          strokeWidth: 2.5,
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: .14),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        caption,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (archived || future && count > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              archived
                  ? 'Archived semester · Read-only'
                  : 'Attendance opens on the day of class.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        if (editable && count > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Tap a selected mark again to clear it.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        DayList(
          schedule: agenda,
          actions: (lecture) {
            if (lecture.cancelled || future) return null;
            final current = book.markFor(lecture);
            if (!editable) {
              return Text(
                current?.label ?? 'Unmarked',
                style: Theme.of(context).textTheme.labelLarge,
              );
            }
            return _Choices(
              current: current,
              subject: lecture.subject.name,
              onChange: (value) => save(lecture, value),
            );
          },
        ),
      ],
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices({
    required this.current,
    required this.subject,
    required this.onChange,
  });
  final Mark? current;
  final String subject;
  final ValueChanged<Mark?> onChange;
  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    return LayoutBuilder(
      builder: (context, box) {
        final stacked = box.maxWidth < 230 * scale;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final status in Mark.values)
                  SizedBox(
                    width: stacked ? box.maxWidth : (box.maxWidth - 12) / 3,
                    child: Semantics(
                      selected: status == current,
                      label: subject,
                      hint: status == current
                          ? 'Tap again to clear mark'
                          : null,
                      child: GlassButton(
                        compact: true,
                        primary: status == current,
                        label: status.label,
                        onPressed: () {
                          onChange(status == current ? null : status);
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}
