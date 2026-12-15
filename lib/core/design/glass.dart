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
        onSurfaceVariant: ink.withValues(alpha: .80),
      );
  final base = ThemeData(colorScheme: colors, fontFamily: 'Roboto');
  final field = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: ink.withValues(alpha: .18)),
  );
  return base.copyWith(
    scaffoldBackgroundColor: surface,
    textTheme: base.textTheme
        .apply(bodyColor: ink, displayColor: ink)
        .copyWith(
          headlineLarge: base.textTheme.headlineLarge?.copyWith(
            color: ink,
            fontSize: 34,
            height: 1.14,
            letterSpacing: -1,
            fontWeight: FontWeight.w600,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            color: ink,
            height: 1.32,
            letterSpacing: -.2,
            fontWeight: FontWeight.w600,
          ),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            color: ink,
            height: 1.45,
            letterSpacing: 0,
          ),
        ),
    dividerTheme: DividerThemeData(
      color: ink.withValues(alpha: .12),
      thickness: 1,
    ),
    iconTheme: IconThemeData(size: 21, color: ink),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: ink,
      contentTextStyle: base.textTheme.bodyMedium?.copyWith(color: surface),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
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

class GlassBackground extends StatelessWidget {
  const GlassBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final dark = c.brightness == Brightness.dark;
    // Feathered washes are static. Only the clipped panels sample the backdrop.
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(.94, -.84),
                radius: 1.12,
                colors: [
                  Color.alphaBlend(
                    c.primary.withValues(alpha: dark ? .13 : .22),
                    c.surface,
                  ),
                  c.surface,
                ],
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-1.1, .58),
                  radius: 1.04,
                  colors: [
                    c.primary.withValues(alpha: dark ? .095 : .125),
                    c.primary.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class GlassPage extends StatelessWidget {
  const GlassPage({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GlassBackground(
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
  static final _frost = ImageFilter.blur(sigmaX: 12, sigmaY: 12);
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(28);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter.grouped(
        filter: _frost,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: Colors.white.withValues(alpha: dark ? .19 : .86),
            ),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              stops: const [0, .09, .62, 1],
              colors: dark
                  ? const [
                      Color(0x1fffffff),
                      Color(0x19ffffff),
                      Color(0x09ffffff),
                      Color(0x11ffffff),
                    ]
                  : const [
                      Color(0xf4ffffff),
                      Color(0xd8ffffff),
                      Color(0x83ffffff),
                      Color(0xadffffff),
                    ],
            ),
          ),
          child: Material(type: MaterialType.transparency, child: child),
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
          disabledBackgroundColor: busy && primary
              ? c.primary
              : c.onSurface.withValues(alpha: .06),
          disabledForegroundColor: busy
              ? fg
              : c.onSurface.withValues(alpha: .56),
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
