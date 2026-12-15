import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/glass.dart';
import '../../../core/design/sections.dart';
import '../../../core/design/shell_frame.dart';
import '../../auth/domain/session.dart';
import '../../auth/presentation/account_page.dart';
import '../../academics/domain/semester.dart';
import '../../academics/presentation/catalog_providers.dart';
import '../../attendance/presentation/attendance_explorer.dart';
import '../../attendance/presentation/attendance_summary_card.dart';
import '../../attendance/presentation/attendance_providers.dart';
import '../../attendance/presentation/daily_marks.dart';
import '../../attendance/presentation/subject_totals.dart';
import '../domain/timetable.dart' show weekdayNames;
import 'date_strip.dart';

class StudentShell extends ConsumerWidget {
  const StudentShell({
    super.key,
    required this.session,
    required this.location,
  });
  final Session session;
  final String location;
  static const routes = [
    '/student',
    '/student/calendar',
    '/student/subjects',
    '/student/account',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(saveIssuesProvider, (_, next) {
      next.whenData((issue) {
        if (issue.uid == session.uid) notice(context, issue.message);
      });
    });
    final tab = routes.indexOf(location);
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) context.go(routes.first);
      },
      child: ShellFrame(
        items: const [
          (icon: LucideIcons.home, label: 'Home'),
          (icon: LucideIcons.calendarDays, label: 'Calendar'),
          (icon: LucideIcons.barChart2, label: 'Subjects'),
          (icon: LucideIcons.user2, label: 'Account'),
        ],
        index: tab,
        onSelect: (i) => context.go(routes[i]),
        child: switch (tab) {
          1 || 2 => AttendanceExplorer(
            uid: session.uid,
            initialTab: tab == 1
                ? AttendanceTab.calendar
                : AttendanceTab.subjects,
          ),
          3 => AccountPage(session: session),
          _ => StudentTimetable(uid: session.uid),
        },
      ),
    );
  }
}

class StudentTimetable extends ConsumerStatefulWidget {
  const StudentTimetable({super.key, required this.uid});
  final String uid;
  @override
  ConsumerState<StudentTimetable> createState() => _StudentTimetableState();
}

class _StudentTimetableState extends ConsumerState<StudentTimetable> {
  DateTime? _selected;

  void _choose(DateTime date) =>
      setState(() => _selected = date == campusToday() ? null : date);

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider).value ?? campusToday();
    final day = _selected ?? today;
    final semesters = ref.watch(semestersProvider);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const DaymarkLabel(),
        Heading(
          day == today ? 'Today' : weekdayNames[day.weekday - 1],
          action: day == today
              ? null
              : TextButton(
                  onPressed: () => _choose(today),
                  child: const Text('Today'),
                ),
        ),
        LoadView(
          semesters,
          retry: () => ref.invalidate(semestersProvider),
          builder: (cycles) {
            if (cycles.isEmpty) {
              return const GlassCard(
                child: Text(
                  'Your timetable will appear when a semester is published.',
                ),
              );
            }
            final active = cycles
                .where((cycle) => cycle.phase(day) == Phase.active)
                .firstOrNull;
            final next = cycles.reversed
                .where((cycle) => cycle.start.isAfter(day))
                .firstOrNull;
            final previous = cycles
                .where((cycle) => cycle.end.isBefore(day))
                .firstOrNull;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DateStrip(
                  day: day,
                  first: cycles.last.start.isBefore(today)
                      ? cycles.last.start
                      : today,
                  last: cycles.first.end.isAfter(today)
                      ? cycles.first.end
                      : today,
                  onSelect: _choose,
                ),
                if (active == null) ...[
                  const SectionTitle('Between semesters'),
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('No semester covers this date.'),
                        if (next != null) ...[
                          const SizedBox(height: 14),
                          GlassButton(
                            label: '${next.name} · ${shortDate(next.start)}',
                            onPressed: () => _choose(next.start),
                            icon: LucideIcons.chevronRight,
                          ),
                        ],
                        if (previous != null) ...[
                          const SizedBox(height: 12),
                          GlassButton(
                            label:
                                '${previous.name} · ${shortDate(previous.end)}',
                            onPressed: () => _choose(previous.end),
                            icon: LucideIcons.chevronLeft,
                          ),
                        ],
                      ],
                    ),
                  ),
                ] else
                  _DailySchedule(
                    request: (uid: widget.uid, cycle: active),
                    day: day,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _DailySchedule extends ConsumerWidget {
  const _DailySchedule({required this.request, required this.day});
  final BookRequest request;
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(attendanceProvider(request));
    return LoadView(
      result,
      retry: () => retryAttendance(ref, request),
      builder: (book) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SyncLine(book: book),
            const SizedBox(height: 14),
            AttendanceSummaryCard(
              key: ValueKey((request.uid, book.cycle.id)),
              summary: book.summary,
              compact: true,
            ),
            DailyMarks(request: request, book: book, day: day),
            SectionTitle('Attendance · ${book.cycle.name}'),
            SubjectTotals(request: request, book: book),
          ],
        );
      },
    );
  }
}
