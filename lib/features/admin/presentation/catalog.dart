import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/glass.dart';
import '../../academics/domain/semester.dart';
import '../../academics/presentation/catalog_providers.dart';
import 'admin_providers.dart';
import 'components.dart';

String _range(Semester s) => s.openEnded
    ? 'From ${shortDate(s.start)} · End date pending'
    : '${shortDate(s.start)} – ${shortDate(s.end)}';
String _phase(Phase phase) => switch (phase) {
  Phase.active => 'Active',
  Phase.upcoming => 'Upcoming',
  Phase.archived => 'Archived',
};

Future<void> _editSemester(
  BuildContext context,
  WidgetRef ref, [
  Semester? original,
]) async {
  final repo = ref.read(catalogProvider);
  var name = original?.name ?? '';
  final today = campusToday();
  var start = original?.start ?? today;
  var end = original?.end ?? Semester.openEnd;
  final ok = await editPanel(
    context,
    title: original == null ? 'New semester' : 'Edit semester',
    save: 'Save semester',
    fields: (sheet, change) {
      Future<void> pick(bool first) async {
        final current = first
            ? start
            : end == Semester.openEnd
            ? (start.isAfter(today) ? start : today)
            : end;
        final chosen = await showDatePicker(
          context: sheet,
          helpText: first ? 'Start date' : 'Last day',
          initialDate: DateTime(current.year, current.month, current.day),
          firstDate: DateTime(1900),
          lastDate: DateTime(2199, 12, 31),
        );
        if (!sheet.mounted || chosen == null) return;
        final day = DateTime.utc(chosen.year, chosen.month, chosen.day);
        change(() {
          if (first) {
            start = day;
          } else {
            end = day;
          }
        });
      }

      return [
        field('Semester name', name, (v) => name = v, max: 80),
        PanelList([
          PanelRow(
            title: 'Starts',
            detail: shortDate(start),
            leading: LucideIcons.calendar,
            onTap: () => pick(true),
          ),
          PanelRow(
            title: 'Ends',
            detail: end == Semester.openEnd ? 'Set later' : shortDate(end),
            leading: LucideIcons.calendarCheck,
            onTap: () => pick(false),
          ),
        ]),
        if (end != Semester.openEnd)
          TextButton(
            onPressed: () => change(() => end = Semester.openEnd),
            child: const Text('Clear end date'),
          ),
        Text(
          end == Semester.openEnd
              ? 'Leave the end date open until you know it. Edit this semester to set its last day.'
              : 'The semester becomes read-only after its last day in India time.',
        ),
      ];
    },
    onSave: () async {
      if (end.isBefore(start) || end.isBefore(campusToday())) {
        throw StateError('Choose a date range ending today or later.');
      }
      await repo.saveSemester(original?.id, name, start, end);
    },
  );
  if (ok && context.mounted) ref.invalidate(overviewProvider);
}

Future<void> _editSubject(
  BuildContext context,
  WidgetRef ref,
  Semester cycle, [
  Subject? subject,
]) async {
  final repo = ref.read(catalogProvider);
  var name = subject?.name ?? '';
  var code = subject?.code ?? '';
  var venue = subject?.venue ?? '';
  var type = subject?.type ?? SubjectType.lecture;
  var automatic = (subject?.weeklyCount ?? 0) == 0;
  var weekly = automatic ? '' : subject!.weeklyCount.toString();
  var minimum = (subject?.minimum ?? 75).toString();
  final ok = await editPanel(
    context,
    title: subject == null ? 'New subject' : 'Edit subject',
    save: 'Save subject',
    fields: (sheet, change) => [
      field('Subject name', name, (v) => name = v),
      field('Code', code, (v) => code = v, max: 20),
      SegmentedButton<SubjectType>(
        segments: const [
          ButtonSegment(
            value: SubjectType.lecture,
            label: Text('Lecture'),
            icon: Icon(LucideIcons.bookOpen),
          ),
          ButtonSegment(
            value: SubjectType.lab,
            label: Text('Lab'),
            icon: Icon(LucideIcons.flaskConical),
          ),
        ],
        selected: {type},
        showSelectedIcon: false,
        onSelectionChanged: (values) => change(() => type = values.first),
      ),
      TextFormField(
        key: const ValueKey('subjectVenue'),
        initialValue: venue,
        maxLength: Subject.maxVenueLength,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        onChanged: (value) => venue = value,
        decoration: const InputDecoration(
          labelText: 'Classroom / venue',
          floatingLabelBehavior: FloatingLabelBehavior.always,
          hintText: 'Block B, Room 204',
          prefixIcon: Icon(LucideIcons.mapPin, size: 19),
          helperText: 'Optional. Used unless a weekly class has its own room.',
          helperMaxLines: 3,
          counterText: '',
        ),
      ),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        value: automatic,
        onChanged: (v) => change(() => automatic = v),
        title: const Text('Count from timetable'),
        subtitle: const Text(
          'No semester total needed. Attendance uses marked classes and any starting counts you enter.',
        ),
      ),
      if (!automatic)
        field(
          'Sessions per week',
          weekly,
          (v) => weekly = v,
          minValue: 1,
          maxValue: 99,
          max: 2,
        ),
      field(
        'Minimum attendance (%)',
        minimum,
        (v) => minimum = v,
        minValue: 0,
        maxValue: 100,
        max: 3,
      ),
    ],
    onSave: () => repo.saveSubject(
      Subject(
        id: subject?.id,
        cycleId: cycle.id,
        name: name.trim(),
        code: code.trim().toUpperCase(),
        type: type,
        venue: venue.trim(),
        weeklyCount: automatic ? 0 : int.parse(weekly.trim()),
        minimum: int.parse(minimum.trim()),
      ),
    ),
  );
  if (ok && context.mounted) ref.invalidate(overviewProvider);
}

