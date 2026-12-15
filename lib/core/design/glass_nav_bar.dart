import 'package:material_ui/material_ui.dart';
import 'glass.dart';

typedef NavItem = ({IconData icon, String label});

class GlassNavBar extends StatelessWidget {
  const GlassNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onSelect,
  });
  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final large =
        MediaQuery.textScalerOf(context).scale(12) * items.length * 6 >
        MediaQuery.sizeOf(context).width - 40;
    return GlassCard(
      padding: const EdgeInsets.all(6),
      child: Row(
        children: [
          for (final (i, item) in items.indexed)
            Expanded(
              child: Semantics(
                label: item.label,
                excludeSemantics: true,
                onTap: () => onSelect(i),
                selected: index == i,
                button: true,
                child: Tooltip(
                  message: item.label,
                  excludeFromSemantics: true,
                  child: InkWell(
                    onTap: () => onSelect(i),
                    borderRadius: BorderRadius.circular(21),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(21),
                        color: i == index ? c.primary : Colors.transparent,
                      ),
                      padding: EdgeInsets.symmetric(
                        vertical: large ? 14 : 10,
                        horizontal: 2,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            item.icon,
                            size: 21,
                            color: i == index
                                ? c.onPrimary
                                : c.onSurfaceVariant,
                          ),
                          if (!large) ...[
                            const SizedBox(height: 5),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: i == index
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: i == index
                                    ? c.onPrimary
                                    : c.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
