import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/glass.dart';
import '../../academics/domain/semester.dart';
import '../../academics/presentation/catalog_providers.dart';
import '../../admin/presentation/components.dart';
import '../../admin/presentation/admin_providers.dart';
import '../domain/timetable.dart';
import 'date_strip.dart';
import 'day_list.dart';
import 'slot_editor.dart';
import 'timetable_providers.dart';

enum _View { week, changes }

class AdminTimetable extends ConsumerStatefulWidget {
  const AdminTimetable({super.key, required this.cycleId});
  final String cycleId;
  @override
  ConsumerState<AdminTimetable> createState() => _TimetableState();
}

class _TimetableState extends ConsumerState<AdminTimetable> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  _View _view = _View.week;
  int _weekday = DateTime.monday;
  DateTime? _selected;

  void _changed() {
    if (mounted) ref.invalidate(overviewProvider);
  }

  Future<void> _slot(
    Semester cycle,
    Timetable model, [
    WeeklySlot? previous,
  ]) async {
    final day = await editSlot(
      context,
      ref.read(timetableRepositoryProvider),
      cycle,
      model,
      _weekday,
      previous: previous,
    );
    if (mounted && day != null) {
      setState(() => _weekday = day);
      _changed();
    }
  }

  Future<void> _remove(WeeklySlot slot, String subject) async {
    final repo = ref.read(timetableRepositoryProvider);
    final ok = await confirmChange(
      context,
      'Remove weekly class',
      'Remove $subject every ${weekdayNames[slot.weekday - 1]} at ${clockTime(slot.startMinute)}? To skip only one class, use Date changes.',
      'Remove weekly class',
      () => repo.deleteSlot(slot),
    );
    if (ok) _changed();
  }

  Future<void> _exception(DaySchedule day, [Lecture? lecture]) async {
    final repo = ref.read(timetableRepositoryProvider);
    final previous = lecture == null ? day.holiday : lecture.cancellation;
    var reason = previous?.reason ?? '';
    final date = shortDate(day.day);
    final ok = await editPanel(
      context,
      title: lecture == null
          ? (previous == null ? 'Add holiday' : 'Edit holiday')
          : 'Cancel one class',
      save: lecture == null ? 'Save holiday' : 'Cancel this class',
      fields: (_, _) => [
        if (lecture == null) ...[
          Text(
            'All classes on $date will be off. The weekly timetable stays in place.',
          ),
          field('Holiday name', reason, (v) => reason = v, max: 100),
        ] else ...[
          Text(
            '${lecture.subject.name} · $date\n${lecture.slot.timeRange} IST',
          ),
          TextFormField(
            initialValue: reason,
            onChanged: (v) => reason = v,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Reason (optional)'),
          ),
        ],
      ],
      onSave: () => repo.changeDate(
        widget.cycleId,
        day.day,
        reason,
        slot: lecture?.slot,
        previous: previous,
      ),
    );
    if (ok) _changed();
  }

  Future<void> _restore(DateChange change) async {
    final repo = ref.read(timetableRepositoryProvider);
    final date = shortDate(change.date);
    final ok = await confirmChange(
      context,
      change.holiday ? 'Remove holiday' : 'Restore class',
      change.holiday
          ? 'Resume the timetable on $date? Individually cancelled classes stay cancelled.'
          : 'Put this class back on the student timetable for $date?',
      change.holiday ? 'Remove holiday' : 'Restore class',
      () => repo.restore(change),
    );
    if (ok) _changed();
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider).value ?? campusToday();
    final all = ref.watch(semestersProvider);
    final id = widget.cycleId;
    final schedule = ref.watch(timetableProvider(id));
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.all(20),
      children: [
        LoadView(
          all,
          retry: () => ref.invalidate(semestersProvider),
          builder: (cycles) {
            final cycle = cycles.where((c) => c.id == id).firstOrNull;
            if (cycle == null) {
              return Heading(
                'Semester unavailable',
                back: () => context.go('/admin/semesters'),
              );
            }
            final archived = cycle.phase(today) == Phase.archived;
            final chosen = boundDay(_selected ?? today, cycle.start, cycle.end);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Heading(
                  'Timetable',
                  subtitle:
                      '${cycle.name} · ${archived ? 'Archived · ' : ''}India time',
                  backLabel: 'Back to semester',
                  back: () => context.go('/admin/semesters/$id'),
                ),
                SegmentedButton<_View>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: _View.week, label: Text('Weekly')),
                    ButtonSegment(
                      value: _View.changes,
                      label: Text('Date changes'),
                    ),
                  ],
                  selected: {_view},
                  onSelectionChanged: (value) =>
                      setState(() => _view = value.first),
                ),
                const SizedBox(height: 20),
                LoadView(
                  schedule,
                  retry: () => retryTimetable(ref, id),
                  builder: (model) {
                    if (_view == _View.week) {
                      return _weekly(cycle, model, archived);
                    }
                    return _dates(cycle, model, archived, chosen);
                  },
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _weekly(Semester cycle, Timetable model, bool archived) {
    final slots = model.weekday(_weekday);
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          padding: const EdgeInsets.all(7),
          child: Row(
            children: [
              for (final (i, day) in weekdayNames.indexed)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final selected = i + 1 == _weekday;
                      final count = model.weekday(i + 1).length;
                      final color = selected ? c.onPrimary : c.onSurface;
                      return Semantics(
                        button: true,
                        selected: selected,
                        label: '$day, $count classes',
                        excludeSemantics: true,
                        onTap: () => setState(() => _weekday = i + 1),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => setState(() => _weekday = i + 1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: selected ? c.primary : Colors.transparent,
                            ),
                            child: Column(
                              children: [
                                Text(
                                  day.substring(0, 2),
                                  style: TextStyle(
                                    color: color,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '$count',
                                  style: TextStyle(color: color, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
        SectionTitle(weekdayNames[_weekday - 1]),
        if (model.subjects.isEmpty)
          GlassCard(
            child: Column(
              children: [
                const Text('No subjects in this semester.'),
                if (!archived) ...[
                  const SizedBox(height: 14),
                  GlassButton(
                    label: 'Open subjects',
                    onPressed: () => context.go('/admin/semesters/${cycle.id}'),
                  ),
                ],
              ],
            ),
          )
        else ...[
          if (slots.isEmpty)
            const GlassCard(child: Text('No weekly classes on this day.'))
          else
            PanelList([
              for (final slot in slots)
                Builder(
                  builder: (context) {
                    final subject = model.bySubject[slot.subjectId];
                    final venue = slot.venueFor(subject);
                    final name = subject?.name ?? 'Subject unavailable';
                    return PanelRow(
                      title: slot.timeRange,
                      detail: [
                        name,
                        [
                          if (subject != null) subject.code,
                          if (venue.isNotEmpty) venue,
                        ].join(' · '),
                      ].join('\n'),
                      onTap: archived || subject == null
                          ? null
                          : () => _slot(cycle, model, slot),
                      trailing: archived
                          ? const Icon(LucideIcons.lock, size: 16)
                          : PopupMenuButton<String>(
                              tooltip: 'Weekly class actions',
                              icon: const Icon(LucideIcons.moreHorizontal),
                              onSelected: (choice) {
                                if (choice == 'edit') {
                                  _slot(cycle, model, slot);
                                } else {
                                  _remove(slot, name);
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Edit weekly class'),
                                ),
                                PopupMenuItem(
                                  value: 'remove',
                                  child: Text('Remove weekly class'),
                                ),
                              ],
                            ),
                    );
                  },
                ),
            ]),
          if (!archived) ...[
            const SizedBox(height: 14),
            GlassButton(
              label: 'Add weekly class',
              onPressed: () => _slot(cycle, model),
              primary: true,
              icon: LucideIcons.plus,
            ),
          ],
          const SectionTitle('Weekly assignments'),
          PanelList([
            for (final subject in model.subjects)
              PanelRow(
                title: subject.code,
                detail: subject.name,
                trailing: Text(
                  subject.weeklyCount == 0
                      ? '${model.assigned(subject.id!)} / week'
                      : '${model.assigned(subject.id!)} / ${subject.weeklyCount}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: c.primary,
                  ),
                ),
              ),
          ]),
        ],
      ],
    );
  }

  Widget _dates(
    Semester cycle,
    Timetable model,
    bool archived,
    DateTime selected,
  ) {
    final day = model.onDate(cycle, selected);
    final holiday = day.holiday;
    final changes = model.changes;
    void choose(DateTime date) => setState(() => _selected = date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DateStrip(
          day: selected,
          first: cycle.start,
          last: cycle.end,
          onSelect: choose,
        ),
        SectionTitle(
          '${weekdayNames[selected.weekday - 1]} · ${shortDate(selected)}',
        ),
        DayList(
          schedule: day,
          holidayAction: holiday == null || archived
              ? null
              : GlassButton(
                  label: 'Remove holiday',
                  icon: LucideIcons.undo,
                  onPressed: () => _restore(holiday),
                ),
          actions: archived
              ? null
              : (lecture) {
                  final change = lecture.cancellation;
                  if (change != null) {
                    return GlassButton(
                      label: 'Restore class',
                      icon: LucideIcons.undo,
                      onPressed: () => _restore(change),
                    );
                  }
                  return GlassButton(
                    label: 'Cancel this class',
                    icon: LucideIcons.calendarMinus,
                    onPressed: () => _exception(day, lecture),
                  );
                },
        ),
        if (!archived) ...[
          const SizedBox(height: 14),
          GlassButton(
            label: holiday == null ? 'Add holiday' : 'Edit holiday name',
            icon: LucideIcons.calendarOff,
            primary: holiday == null,
            onPressed: () => _exception(day),
          ),
        ],
        const SectionTitle('All date changes'),
        if (changes.isEmpty)
          const GlassCard(child: Text('No holidays or one-off cancellations.'))
        else
          PanelList([
            for (final change in changes)
              Builder(
                builder: (context) {
                  final slot = model.byId[change.slotId];
                  final subject = model.bySubject[slot?.subjectId];
                  final label = change.holiday
                      ? change.reason
                      : '${subject?.name ?? 'Class'} · Cancelled';
                  final description = [
                    shortDate(change.date),
                    if (slot != null) clockTime(slot.startMinute),
                    if (!change.holiday && change.reason.isNotEmpty)
                      change.reason,
                  ].join(' · ');
                  return PanelRow(
                    title: label,
                    detail: description,
                    leading: change.holiday
                        ? LucideIcons.calendarOff
                        : LucideIcons.calendarMinus,
                    trailing: !archived
                        ? IconButton(
                            tooltip: change.holiday
                                ? 'Remove holiday'
                                : 'Restore class',
                            icon: const Icon(LucideIcons.undo, size: 19),
                            onPressed: () => _restore(change),
                          )
                        : null,
                    onTap: () {
                      choose(change.date);
                      _scroll.animateTo(
                        0,
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOut,
                      );
                    },
                  );
                },
              ),
          ]),
      ],
    );
  }
}
