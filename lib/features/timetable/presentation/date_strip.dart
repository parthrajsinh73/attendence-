import 'package:lucide_icons/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/design/glass.dart';
import '../../../core/design/sections.dart';
import '../../academics/domain/semester.dart';
import '../domain/timetable.dart';

DateTime boundDay(DateTime day, DateTime start, DateTime end) =>
    day.isBefore(start)
    ? start
    : day.isAfter(end)
    ? end
    : day;

class DateStrip extends StatelessWidget {
  const DateStrip({
    super.key,
    required this.day,
    required this.first,
    required this.last,
    required this.onSelect,
  });
  final DateTime day, first, last;
  final ValueChanged<DateTime> onSelect;

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      helpText: 'Select day',
      initialDate: day,
      firstDate: first,
      lastDate: last,
      currentDate: campusToday(),
    );
    if (context.mounted && picked != null) {
      onSelect(DateTime.utc(picked.year, picked.month, picked.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final monday = day.subtract(Duration(days: day.weekday - 1));
    final today = campusToday();
    final days = List.generate(7, (index) => monday.add(Duration(days: index)));
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous week',
                icon: const Icon(LucideIcons.chevronLeft, size: 20),
                onPressed: !monday.isAfter(first)
                    ? null
                    : () => onSelect(
                        boundDay(
                          day.subtract(const Duration(days: 7)),
                          first,
                          last,
                        ),
                      ),
              ),
              Expanded(
                child: TextButton.icon(
                  onPressed: () => _pick(context),
                  icon: const Icon(LucideIcons.calendarDays, size: 17),
                  label: Text(shortDate(day)),
                ),
              ),
              IconButton(
                tooltip: 'Next week',
                icon: const Icon(LucideIcons.chevronRight, size: 20),
                onPressed: !days.last.isBefore(last)
                    ? null
                    : () => onSelect(
                        boundDay(day.add(const Duration(days: 7)), first, last),
                      ),
              ),
            ],
          ),
          Row(
            children: [
              for (final item in days)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final selected = day == item;
                      final enabled =
                          !item.isBefore(first) && !item.isAfter(last);
                      final isToday = item == today;
                      final ink = selected
                          ? c.onPrimary
                          : enabled
                          ? c.onSurface
                          : c.onSurface.withValues(alpha: .33);
                      return Semantics(
                        selected: selected,
                        button: true,
                        enabled: enabled,
                        excludeSemantics: true,
                        label:
                            '${weekdayNames[item.weekday - 1]}, ${shortDate(item)}${isToday ? ', today' : ''}',
                        onTap: enabled ? () => onSelect(item) : null,
                        child: InkWell(
                          onTap: enabled ? () => onSelect(item) : null,
                          borderRadius: BorderRadius.circular(17),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 210),
                            curve: Curves.easeOut,
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            margin: const EdgeInsets.symmetric(horizontal: 1.5),
                            decoration: BoxDecoration(
                              color: selected ? c.primary : Colors.transparent,
                              borderRadius: BorderRadius.circular(17),
                              border: Border.all(
                                color: isToday && enabled
                                    ? c.primary
                                    : Colors.transparent,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  weekdayNames[item.weekday - 1].substring(
                                    0,
                                    2,
                                  ),
                                  style: TextStyle(color: ink, fontSize: 12),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${item.day}',
                                  style: TextStyle(
                                    color: ink,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