class SemestersPage extends ConsumerWidget {
  const SemestersPage({super.key, this.id});
  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final semesters = ref.watch(semestersProvider);
    final today = ref.watch(todayProvider).value ?? campusToday();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (id == null) ...[
          const Heading(
            'Semesters',
            subtitle: 'Plan dates, subjects and attendance requirements.',
          ),
          GlassButton(
            label: 'New semester',
            icon: LucideIcons.plus,
            primary: true,
            onPressed: () => _editSemester(context, ref),
          ),
          const SizedBox(height: 12),
        ],
        LoadView(
          semesters,
          retry: () => ref.invalidate(semestersProvider),
          builder: (list) {
            if (id != null) {
              final selected = list.where((item) => item.id == id).firstOrNull;
              if (selected == null) {
                return Heading(
                  'Semester unavailable',
                  back: () => context.go('/admin/semesters'),
                );
              }
              return _Details(selected, selected.phase(today));
            }
            if (list.isEmpty) {
              return const GlassCard(
                child: Text(
                  'Create the first semester to start adding subjects.',
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final phase in Phase.values)
                  if (list.any((cycle) => cycle.phase(today) == phase)) ...[
                    SectionTitle(_phase(phase)),
                    PanelList([
                      for (final cycle in list.where(
                        (c) => c.phase(today) == phase,
                      ))
                        PanelRow(
                          title: cycle.name,
                          detail: _range(cycle),
                          leading: phase == Phase.archived
                              ? LucideIcons.archive
                              : LucideIcons.calendarRange,
                          onTap: () =>
                              context.go('/admin/semesters/${cycle.id}'),
                        ),
                    ]),
                  ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details(this.cycle, this.phase);
  final Semester cycle;
  final Phase phase;

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref, [
    Subject? subject,
  ]) async {
    final repo = ref.read(catalogProvider);
    final ok = await confirmChange(
      context,
      subject == null ? 'Delete semester' : 'Delete subject',
      'Permanently delete ${subject?.name ?? cycle.name}? This action cannot be undone.',
      'Delete',
      () => subject == null
          ? repo.deleteSemester(cycle.id)
          : repo.deleteSubject(subject),
    );
    if (ok && context.mounted) {
      ref.invalidate(overviewProvider);
      if (subject == null) context.go('/admin/semesters');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final archived = phase == Phase.archived;
    final subjects = ref.watch(subjectsProvider(cycle.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(
          cycle.name,
          subtitle: _range(cycle),
          back: () => context.go('/admin/semesters'),
          action: archived
              ? null
              : IconButton(
                  tooltip: 'Edit semester',
                  onPressed: () => _editSemester(context, ref, cycle),
                  icon: const Icon(LucideIcons.pencil),
                ),
        ),
        if (archived)
          const GlassCard(
            child: Text(
              'Archived semester. Subjects and attendance are read-only.',
            ),
          )
        else
          GlassButton(
            label: 'Add subject',
            icon: LucideIcons.plus,
            primary: true,
            onPressed: () => _editSubject(context, ref, cycle),
          ),
        const SizedBox(height: 12),
        GlassButton(
          label: archived ? 'View timetable' : 'Manage timetable',
          icon: LucideIcons.calendarClock,
          onPressed: () => context.go('/admin/semesters/${cycle.id}/timetable'),
        ),
        const SectionTitle('Subjects'),
        LoadView(
          subjects,
          retry: () => ref.invalidate(subjectsProvider(cycle.id)),
          builder: (items) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (items.isEmpty)
                const GlassCard(child: Text('No subjects in this semester.'))
              else
                PanelList([
                  for (final s in items)
                    PanelRow(
                      title: s.name,
                      detail:
                          '${s.code}  ·  ${s.type == SubjectType.lab ? 'Lab' : 'Lecture'}\n'
                          '${s.weeklyCount == 0 ? 'From timetable' : '${s.weeklyCount} per week'}  ·  ${s.minimum}% minimum'
                          '${s.venue.isEmpty ? '' : '\n${s.venue}'}',
                      onTap: archived
                          ? null
                          : () => _editSubject(context, ref, cycle, s),
                      trailing: archived
                          ? const Icon(LucideIcons.lock, size: 16)
                          : PopupMenuButton<String>(
                              icon: const Icon(LucideIcons.moreHorizontal),
                              tooltip: 'Subject actions',
                              onSelected: (action) {
                                if (action == 'edit') {
                                  _editSubject(context, ref, cycle, s);
                                } else {
                                  _delete(context, ref, s);
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Edit subject'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete subject'),
                                ),
                              ],
                            ),
                    ),
                ]),
              if (phase == Phase.upcoming && items.isEmpty) ...[
                const SizedBox(height: 20),
                GlassButton(
                  label: 'Delete empty semester',
                  icon: LucideIcons.trash2,
                  onPressed: () => _delete(context, ref),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
