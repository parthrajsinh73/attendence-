import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/glass.dart';
import '../../academics/domain/semester.dart';
import '../../academics/presentation/catalog_providers.dart';
import '../domain/admin_models.dart';
import 'admin_providers.dart';
import 'components.dart';

class OverviewPage extends ConsumerWidget {
  const OverviewPage({super.key});

  Future<void> _compose(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(adminProvider);
    String title = '', body = '';
    while (context.mounted) {
      final ready = await editPanel(
        context,
        title: 'Announcement',
        save: 'Preview',
        fields: (_, _) => [
          field('Title', title, (value) => title = value, max: 80),
          field('Message', body, (value) => body = value, max: 500, lines: 4),
        ],
        onSave: () async {
          title = title.trim();
          body = body.trim();
        },
      );
      if (!ready || !context.mounted) return;
      Delivery? result;
      final sent = await editPanel(
        context,
        title: 'Send to campus?',
        save: 'Send announcement',
        fields: (_, _) => [
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.trim(),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(body.trim()),
              ],
            ),
          ),
          const Text(
            'Goes to all enabled accounts that opted in, including admins. Close to edit.',
          ),
        ],
        onSave: () async {
          result = await repo.broadcast(title, body);
        },
      );
      if (!sent || !context.mounted) continue;
      final delivery = result!;
      notice(
        context,
        delivery.accepted + delivery.failed == 0
            ? 'No subscribed devices.'
            : 'Accepted for delivery on ${delivery.accepted} devices. Failed on ${delivery.failed}.',
      );
      return;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(overviewProvider);
    final cycles = ref.watch(semestersProvider);
    final today = ref.watch(todayProvider).value ?? campusToday();
    final theme = Theme.of(context);
    void refresh() => ref.invalidate(overviewProvider);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Daymark  /  Admin',
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        Heading(
          'Overview',
          action: IconButton(
            tooltip: 'Refresh totals',
            icon: const Icon(LucideIcons.refreshCw),
            onPressed: refresh,
          ),
        ),
        LoadView(
          cycles,
          retry: () => ref.invalidate(semestersProvider),
          builder: (all) {
            final active = all
                .where((s) => s.phase(today) == Phase.active)
                .firstOrNull;
            return PanelList([
              PanelRow(
                leading: LucideIcons.calendarDays,
                title: active?.name ?? 'No active semester',
                detail: active == null
                    ? 'Open semester planning'
                    : 'Active through ${shortDate(active.end)}',
                onTap: () => context.go(
                  active == null
                      ? '/admin/semesters'
                      : '/admin/semesters/${active.id}',
                ),
              ),
            ]);
          },
        ),
        const SizedBox(height: 16),
        GlassButton(
          label: 'New announcement',
          primary: true,
          icon: LucideIcons.megaphone,
          onPressed: () => _compose(context, ref),
        ),
        const SectionTitle('Firebase'),
        LoadView(
          stats,
          retry: refresh,
          builder: (value) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Authentication', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 10),
                    Text(
                      '${value.total} accounts',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        letterSpacing: -.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${value.admins} active admins  ·  ${value.disabled} disabled accounts',
                    ),
                    const SizedBox(height: 18),
                    GlassButton(
                      label: 'Manage people',
                      icon: LucideIcons.users,
                      onPressed: () => context.go('/admin/people'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Firestore', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 10),
                    Text(
                      '${value.documents} documents',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final item in value.counts.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(_collections[item.key] ?? item.key),
                            ),
                            Text(
                              '${item.value}',
                              style: theme.textTheme.titleSmall,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static const _collections = {
    'users': 'User profiles',
    'cycles': 'Semesters',
    'subjects': 'Subjects',
    'timetableSlots': 'Timetable slots',
    'timetableExceptions': 'Timetable changes',
    'attendanceRecords': 'Attendance records',
    'attendanceAdjustments': 'Manual edits',
    'notificationSettings': 'Notification settings',
    'devices': 'Registered devices',
    'catalogState': 'Semester controls',
  };
}
