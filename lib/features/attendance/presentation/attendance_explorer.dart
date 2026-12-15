import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/glass.dart';
import '../../../core/design/sections.dart';
import '../../academics/domain/semester.dart';
import '../../academics/presentation/catalog_providers.dart';
import '../../timetable/presentation/date_strip.dart';
import 'attendance_providers.dart';
import 'attendance_summary_card.dart';
import 'daily_marks.dart';
import 'month_grid.dart';
import 'subject_totals.dart';

enum AttendanceTab { calendar, subjects }

class AttendanceExplorer extends ConsumerStatefulWidget {
  const AttendanceExplorer({
    super.key,
    required this.uid,
    required this.initialTab,
    this.readOnlyName,
  });
  final String uid;
  final AttendanceTab initialTab;
  final String? readOnlyName;

  @override
  ConsumerState<AttendanceExplorer> createState() => _ExplorerState();
}

class _ExplorerState extends ConsumerState<AttendanceExplorer> {
  late AttendanceTab _tab = widget.initialTab;
  String? _cycleId;
  DateTime? _selected;
  final _dailyKey = GlobalKey();

  void _showDay(DateTime date, DateTime previous, Semester cycle) {
    setState(() {
      _selected = date;
      _cycleId = cycle.id;
    });
    // Month navigation leaves the month header on screen.
    if (date.month != previous.month || date.year != previous.year) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _dailyKey.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: .1,
        duration: const Duration(milliseconds: 230),
        curve: Curves.easeOut,
      );
    });
  }

  bool get readOnly => widget.readOnlyName != null;

  @override
  void didUpdateWidget(AttendanceExplorer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) _tab = widget.initialTab;
  }

  Semester _semester(List<Semester> cycles, DateTime today) {
    return cycles.where((c) => c.id == _cycleId).firstOrNull ??
        cycles.where((c) => c.phase(today) == Phase.active).firstOrNull ??
        cycles.where((c) => c.phase(today) == Phase.archived).firstOrNull ??
        cycles.last;
  }

  void _chooseCycle(String? id) {
    setState(() {
      _cycleId = id;
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider).value ?? campusToday();
    final all = ref.watch(semestersProvider);
    final calendar = _tab == AttendanceTab.calendar;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
      children: [
        Heading(
          widget.readOnlyName ?? (calendar ? 'Calendar' : 'Subjects'),
          subtitle: readOnly ? 'Attendance · Read-only' : null,
          action: readOnly
              ? IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x),
                )
              : calendar &&
                    (all.value?.any(
                          (item) => item.phase(today) == Phase.active,
                        ) ??
                        false)
              ? TextButton(
                  onPressed: () => _chooseCycle(null),
                  child: const Text('Today'),
                )
              : null,
        ),

        if (readOnly) ...[
          SegmentedButton<AttendanceTab>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: AttendanceTab.calendar,
                label: Text('Calendar'),
              ),
              ButtonSegment(
                value: AttendanceTab.subjects,
                label: Text('Subjects'),
              ),
            ],
            selected: {_tab},
            onSelectionChanged: (choice) => setState(() => _tab = choice.first),
          ),
          const SizedBox(height: 14),
        ],
        LoadView(
          all,
          retry: () => ref.invalidate(semestersProvider),
          builder: (cycles) {
            if (cycles.isEmpty) {
              return const GlassCard(
                child: Text('No semester has been published yet.'),
              );
            }
            final cycle = _semester(cycles, today);
            final day = boundDay(_selected ?? today, cycle.start, cycle.end);
            final request = (uid: widget.uid, cycle: cycle);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  key: ValueKey(cycle.id),
                  initialValue: cycle.id,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Semester'),
                  icon: const Icon(LucideIcons.chevronDown, size: 18),
                  items: [
                    for (final item in cycles)
                      DropdownMenuItem(
                        value: item.id,
                        child: Text(
                          '${item.name} · ${item.phase(today).name}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _chooseCycle,
                ),
                const SizedBox(height: 14),
                _SemesterContent(
                  request: request,
                  tab: _tab,
                  readOnly: readOnly,
                  day: day,
                  dailyKey: _dailyKey,
                  onSelect: (date) => _showDay(date, day, cycle),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SemesterContent extends ConsumerWidget {
  const _SemesterContent({
    required this.request,
    required this.dailyKey,
    required this.tab,
    required this.readOnly,
    required this.day,
    required this.onSelect,
  });
  final BookRequest request;
  final Key dailyKey;
  final AttendanceTab tab;
  final bool readOnly;
  final DateTime day;
  final ValueChanged<DateTime> onSelect;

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
            if (tab == AttendanceTab.calendar) ...[
              MonthGrid(book: book, selected: day, onSelect: onSelect),
              DailyMarks(
                key: dailyKey,
                request: request,
                book: book,
                day: day,
                readOnly: readOnly,
              ),
            ] else ...[
              AttendanceSummaryCard(
                key: ValueKey((request.uid, book.cycle.id)),
                summary: book.summary,
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  readOnly || !book.active
                      ? 'Select a subject to review counts and edit history.'
                      : 'Select a subject to edit base counts or review earlier changes.',
                ),
              ),
              SubjectTotals(request: request, book: book, readOnly: readOnly),
            ],
          ],
        );
      },
    );
  }
}

Future<void> showMemberAttendance(
  BuildContext context,
  String uid,
  String name,
) async {
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (_) => SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: .9,
        child: AttendanceExplorer(
          uid: uid,
          initialTab: AttendanceTab.subjects,
          readOnlyName: name,
        ),
      ),
    ),
  );
}
