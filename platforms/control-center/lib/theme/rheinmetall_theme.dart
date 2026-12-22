import 'package:flutter/material.dart';

/// 莱茵金属（Rheinmetall）双模工业视觉体系 —— 与 macOS SwiftUI & Android Compose 保持像素级一致。
class RheinmetallColors {
  // Light: Brushed Titanium + Precision Steel Blue
  static const lightCanvas = Color(0xFFECEFF3);
  static const lightCard = Color(0xFFF7F9FB);
  static const lightWell = Color(0xFFE5EAF0);
  static const lightBorder = Color(0xFFC4CCD6);
  static const lightInk = Color(0xFF14181D);
  static const lightMuted = Color(0xFF4E5763);
  static const lightPrimary = Color(0xFF1E40AF);
  static const lightPrimaryContainer = Color(0xFFDCE7FA);

  // Dark: Anodized Gunmetal + Precision Steel Blue
  static const darkCanvas = Color(0xFF0F1215);
  static const darkCard = Color(0xFF15191E);
  static const darkWell = Color(0xFF1B2026);
  static const darkBorder = Color(0xFF323A44);
  static const darkInk = Color(0xFFE6EDF3);
  static const darkMuted = Color(0xFF8B949E);
  static const darkPrimary = Color(0xFF3B82F6);
  static const darkPrimaryContainer = Color(0xFF1B2D48);

  static const success = Color(0xFF16A34A);
  static const danger = Color(0xFFDC2626);
}

ThemeData buildRheinmetallTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final cs = ColorScheme(
    brightness: brightness,
    primary: dark ? RheinmetallColors.darkPrimary : RheinmetallColors.lightPrimary,
    onPrimary: Colors.white,
    primaryContainer: dark ? RheinmetallColors.darkPrimaryContainer : RheinmetallColors.lightPrimaryContainer,
    onPrimaryContainer: dark ? RheinmetallColors.darkInk : RheinmetallColors.lightPrimary,
    secondary: dark ? const Color(0xFF60A5FA) : const Color(0xFF334155),
    onSecondary: Colors.white,
    error: RheinmetallColors.danger,
    onError: Colors.white,
    surface: dark ? RheinmetallColors.darkCanvas : RheinmetallColors.lightCanvas,
    onSurface: dark ? RheinmetallColors.darkInk : RheinmetallColors.lightInk,
    surfaceContainerLowest: dark ? const Color(0xFF0A0C0E) : Colors.white,
    surfaceContainerLow: dark ? RheinmetallColors.darkCard : RheinmetallColors.lightCard,
    surfaceContainer: dark ? RheinmetallColors.darkWell : RheinmetallColors.lightWell,
    surfaceContainerHigh: dark ? const Color(0xFF242B33) : const Color(0xFFD8DFE8),
    onSurfaceVariant: dark ? RheinmetallColors.darkMuted : RheinmetallColors.lightMuted,
    outline: dark ? const Color(0xFF45505E) : const Color(0xFF7B8694),
    outlineVariant: dark ? RheinmetallColors.darkBorder : RheinmetallColors.lightBorder,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: cs,
    scaffoldBackgroundColor: cs.surface,
    cardTheme: CardThemeData(
      color: cs.surfaceContainerLow,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.75), width: 0.85),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: cs.outlineVariant, width: 0.85),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: cs.surfaceContainer,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: cs.outlineVariant, width: 0.8),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: cs.outlineVariant, width: 0.8),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: cs.primary, width: 1.2),
      ),
    ),
  );
}

class RheinmetallCard extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  const RheinmetallCard({
    super.key,
    required this.title,
    this.trailing,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.75), width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 3,
                height: 14,
                decoration: BoxDecoration(
                  color: cs.primary,
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}
