import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart';

String failureText(Object problem) {
  if (problem is FirebaseFunctionsException &&
      problem.message != null &&
      ![
        'internal',
        'unavailable',
        'deadline-exceeded',
      ].contains(problem.code)) {
    return problem.message!;
  }
  if (problem is FirebaseException && problem.code == 'permission-denied') {
    return 'Access has changed. Refresh your account.';
  }
  if (problem is StateError) return problem.message;
  return 'Request could not finish. Check your connection and refresh before retrying.';
}

void notice(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
    );
}

class LoadView<T> extends StatelessWidget {
  const LoadView(
    this.state, {
    super.key,
    required this.retry,
    required this.builder,
  });
  final AsyncValue<T> state;
  final VoidCallback retry;
  final Widget Function(T) builder;

  @override
  Widget build(BuildContext context) => state.when(
    data: builder,
    error: (error, _) => GlassCard(
      child: Column(
        children: [
          Text(failureText(error)),
          const SizedBox(height: 12),
          GlassButton(
            label: 'Retry',
            icon: LucideIcons.refreshCw,
            onPressed: retry,
          ),
        ],
      ),
    ),
    loading: () => const Padding(
      padding: EdgeInsets.all(32),
      child: Center(child: CircularProgressIndicator()),
    ),
  );
}

class DaymarkLabel extends StatelessWidget {
  const DaymarkLabel({super.key, this.admin = false});
  final bool admin;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          LucideIcons.calendarCheck,
          color: theme.colorScheme.primary,
          size: 19,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            admin ? 'Daymark · Admin' : 'Daymark',
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class Heading extends StatelessWidget {
  const Heading(
    this.title, {
    super.key,
    this.subtitle,
    this.action,
    this.back,
    this.backLabel = 'Back to semesters',
  });
  final String title;
  final String? subtitle;
  final Widget? action;
  final VoidCallback? back;
  final String backLabel;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (back != null)
                IconButton(
                  onPressed: back,
                  tooltip: backLabel,
                  icon: const Icon(LucideIcons.arrowLeft),
                ),
              Expanded(
                child: Text(
                  title,
                  style: t.textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: -1,
                  ),
                ),
              ),
              ?action,
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: t.textTheme.bodyLarge?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 26, bottom: 12),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}

class PanelRow extends StatelessWidget {
  const PanelRow({
    super.key,
    required this.title,
    this.detail,
    this.leading,
    this.trailing,
    this.onTap,
  });
  final String title;
  final String? detail;
  final IconData? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 14),
        child: Row(
          children: [
            if (leading != null) ...[
              Icon(leading, size: 21, color: theme.colorScheme.primary),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (detail != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      detail!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              const Icon(LucideIcons.chevronRight, size: 18),
          ],
        ),
      ),
    );
  }
}

class PanelList extends StatelessWidget {
  const PanelList(this.rows, {super.key});
  final List<Widget> rows;
  @override
  Widget build(BuildContext context) => GlassCard(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0)
            Divider(
              height: 1,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: .1),
            ),
          row,
        ],
      ],
    ),
  );
}

String shortDate(DateTime day) {
  const names = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${day.day} ${names[day.month - 1]} ${day.year}';
}
