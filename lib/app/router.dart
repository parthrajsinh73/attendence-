import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/backend.dart';
import '../features/admin/presentation/admin_shell.dart';
import '../features/announcements/presentation/announcement_widgets.dart';
import '../features/timetable/presentation/student_timetable.dart';
import '../features/auth/domain/session.dart';
import '../features/auth/presentation/account_page.dart';
import '../features/auth/presentation/auth_providers.dart';
import '../features/auth/presentation/sign_in_page.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(sessionProvider, (_, next) => refresh.value++);
  final router = GoRouter(
    initialLocation: '/access',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(sessionProvider);
      final target = switch (auth) {
        AsyncData(value: null) => '/sign-in',
        AsyncData(value: Session(role: Role.admin)) => '/admin',
        AsyncData(value: Session(role: Role.student)) => '/student',
        _ => '/access',
      };
      final path = state.uri.path;
      if (path == target) return null;
      if ((target == '/admin' || target == '/student') &&
          path.startsWith('$target/')) {
        return null;
      }
      return target;
    },
    routes: [
      GoRoute(path: '/access', builder: (_, state) => const AccessPage()),
      GoRoute(path: '/sign-in', builder: (_, state) => const SignInPage()),
      for (final path in StudentShell.routes)
        GoRoute(
          path: path,
          pageBuilder: (_, state) => NoTransitionPage<void>(
            key: const ValueKey('student'),
            child: _RoleShell(role: Role.student, location: state.uri.path),
          ),
        ),
      for (final path in [
        ...AdminShell.routes,
        '/admin/semesters/:cycleId',
        '/admin/semesters/:cycleId/timetable',
      ])
        GoRoute(
          path: path,
          pageBuilder: (_, state) => NoTransitionPage<void>(
            key: const ValueKey('admin'),
            child: _RoleShell(
              role: Role.admin,
              location: state.uri.path,
              cycleId: state.pathParameters['cycleId'],
            ),
          ),
        ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

class _RoleShell extends ConsumerWidget {
  const _RoleShell({
    required this.role,
    this.location = '/student',
    this.cycleId,
  });
  final String location;
  final String? cycleId;
  final Role role;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(sessionProvider);
    final session = auth.value;
    if (auth is! AsyncData || session == null || session.role != role) {
      return const AccessPage();
    }
    final shell = role == Role.admin
        ? AdminShell(session: session, location: location, cycleId: cycleId)
        : StudentShell(session: session, location: location);
    return KeyedSubtree(
      key: ValueKey(session.uid),
      child: useCloudFunctions
          ? AnnouncementBinding(uid: session.uid, child: shell)
          : shell,
    );
  }
}
