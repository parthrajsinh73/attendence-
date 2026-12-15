import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/design/glass.dart';
import '../domain/attendance.dart';

class AttendanceSummaryCard extends StatefulWidget {
  const AttendanceSummaryCard({
    super.key,
    required this.summary,
    this.group = false,
    this.compact = false,
    this.cached = false,
  });
  final AttendanceSummary summary;
  final bool group, compact, cached;
  @override
  State<AttendanceSummaryCard> createState() => _SummaryCardState();
}

class _SummaryCardState extends State<AttendanceSummaryCard> {
  late bool expanded = !widget.compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final count = widget.summary.overall;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 230);
    final ring = Semantics(
      label: 'Overall attendance',
      value: count.total == 0 ? 'No classes counted' : count.label,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 98,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: TweenAnimationBuilder<double>(
                  duration: motion,
                  curve: Curves.easeOutCubic,
                  tween: Tween(begin: 0.0, end: count.fraction),
                  builder: (_, progress, _) => CircularProgressIndicator(
                    value: progress,
                    color: c.primary,
                    backgroundColor: c.onSurface.withValues(alpha: .1),
                    strokeWidth: 8,
                    strokeCap: StrokeCap.round,
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 71,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  count.label,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.9,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.group ? 'All students · Total attendance' : 'Total attendance',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 5),
        Text(
          count.total == 0
              ? 'No classes counted yet'
              : '${count.present} of ${count.total} attended',
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: c.primary,
          ),
        ),
        if (count.total > 0)
          Text(
            '${count.absent} absent',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: c.onSurfaceVariant,
            ),
          ),
        if (widget.cached) const Text('Cached data'),
      ],
    );
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (_, box) =>
                box.maxWidth < 232 ||
                    MediaQuery.textScalerOf(context).scale(16) > 22
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [ring, const SizedBox(height: 8), info],
                  )
                : Row(
                    children: [
                      ring,
                      const SizedBox(width: 16),
                      Expanded(child: info),
                    ],
                  ),
          ),
          if (widget.compact && widget.summary.subjects.isNotEmpty)
            TextButton(
              onPressed: () => setState(() => expanded = !expanded),
              child: Row(
                children: [
                  const Icon(LucideIcons.barChart2, size: 18),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(expanded ? 'Hide subjects' : 'By subject'),
                  ),
                  Icon(
                    expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                    size: 17,
                  ),
                ],
              ),
            ),
          AnimatedSize(
            duration: motion,
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: expanded && (widget.compact || widget.group)
                ? _chart(context, motion)
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _chart(BuildContext context, Duration motion) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final subjects = widget.summary.subjects;
    if (subjects.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.compact) const Divider(height: 24),
        for (final entry in subjects.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 13),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(entry.key, style: theme.textTheme.labelLarge),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '${entry.value.present}/${entry.value.total}  ·  ${entry.value.label}',
                        textAlign: TextAlign.end,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TweenAnimationBuilder<double>(
                  duration: motion,
                  curve: Curves.easeOutCubic,
                  tween: Tween(begin: 0.0, end: entry.value.fraction),
                  builder: (_, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(6),
                    color: colors.primary,
                    backgroundColor: colors.onSurface.withValues(alpha: .09),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
