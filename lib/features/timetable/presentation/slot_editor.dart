import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../academics/domain/semester.dart';
import '../../admin/presentation/components.dart';
import '../data/timetable_repository.dart';
import '../domain/timetable.dart';

Future<int?> editSlot(
  BuildContext context,
  TimetableRepository repository,
  Semester cycle,
  Timetable model,
  int selected, {
  WeeklySlot? previous,
}) async {
  var weekday = previous?.weekday ?? selected;
  var venue = previous?.venue ?? '';
  final preferred = model.subjects
      .where((s) => s.weeklyCount == 0 || model.assigned(s.id!) < s.weeklyCount)
      .firstOrNull;
  var subjectId =
      previous?.subjectId ?? preferred?.id ?? model.subjects.first.id!;
  final daySlots = model.weekday(weekday);
  var start =
      previous?.startMinute ??
      (daySlots.isEmpty ? 540 : daySlots.last.endMinute);
  if (previous == null && start > 1379) start = 540;
  var end = previous?.endMinute ?? start + 60;
  final saved = await editPanel(
    context,
    title: previous == null ? 'Add weekly class' : 'Edit weekly class',
    save: previous == null ? 'Add class' : 'Save changes',
    fields: (sheet, change) {
      Future<void> pick(bool startTime) async {
        final minute = startTime ? start : end;
        final picked = await showTimePicker(
          context: sheet,
          helpText: startTime ? 'Start time · IST' : 'End time · IST',
          initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
        );
        if (!sheet.mounted || picked == null) return;
        change(() {
          final value = picked.hour * 60 + picked.minute;
          if (startTime) {
            final length = end - start;
            if (length > 0 && value + length < 1440) {
              end = value + length;
            }
            start = value;
          } else {
            end = value;
          }
        });
      }

      final subject = model.bySubject[subjectId];
      final count = model.assigned(subjectId);
      return [
        DropdownButtonFormField<String>(
          initialValue: subject == null ? null : subjectId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Subject'),
          icon: const Icon(LucideIcons.chevronDown, size: 18),
          items: [
            for (final item in model.subjects)
              DropdownMenuItem(
                value: item.id,
                child: Text(
                  '${item.code} · ${item.name}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) {
            if (value != null) change(() => subjectId = value);
          },
          validator: (value) => value == null ? 'Select a subject.' : null,
        ),
        if (subject != null)
          Text(
            subject.weeklyCount == 0
                ? '$count scheduled per week'
                : '$count of ${subject.weeklyCount} weekly sessions currently assigned',
          ),
        DropdownButtonFormField<int>(
          initialValue: weekday,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Repeat every'),
          icon: const Icon(LucideIcons.chevronDown, size: 18),
          items: [
            for (final (i, day) in weekdayNames.indexed)
              DropdownMenuItem(value: i + 1, child: Text(day)),
          ],
          onChanged: (value) {
            if (value != null) change(() => weekday = value);
          },
        ),
        TextFormField(
          key: const ValueKey('venue'),
          initialValue: venue,
          maxLength: Subject.maxVenueLength,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          onChanged: (value) => venue = value,
          decoration: InputDecoration(
            labelText: 'Venue for this class',
            floatingLabelBehavior: FloatingLabelBehavior.always,
            hintText: subject?.venue.isNotEmpty == true
                ? subject!.venue
                : 'Block B, Room 204',
            helperText: 'Leave blank to use the subject classroom.',
            helperMaxLines: 2,
            prefixIcon: const Icon(LucideIcons.mapPin, size: 19),
            counterText: '',
          ),
        ),
        PanelList([
          PanelRow(
            title: 'Starts',
            detail: clockTime(start),
            leading: LucideIcons.clock,
            onTap: () => pick(true),
          ),
          PanelRow(
            title: 'Ends',
            detail: clockTime(end),
            leading: LucideIcons.clock3,
            onTap: () => pick(false),
          ),
        ]),
        const Text(
          'Times are in India time. Weekly changes apply across the semester.',
        ),
      ];
    },
    onSave: () async {
      if (end <= start) throw StateError('Choose an end time after the start.');
      final others = model.slots.where((slot) => slot.id != previous?.id);
      if (others.any(
        (s) =>
            s.weekday == weekday && s.startMinute < end && s.endMinute > start,
      )) {
        throw StateError(
          'This overlaps another class on ${weekdayNames[weekday - 1]}.',
        );
      }
      final subject = model.bySubject[subjectId]!;
      if (subject.weeklyCount > 0 &&
          others.where((slot) => slot.subjectId == subjectId).length >=
              subject.weeklyCount) {
        throw StateError(
          'All weekly sessions are assigned. Increase the weekly count in Subjects first.',
        );
      }
      await repository.saveSlot(
        cycleId: cycle.id,
        previous: previous,
        subjectId: subjectId,
        weekday: weekday,
        venue: venue,
        start: start,
        end: end,
      );
    },
  );
  return saved ? weekday : null;
}
