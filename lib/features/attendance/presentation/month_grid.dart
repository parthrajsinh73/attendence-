import 'dart:math' as math;

import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/glass.dart';
import '../../../core/design/sections.dart';
import '../../timetable/domain/timetable.dart';
import '../../timetable/presentation/date_strip.dart';
import '../domain/attendance.dart';

const _names = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _descriptions = {
  DayProgress.complete: 'Marked',
  DayProgress.partial: 'Partial',
  DayProgress.unmarked: 'Unmarked',
  DayProgress.noClass: 'No class',
  DayProgress.future: 'Upcoming',
};

class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.book,
    required this.selected,
    required this.onSelect,
  });
  final AttendanceBook book;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  void _jump(int delta) {
    final lastDay = DateTime.utc(
      selected.year,
      selected.month + delta + 1,
      0,
    ).day;
    final next = DateTime.utc(
      selected.year,
      selected.month + delta,
      math.min(selected.day, lastDay),
    );
    onSelect(boundDay(next, book.cycle.start, book.cycle.end));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = DateTime.utc(selected.year, selected.month);
    final last = DateTime.utc(selected.year, selected.month + 1, 0);
    final offset = first.weekday - 1;
    final rows = (offset + last.day + 6) ~/ 7;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(9, 8, 9, 16),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                icon: const Icon(LucideIcons.chevronLeft, size: 20),
                onPressed: first.isAfter(book.cycle.start)
                    ? () => _jump(-1)
                    : null,
              ),
              Expanded(
                child: Text(
                  '${_names[first.month - 1]} ${first.year}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                icon: const Icon(LucideIcons.chevronRight, size: 20),
                onPressed: last.isBefore(book.cycle.end)
                    ? () => _jump(1)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final name in weekdayNames)
                Expanded(
                  child: Text(
                    name.substring(0, 2),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (int row = 0; row < rows; row++)
            Row(
              children: [
                for (int i = 0; i < 7; i++)
                  Expanded(
                    child: _day(
                      context,
                      first,
                      last.day,
                      row * 7 + i - offset + 1,
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 14,
            runSpacing: 7,
            alignment: WrapAlignment.center,
            children: [
              for (final item in _descriptions.entries)
                if (item.key != DayProgress.future)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Indicator(item.key, theme.colorScheme.primary),
                      const SizedBox(width: 5),
                      Text(item.value, style: theme.textTheme.labelSmall),
                    ],
                  ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _day(BuildContext context, DateTime first, int length, int number) {
    if (number < 1 || number > length) return const SizedBox.shrink();
    final date = DateTime.utc(first.year, first.month, number);
    final c = Theme.of(context).colorScheme;
    final enabled =
        !date.isBefore(book.cycle.start) && !date.isAfter(book.cycle.end);
    final chosen = date == selected;
    final progress = enabled ? book.progress(date) : DayProgress.future;
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontWeight: chosen || date == book.today
          ? FontWeight.w700
          : FontWeight.w500,
      color: chosen
          ? c.onPrimary
          : enabled
          ? c.onSurface
          : c.onSurface.withValues(alpha: .27),
    );
    void choose() => onSelect(date);
    return Semantics(
      button: enabled,
      enabled: enabled,
      selected: chosen,
      excludeSemantics: true,
      label:
          '${shortDate(date)}, ${enabled ? _descriptions[progress] : 'outside semester'}',
      onTap: enabled ? choose : null,
      child: InkWell(
        onTap: enabled ? choose : null,
        borderRadius: BorderRadius.circular(15),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 210),
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(vertical: 6),
          margin: const EdgeInsets.all(1),
          decoration: BoxDecoration(
            color: chosen ? c.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: enabled && date == book.today
                  ? c.primary
                  : Colors.transparent,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('$number', style: style),
              const SizedBox(height: 4),
              _Indicator(progress, chosen ? c.onPrimary : c.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _Indicator extends StatelessWidget {
  const _Indicator(this.progress, this.ink);
  final DayProgress progress;
  final Color ink;
  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 8,
      child: switch (progress) {
        DayProgress.future => const SizedBox.shrink(),
        DayProgress.noClass => Center(
          child: Container(
            width: 7,
            height: 1.5,
            color: ink.withValues(alpha: .64),
          ),
        ),
        _ => DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: ink, width: 1.2),
            color: progress == DayProgress.complete ? ink : null,
            gradient: progress == DayProgress.partial
                ? LinearGradient(
                    colors: [ink, Colors.transparent],
                    stops: const [.5, .5],
                  )
                : null,
          ),
        ),
      },
    );
  }
}
