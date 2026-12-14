import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/glass_nav_bar.dart';
import '../../../core/design/shell_frame.dart';
import '../../timetable/presentation/admin_timetable.dart';
import '../../auth/domain/session.dart';
import '../../auth/presentation/account_page.dart';
import 'catalog.dart';
import 'overview.dart';
import 'people.dart';

class AdminShell extends StatelessWidget {
  const AdminShell({
    super.key,
    required this.session,
    required this.location,
    this.cycleId,
  });
  final Session session;
  final String location;
  final String? cycleId;

  static const routes = [
    '/admin',
    '/admin/people',
    '/admin/semesters',
    '/admin/account',
  ];
  static const items = <NavItem>[
    (icon: LucideIcons.layoutDashboard, label: 'Overview'),
    (icon: LucideIcons.users, label: 'People'),
    (icon: LucideIcons.bookOpen, label: 'Semesters'),
    (icon: LucideIcons.user2, label: 'Account'),
  ];

  @override
  Widget build(BuildContext context) {
    final timetable = cycleId != null && location.endsWith('/timetable');
    final index = cycleId == null ? routes.indexOf(location) : 2;
    final page = switch (index) {
      1 => PeoplePage(uid: session.uid),
      2 when timetable => AdminTimetable(
        key: ValueKey('plan:$cycleId'),
        cycleId: cycleId!,
      ),
      2 => SemestersPage(key: ValueKey(cycleId), id: cycleId),
      3 => AccountPage(session: session),
      _ => const OverviewPage(),
    };
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) {
          context.go(
            timetable
                ? '/admin/semesters/$cycleId'
                : cycleId == null
                ? routes.first
                : routes[2],
          );
        }
      },
      child: ShellFrame(
        items: items,
        index: index,
        onSelect: (i) => context.go(routes[i]),
        child: page,
      ),
    );
  }
}
