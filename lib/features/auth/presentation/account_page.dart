import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/backend.dart';
import '../../../core/design/glass.dart';
import '../../announcements/presentation/announcement_widgets.dart';
import '../domain/session.dart';
import '../../reminders/presentation/reminder_settings.dart';
import 'auth_providers.dart';
import 'messages.dart';

class AccountPage extends ConsumerStatefulWidget {
  const AccountPage({super.key, required this.session});
  final Session session;
  @override
  ConsumerState<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends ConsumerState<AccountPage> {
  bool _busy = false;
  String _message = '';

  Future<void> _perform(
    Future<void> Function(AuthRepository repo) action, {
    String success = '',
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      await action(ref.read(authRepositoryProvider));
      if (mounted) _message = success;
    } catch (error) {
      if (mounted) _message = authMessage(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final isAdmin = session.role == Role.admin;
    final theme = Theme.of(context);
    return GlassPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Daymark',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            isAdmin ? 'Admin account' : 'Student account',
            style: theme.textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 24),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isAdmin ? LucideIcons.shieldCheck : LucideIcons.userCheck,
                  size: 32,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 18),
                SelectableText(
                  session.email,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  session.verified
                      ? 'Email verified'
                      : 'Email verification pending',
                ),
                const SizedBox(height: 16),
                if (useCloudFunctions) AnnouncementToggle(uid: session.uid),
                if (!isAdmin) ReminderControls(uid: session.uid),
                if (_message.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Semantics(liveRegion: true, child: Text(_message)),
                  ),
                const SizedBox(height: 24),
                if (!session.verified) ...[
                  GlassButton(
                    label: 'Send verification email',
                    icon: LucideIcons.mail,
                    primary: true,
                    onPressed: _busy
                        ? null
                        : () => _perform(
                            (repo) => repo.sendVerification(),
                            success:
                                'Open the link in your email, then refresh access.',
                          ),
                  ),
                  const SizedBox(height: 12),
                ],
                GlassButton(
                  label: 'Refresh access',
                  icon: LucideIcons.refreshCw,
                  onPressed: _busy
                      ? null
                      : () => _perform((repo) async {
                          await repo.refresh();
                          if (mounted) retryAccess(ref);
                        }),
                ),
                const SizedBox(height: 12),
                GlassButton(
                  label: 'Sign out',
                  icon: LucideIcons.logOut,
                  onPressed: _busy
                      ? null
                      : () => _perform((repo) => repo.signOut()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AccessPage extends ConsumerWidget {
  const AccessPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sessionProvider);
    if (!state.hasError) {
      return const GlassPage(
        child: CircularProgressIndicator(semanticsLabel: 'Checking access'),
      );
    }
    return GlassPage(
      child: GlassCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Could not open your account',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(authMessage(state.error)),
            const SizedBox(height: 22),
            GlassButton(
              label: 'Try again',
              primary: true,
              onPressed: () => retryAccess(ref),
            ),
            const SizedBox(height: 12),
            GlassButton(
              label: 'Sign out',
              onPressed: () async {
                try {
                  await ref.read(authRepositoryProvider).signOut();
                } catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(authMessage(error))));
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
