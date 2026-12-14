import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

const _lightInk = Color(0xff192b28);
const _darkInk = Color(0xffedf6f2);
const _lightAccent = Color(0xff086857);
const _darkAccent = Color(0xff81dfc4);

ThemeData daymarkTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final ink = dark ? _darkInk : _lightInk;
  final accent = dark ? _darkAccent : _lightAccent;
  final surface = dark ? const Color(0xff12201e) : const Color(0xfff4f7f6);
  final colors = ColorScheme.fromSeed(seedColor: accent, brightness: brightness)
      .copyWith(
        primary: accent,
        onPrimary: dark ? _lightInk : Colors.white,
        surface: surface,
        onSurface: ink,
        onSurfaceVariant: ink.withValues(alpha: .76),
      );
  final base = ThemeData(colorScheme: colors, fontFamily: 'Roboto');
  final field = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: ink.withValues(alpha: .18)),
  );
  return base.copyWith(
    scaffoldBackgroundColor: surface,
    textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surface.withValues(alpha: .58),
      border: field,
      enabledBorder: field,
      focusedBorder: field.copyWith(
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
      prefixIconColor: colors.onSurfaceVariant,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 19),
    ),
  );
}

class GlassPage extends StatelessWidget {
  const GlassPage({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(.8, -.76),
            radius: 1.24,
            colors: [
              Color.alphaBlend(c.primary.withValues(alpha: .18), c.surface),
              c.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
  });
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(28);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: Colors.white.withValues(alpha: dark ? .16 : .9),
            ),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [Color(0x20ffffff), Color(0x0affffff)]
                  : const [Color(0xddffffff), Color(0x72ffffff)],
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
    this.busy = false,
    this.compact = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;
  final bool busy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final fg = primary ? c.onPrimary : c.onSurface;
    return SizedBox(
      width: double.infinity,
      child: TextButton(
        onPressed: busy ? null : onPressed,
        style: TextButton.styleFrom(
          minimumSize: Size(48, compact ? 48 : 52),
          padding: compact
              ? const EdgeInsets.symmetric(horizontal: 4, vertical: 10)
              : null,
          backgroundColor: primary
              ? c.primary
              : c.surface.withValues(alpha: .56),
          foregroundColor: fg,
          disabledForegroundColor: fg.withValues(alpha: .72),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: c.onSurface.withValues(alpha: primary ? 0 : .12),
            ),
          ),
          animationDuration: const Duration(milliseconds: 220),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(color: fg, strokeWidth: 2),
              )
            else if (icon != null)
              Icon(icon, size: 19),
            if (busy || icon != null) const SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: compact ? 13 : 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
