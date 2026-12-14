import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/glass.dart';
import '../../auth/domain/session.dart';
import '../../attendance/presentation/attendance_explorer.dart';
import '../domain/admin_models.dart';
import 'admin_providers.dart';
import 'components.dart';

class PeoplePage extends ConsumerStatefulWidget {
  const PeoplePage({super.key, required this.uid});
  final String uid;
  @override
  ConsumerState<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends ConsumerState<PeoplePage> {
  final _search = TextEditingController();
  Timer? _timer;
  String _query = '';
  final _history = <String?>[null];
  Search get _page => (query: _query, cursor: _history.last);

  @override
  void dispose() {
    _timer?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _start(String term) {
    _timer?.cancel();
    setState(() {
      _query = term.trim();
      _history
        ..clear()
        ..add(null);
    });
  }

  void _refresh() {
    _start(_search.text);
    ref.invalidate(directoryProvider);
    ref.invalidate(overviewProvider);
  }

  Future<void> _create() async {
    final repo = ref.read(adminProvider);
    var name = '', email = '';
    Member? created;
    final ok = await editPanel(
      context,
      title: 'Add student',
      save: 'Create account',
      fields: (_, _) => [
        field('Full name', name, (text) => name = text),
        field('Email', email, (text) => email = text, email: true, max: 254),
        const Text(
          'After creating the account, you can send a link for the student to set their password.',
        ),
      ],
      onSave: () async {
        created = await repo.create(name, email);
      },
    );
    if (!ok || !mounted) return;
    _search.clear();
    _refresh();
    await _change(created!, AccountAction.reset, first: true);
  }

  Future<void> _change(
    Member member,
    AccountAction action, {
    bool first = false,
  }) async {
    final repo = ref.read(adminProvider);
    final name = member.label;
    final (title, details, button, done) = switch (action) {
      AccountAction.enable => (
        'Enable account',
        'Allow $name to sign in again?',
        'Enable account',
        'Account enabled.',
      ),
      AccountAction.disable => (
        'Disable account',
        'Block access for $name and turn off announcements on their devices?',
        'Disable account',
        'Account disabled.',
      ),
      AccountAction.remove => (
        'Delete account',
        'Permanently delete $name, their login, profile and device preferences? Historical attendance stays under the previous user ID.',
        'Delete account',
        'Account deleted.',
      ),
      AccountAction.promote => (
        'Grant admin access',
        'Allow $name to manage users and semesters, view records and broadcast messages?',
        'Make admin',
        'Admin access granted.',
      ),
      AccountAction.demote => (
        'Remove admin access',
        'Return $name to student access?',
        'Make student',
        'Role updated.',
      ),
      AccountAction.reset => (
        first ? 'Account created' : 'Reset password',
        'Send a password setup link to ${member.email}?',
        'Send link',
        'Password email requested.',
      ),
    };
    final ok = await confirmChange(
      context,
      title,
      details,
      button,
      () => repo.change(member, action),
    );
    if (!mounted || !ok) return;
    if (action != AccountAction.reset) _refresh();
    notice(context, done);
  }

  Future<void> _options(Member member) async {
    final self = member.uid == widget.uid;
    var reviewAttendance = false;
    final selected = await showModalBottomSheet<AccountAction>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) {
        Widget option(String title, IconData icon, AccountAction action) =>
            PanelRow(
              title: title,
              leading: icon,
              onTap: () => Navigator.pop(sheet, action),
            );
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  member.label,
                  style: Theme.of(sheet).textTheme.headlineSmall,
                ),
                if (member.email.isNotEmpty) SelectableText(member.email),
                const SizedBox(height: 8),
                Text(member.verified ? 'Email verified' : 'Email unverified'),
                SelectableText(
                  'ID  ${member.uid}',
                  style: Theme.of(sheet).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                PanelRow(
                  title: 'View attendance',
                  leading: LucideIcons.calendarCheck,
                  onTap: () {
                    reviewAttendance = true;
                    Navigator.pop(sheet);
                  },
                ),
                if (member.email.isNotEmpty && !member.disabled)
                  option(
                    'Send password reset',
                    LucideIcons.keyRound,
                    AccountAction.reset,
                  ),
                if (!self) ...[
                  if (member.role == Role.admin)
                    option(
                      'Make student',
                      LucideIcons.graduationCap,
                      AccountAction.demote,
                    )
                  else if (member.verified && !member.disabled)
                    option(
                      'Make admin',
                      LucideIcons.shieldCheck,
                      AccountAction.promote,
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Admin access requires an enabled account and verified email.',
                      ),
                    ),
                  if (member.disabled)
                    option(
                      'Enable account',
                      LucideIcons.userCheck,
                      AccountAction.enable,
                    )
                  else
                    option(
                      'Disable account',
                      LucideIcons.userMinus,
                      AccountAction.disable,
                    ),
                  option(
                    'Delete account',
                    LucideIcons.trash2,
                    AccountAction.remove,
                  ),
                ] else
                  const Text('You cannot change your own role or access.'),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    if (reviewAttendance) {
      await showMemberAttendance(context, member.uid, member.label);
    } else if (selected != null) {
      await _change(member, selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(directoryProvider(_page));
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Heading(
          'People',
          action: IconButton(
            tooltip: 'Refresh users',
            icon: const Icon(LucideIcons.refreshCw),
            onPressed: _refresh,
          ),
        ),
        GlassButton(
          label: 'Add student',
          primary: true,
          icon: LucideIcons.userPlus,
          onPressed: _create,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _search,
          maxLength: 180,
          textInputAction: TextInputAction.search,
          onSubmitted: _start,
          onChanged: (value) {
            _timer?.cancel();
            _timer = Timer(
              const Duration(milliseconds: 380),
              () => _start(value),
            );
          },
          decoration: InputDecoration(
            hintText: 'Name, email or ID',
            counterText: '',
            prefixIcon: const Icon(LucideIcons.search, size: 19),
            suffixIcon: IconButton(
              tooltip: 'Clear search',
              icon: const Icon(LucideIcons.x, size: 18),
              onPressed: () {
                _search.clear();
                _start('');
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        LoadView(
          result,
          retry: _refresh,
          builder: (page) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (page.members.isEmpty)
                GlassCard(
                  child: Text(
                    page.next != null
                        ? 'No matches on this page. Continue to search more accounts.'
                        : 'No matching accounts.',
                  ),
                )
              else
                PanelList([
                  for (final member in page.members)
                    PanelRow(
                      title: member.label,
                      leading: member.disabled
                          ? LucideIcons.userX
                          : member.role == Role.admin
                          ? LucideIcons.shieldCheck
                          : LucideIcons.user2,
                      detail: [
                        if (member.name.isNotEmpty && member.email.isNotEmpty)
                          member.email,
                        [
                          member.role == Role.admin ? 'Admin' : 'Student',
                          if (member.uid == widget.uid) 'You',
                          if (member.disabled) 'Disabled',
                        ].join(' · '),
                      ].join('\n'),
                      onTap: () => _options(member),
                    ),
                ]),
              if (_history.length > 1 || page.next != null) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: GlassButton(
                        label: 'Previous',
                        onPressed: _history.length == 1
                            ? null
                            : () => setState(_history.removeLast),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GlassButton(
                        label: 'Next',
                        onPressed: page.next == null
                            ? null
                            : () => setState(() => _history.add(page.next)),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
