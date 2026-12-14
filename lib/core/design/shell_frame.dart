import 'package:material_ui/material_ui.dart';
import 'glass_nav_bar.dart';

class ShellFrame extends StatelessWidget {
  const ShellFrame({
    super.key,
    required this.items,
    required this.index,
    required this.onSelect,
    required this.child,
  });
  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onSelect;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(.9, -.94),
            radius: 1.25,
            colors: [
              Color.alphaBlend(c.primary.withValues(alpha: .15), c.surface),
              c.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      child: child,
                    ),
                  ),
                  if (MediaQuery.viewInsetsOf(context).bottom == 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                      child: GlassNavBar(
                        items: items,
                        index: index,
                        onSelect: onSelect,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
