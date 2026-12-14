import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../app/router.dart';
import '../../academics/domain/semester.dart';
import '../../academics/presentation/catalog_providers.dart';
import '../../attendance/presentation/attendance_providers.dart';
import '../../auth/domain/session.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/alarm_service.dart';
import '../data/reminder_repository.dart';
import '../data/worker.dart';
import '../domain/reminder_plan.dart';

final reminderRepository = Provider(
  (ref) => ReminderRepository(FirebaseFirestore.instance),
);
final reminderPrefs = StreamProvider.autoDispose
    .family<ReminderSettings, String>(
      (ref, uid) => ref.watch(reminderRepository).watch(uid),
    );
final permissionProvider = FutureProvider.autoDispose(
  (ref) => AlarmService.instance.permissions(),
);

final _plan = Provider<ReminderPlan?>((ref) {
  final auth = ref.watch(sessionProvider);
  if (auth.isLoading) return null;
  final user = auth.value;
  final today = ref.watch(todayProvider).value ?? campusToday();
  if (user == null || user.role != Role.student) {
    return ReminderPlan('', const ReminderSettings(), today);
  }
  final prefs = ref.watch(reminderPrefs(user.uid)).value;
  if (prefs == null) return null;
  final plan = ReminderPlan(user.uid, prefs, today);
  if (!prefs.enabled) return plan;
  final cycles = ref.watch(semestersProvider).value;
  if (cycles == null) return null;
  for (final cycle in cycles.where((c) => relevant(c, today))) {
    final book = ref
        .watch(attendanceProvider((uid: user.uid, cycle: cycle)))
        .value;
    if (book == null) return null;
    plan.include(cycle, book.timetable, (l) => book.markFor(l) != null);
  }
  return plan;
});

class ReminderBinding extends ConsumerStatefulWidget {
  const ReminderBinding({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<ReminderBinding> createState() => _Binding();
}

class _Binding extends ConsumerState<ReminderBinding> {
  Timer? _timer;
  late final AppLifecycleListener _life;
  bool _force = true;
  String? _workerUser;
  bool _setup = false;

  @override
  void initState() {
    super.initState();
    AlarmService.instance.onTap = () {
      if (mounted) ref.read(routerProvider).go('/student');
    };
    _life = AppLifecycleListener(
      onResume: () {
        ref.invalidate(permissionProvider);
        ref.invalidate(todayProvider);
        _force = true;
        _queue(ref.read(_plan));
      },
    );
    ref.listenManual(_plan, (_, plan) => _queue(plan), fireImmediately: true);
  }

  void _queue(ReminderPlan? plan) {
    _timer?.cancel();
    if (plan == null) return;
    _timer = Timer(const Duration(milliseconds: 120), () async {
      final uid = plan.settings.enabled ? plan.uid : null;
      try {
        await AlarmService.instance.replace(
          uid == null ? null : plan,
          force: _force,
        );
        if (!mounted) return;
        _force = false;
        if (!_setup || uid != _workerUser) {
          await ReminderWorker.configure(uid);
          _workerUser = uid;
          _setup = true;
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(
              content: Text(
                'Could not refresh reminders. Check permissions in Account.',
              ),
            ),
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _life.dispose();
    AlarmService.instance.onTap = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
