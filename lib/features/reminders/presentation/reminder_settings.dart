import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/glass.dart';
import '../../admin/presentation/components.dart';
import '../../timetable/domain/timetable.dart';
import '../data/alarm_service.dart';
import '../domain/reminder_plan.dart';
import 'reminder_providers.dart';

class ReminderControls extends ConsumerWidget {
  const ReminderControls({super.key, required this.uid});
  final String uid;

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    ReminderSettings original,
  ) async {
    var classes = original.classes, evening = original.evening;
    var lead = original.lead.toString();
    var time = original.minute;
    final repo = ref.read(reminderRepository);
    await editPanel(
      context,
      title: 'Reminders',
      save: 'Save reminders',
      fields: (sheet, change) => [
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Before each class'),
          value: classes,
          onChanged: (v) => change(() => classes = v),
        ),
        if (classes)
          field(
            'Minutes before class',
            lead,
            (v) => lead = v,
            minValue: 1,
            maxValue: 120,
            max: 3,
          ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Evening check'),
          subtitle: const Text('Only when attendance is still unmarked.'),
          value: evening,
          onChanged: (v) => change(() => evening = v),
        ),
        if (evening)
          PanelRow(
            title: '${clockTime(time)} IST',
            leading: LucideIcons.clock,
            detail: 'Choose a time from 17:00 to 23:59',
            onTap: () async {
              final selected = await showTimePicker(
                context: sheet,
                initialTime: TimeOfDay(hour: time ~/ 60, minute: time % 60),
              );
              if (selected != null && sheet.mounted) {
                change(() => time = selected.hour * 60 + selected.minute);
              }
            },
          ),
        const Text(
          'Holidays, cancellations and classes you already marked are skipped.',
        ),
      ],
      onSave: () async {
        if (evening && time < 1020) {
          throw StateError('Choose an evening time from 17:00 to 23:59.');
        }
        final settings = ReminderSettings(
          classes: classes,
          evening: evening,
          lead: classes ? int.parse(lead.trim()) : original.lead,
          minute: evening ? time : original.minute,
        );
        if (settings.enabled &&
            !(await AlarmService.instance.requestNotifications())) {
          throw StateError(
            'Allow notifications for Daymark in Android settings, then try again.',
          );
        }
        if (!context.mounted) return;
        ref.invalidate(permissionProvider);
        unawaited(
          repo.save(uid, settings).catchError((Object error) {
            if (context.mounted) {
              notice(
                context,
                'Reminder settings could not sync. Check your account and try again.',
              );
            }
          }),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(reminderPrefs(uid));
    final permission = ref.watch(permissionProvider);
    return LoadView(
      settings,
      retry: () => ref.invalidate(reminderPrefs(uid)),
      builder: (prefs) {
        final text = [
          if (prefs.classes) '${prefs.lead} min before class',
          if (prefs.evening) 'Evening at ${clockTime(prefs.minute)} IST',
        ];
        final access = permission.value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelRow(
              title: 'Reminders',
              leading: LucideIcons.bell,
              detail: text.isEmpty ? 'Off' : text.join(' · '),
              onTap: () => _edit(context, ref, prefs),
            ),
            if (prefs.enabled && access != null) ...[
              if (!access.allowed)
                GlassButton(
                  label: 'Allow notifications',
                  onPressed: () => _edit(context, ref, prefs),
                )
              else if (!access.exact) ...[
                const Text(
                  'Android may delay reminders. Allow alarms for more precise timing.',
                ),
                const SizedBox(height: 10),
                GlassButton(
                  label: 'Allow exact alarms',
                  icon: LucideIcons.clock3,
                  onPressed: () async {
                    try {
                      await AlarmService.instance.requestExact();
                      if (context.mounted) ref.invalidate(permissionProvider);
                    } catch (_) {
                      if (context.mounted) {
                        notice(
                          context,
                          'Approximate reminders are still enabled.',
                        );
                      }
                    }
                  },
                ),
              ] else
                const Text('Exact alarms enabled'),
            ],
            if (permission.hasError)
              TextButton(
                onPressed: () => ref.invalidate(permissionProvider),
                child: const Text('Retry permission check'),
              ),
          ],
        );
      },
    );
  }
}
