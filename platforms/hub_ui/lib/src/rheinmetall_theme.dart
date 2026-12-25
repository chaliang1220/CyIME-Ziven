import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Rheinmetall (莱茵金属) 双模工业视觉体系：
/// 阳极枪灰机身、拉丝钛银面板、1px 金属倒角与信号琥珀遥测点缀。
class RheinmetallColors {
  // Light: Brushed Titanium + Precision Steel Blue
  static const lightCanvas = Color(0xFFE4E8EE);
  static const lightCanvasDeep = Color(0xFFD6DCE5);
  static const lightCard = Color(0xFFF5F7FA);
  static const lightWell = Color(0xFFE9EDF2);
  static const lightBorder = Color(0xFFB6C0CC);
  static const lightInk = Color(0xFF10151B);
  static const lightMuted = Color(0xFF53606E);
  static const lightPrimary = Color(0xFF1F4FAD);
  static const lightPrimaryContainer = Color(0xFFD9E3F5);

  // Dark: Anodized Gunmetal + Precision Steel Blue
  static const darkCanvas = Color(0xFF0B0E12);
  static const darkCanvasDeep = Color(0xFF07090C);
  static const darkCard = Color(0xFF12171D);
  static const darkWell = Color(0xFF171D24);
  static const darkBorder = Color(0xFF2B3541);
  static const darkInk = Color(0xFFE8EEF4);
  static const darkMuted = Color(0xFF8B97A5);
  static const darkPrimary = Color(0xFF4D8DFF);
  static const darkPrimaryContainer = Color(0xFF172B45);

  static const signalAmber = Color(0xFFF2A33A);
  static const success = Color(0xFF2EA043);
  static const danger = Color(0xFFE5484D);
}

@immutable
class RheinmetallTokens extends ThemeExtension<RheinmetallTokens> {
  const RheinmetallTokens({
    this.gothic = false,
    this.pixel = false,
    required this.chassis,
    required this.chassisPanel,
    required this.chassisBorder,
    required this.chassisInk,
    required this.chassisMuted,
    required this.chassisActive,
    required this.amber,
    required this.success,
    required this.successSoft,
    required this.panelTop,
    required this.panelBottom,
    required this.panelWell,
    required this.panelHighlight,
    required this.gridLine,
    required this.canvasTop,
    required this.canvasBottom,
  });

  final bool gothic;
  final bool pixel;
  final Color chassis;
  final Color chassisPanel;
  final Color chassisBorder;
  final Color chassisInk;
  final Color chassisMuted;
  final Color chassisActive;
  final Color amber;
  final Color success;
  final Color successSoft;
  final Color panelTop;
  final Color panelBottom;
  final Color panelWell;
  final Color panelHighlight;
  final Color gridLine;
  final Color canvasTop;
  final Color canvasBottom;

  static const light = RheinmetallTokens(
    chassis: Color(0xFF0A0D11),
    chassisPanel: Color(0xFF11161D),
    chassisBorder: Color(0xFF2A3542),
    chassisInk: Color(0xFFF0F4F8),
    chassisMuted: Color(0xFF8B98A8),
    chassisActive: Color(0xFF6AA2FF),
    amber: Color(0xFFD9820B),
    success: Color(0xFF238636),
    successSoft: Color(0xFFDDF3E4),
    panelTop: Color(0xFFFAFBFD),
    panelBottom: Color(0xFFEEF2F6),
    panelWell: Color(0xFFE7ECF2),
    panelHighlight: Color(0xFFFFFFFF),
    gridLine: Color(0xFF6C7B8E),
    canvasTop: Color(0xFFE7EBF1),
    canvasBottom: Color(0xFFD8DEE7),
  );

  static const dark = RheinmetallTokens(
    chassis: Color(0xFF070A0D),
    chassisPanel: Color(0xFF0F141A),
    chassisBorder: Color(0xFF25303C),
    chassisInk: Color(0xFFEEF3F8),
    chassisMuted: Color(0xFF7F8D9C),
    chassisActive: Color(0xFF6AA2FF),
    amber: RheinmetallColors.signalAmber,
    success: Color(0xFF3FB950),
    successSoft: Color(0xFF102B1A),
    panelTop: Color(0xFF171D25),
    panelBottom: Color(0xFF11161C),
    panelWell: Color(0xFF0E1318),
    panelHighlight: Color(0x14FFFFFF),
    gridLine: Color(0xFF8FA2B8),
    canvasTop: Color(0xFF0C1014),
    canvasBottom: Color(0xFF07090C),
  );

  static RheinmetallTokens of(BuildContext context) =>
      Theme.of(context).extension<RheinmetallTokens>() ??
      (Theme.of(context).brightness == Brightness.dark
          ? RheinmetallTokens.dark
          : RheinmetallTokens.light);

  @override
  RheinmetallTokens copyWith({
    bool? gothic,
    bool? pixel,
    Color? chassis,
    Color? chassisPanel,
    Color? chassisBorder,
    Color? chassisInk,
    Color? chassisMuted,
    Color? chassisActive,
    Color? amber,
    Color? success,
    Color? successSoft,
    Color? panelTop,
    Color? panelBottom,
    Color? panelWell,
    Color? panelHighlight,
    Color? gridLine,
    Color? canvasTop,
    Color? canvasBottom,
  }) {
    return RheinmetallTokens(
      gothic: gothic ?? this.gothic,
      pixel: pixel ?? this.pixel,
      chassis: chassis ?? this.chassis,
      chassisPanel: chassisPanel ?? this.chassisPanel,
      chassisBorder: chassisBorder ?? this.chassisBorder,
      chassisInk: chassisInk ?? this.chassisInk,
      chassisMuted: chassisMuted ?? this.chassisMuted,
      chassisActive: chassisActive ?? this.chassisActive,
      amber: amber ?? this.amber,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      panelTop: panelTop ?? this.panelTop,
      panelBottom: panelBottom ?? this.panelBottom,
      panelWell: panelWell ?? this.panelWell,
      panelHighlight: panelHighlight ?? this.panelHighlight,
      gridLine: gridLine ?? this.gridLine,
      canvasTop: canvasTop ?? this.canvasTop,
      canvasBottom: canvasBottom ?? this.canvasBottom,
    );
  }

  @override
  RheinmetallTokens lerp(ThemeExtension<RheinmetallTokens>? other, double t) {
    if (other is! RheinmetallTokens) return this;
    return RheinmetallTokens(
      gothic: t < 0.5 ? gothic : other.gothic,
      pixel: t < 0.5 ? pixel : other.pixel,
      chassis: Color.lerp(chassis, other.chassis, t)!,
      chassisPanel: Color.lerp(chassisPanel, other.chassisPanel, t)!,
      chassisBorder: Color.lerp(chassisBorder, other.chassisBorder, t)!,
      chassisInk: Color.lerp(chassisInk, other.chassisInk, t)!,
      chassisMuted: Color.lerp(chassisMuted, other.chassisMuted, t)!,
      chassisActive: Color.lerp(chassisActive, other.chassisActive, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      panelTop: Color.lerp(panelTop, other.panelTop, t)!,
      panelBottom: Color.lerp(panelBottom, other.panelBottom, t)!,
      panelWell: Color.lerp(panelWell, other.panelWell, t)!,
      panelHighlight: Color.lerp(panelHighlight, other.panelHighlight, t)!,
      gridLine: Color.lerp(gridLine, other.gridLine, t)!,
      canvasTop: Color.lerp(canvasTop, other.canvasTop, t)!,
      canvasBottom: Color.lerp(canvasBottom, other.canvasBottom, t)!,
    );
  }
}

ThemeData buildRheinmetallTheme(
  Brightness brightness, {
  RheinmetallTokens? customTokens,
  ColorScheme? customScheme,
  String? fontFamily,
}) {
  final dark = brightness == Brightness.dark;
  final tokens = customTokens ??
      (dark ? RheinmetallTokens.dark : RheinmetallTokens.light);
  final cs = customScheme ?? ColorScheme(
    brightness: brightness,
    primary: dark
        ? RheinmetallColors.darkPrimary
        : RheinmetallColors.lightPrimary,
    onPrimary: Colors.white,
    primaryContainer: dark
        ? RheinmetallColors.darkPrimaryContainer
        : RheinmetallColors.lightPrimaryContainer,
    onPrimaryContainer: dark
        ? RheinmetallColors.darkInk
        : RheinmetallColors.lightPrimary,
    secondary: tokens.amber,
    onSecondary: const Color(0xFF15181C),
    secondaryContainer: dark
        ? const Color(0xFF3B2A12)
        : const Color(0xFFFCE8C8),
    onSecondaryContainer: dark
        ? const Color(0xFFFFD79B)
        : const Color(0xFF5A3700),
    error: RheinmetallColors.danger,
    onError: Colors.white,
    surface: dark
        ? RheinmetallColors.darkCanvas
        : RheinmetallColors.lightCanvas,
    onSurface: dark ? RheinmetallColors.darkInk : RheinmetallColors.lightInk,
    surfaceContainerLowest: dark
        ? const Color(0xFF080B0E)
        : const Color(0xFFFBFCFD),
    surfaceContainerLow: dark
        ? RheinmetallColors.darkCard
        : RheinmetallColors.lightCard,
    surfaceContainer: dark
        ? RheinmetallColors.darkWell
        : RheinmetallColors.lightWell,
    surfaceContainerHigh: dark
        ? const Color(0xFF1F2730)
        : const Color(0xFFD9E0E9),
    surfaceContainerHighest: dark
        ? const Color(0xFF27313D)
        : const Color(0xFFCDD6E1),
    onSurfaceVariant: dark
        ? RheinmetallColors.darkMuted
        : RheinmetallColors.lightMuted,
    outline: dark ? const Color(0xFF4B5968) : const Color(0xFF7E8B9B),
    outlineVariant: dark
        ? RheinmetallColors.darkBorder
        : RheinmetallColors.lightBorder,
    scrim: Colors.black,
  );

  const buttonRadius = Radius.circular(2);
  const buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(buttonRadius),
  );
  const monoLabel = TextStyle(
    fontFamily: 'monospace',
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.4,
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: fontFamily,
    brightness: brightness,
    colorScheme: cs,
    extensions: [tokens],
    scaffoldBackgroundColor: cs.surface,
    visualDensity: VisualDensity.comfortable,
    splashFactory: InkRipple.splashFactory,
    cardTheme: CardThemeData(
      color: cs.surfaceContainerLow,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: BorderSide(
          color: cs.outlineVariant.withValues(alpha: 0.8),
          width: 0.85,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        ),
        shape: const WidgetStatePropertyAll(buttonShape),
        elevation: const WidgetStatePropertyAll(0),
        textStyle: const WidgetStatePropertyAll(monoLabel),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return cs.surfaceContainerHigh;
          }
          if (states.contains(WidgetState.pressed)) {
            return Color.lerp(cs.primary, Colors.black, 0.18);
          }
          if (states.contains(WidgetState.hovered)) {
            return Color.lerp(cs.primary, Colors.white, 0.12);
          }
          return cs.primary;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return cs.onSurface.withValues(alpha: 0.35);
          }
          return Colors.white;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return BorderSide(
              color: cs.outlineVariant.withValues(alpha: 0.5),
              width: 0.75,
            );
          }
          return BorderSide(
            color: Colors.white.withValues(alpha: 0.22),
            width: 0.75,
          );
        }),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
        shape: const WidgetStatePropertyAll(buttonShape),
        textStyle: const WidgetStatePropertyAll(monoLabel),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return cs.onSurface.withValues(alpha: 0.35);
          }
          return cs.primary;
        }),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return cs.primary.withValues(alpha: 0.16);
          }
          if (states.contains(WidgetState.hovered)) {
            return cs.primary.withValues(alpha: 0.08);
          }
          return Colors.transparent;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return BorderSide(
              color: cs.outlineVariant.withValues(alpha: 0.5),
              width: 0.85,
            );
          }
          return BorderSide(
            color: cs.primary.withValues(alpha: 0.55),
            width: 0.9,
          );
        }),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        shape: const WidgetStatePropertyAll(buttonShape),
        textStyle: WidgetStatePropertyAll(
          monoLabel.copyWith(fontSize: 11.5, fontWeight: FontWeight.w500),
        ),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return cs.onSurface.withValues(alpha: 0.35);
          }
          return cs.primary;
        }),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.pressed)) {
            return cs.primary.withValues(alpha: 0.09);
          }
          return Colors.transparent;
        }),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(36, 36)),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        iconSize: const WidgetStatePropertyAll(17),
        shape: const WidgetStatePropertyAll(buttonShape),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return cs.onSurface.withValues(alpha: 0.3);
          }
          if (states.contains(WidgetState.hovered)) return cs.primary;
          return cs.onSurfaceVariant;
        }),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.pressed)) {
            return cs.primary.withValues(alpha: 0.10);
          }
          return Colors.transparent;
        }),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: dark
          ? cs.surfaceContainerLowest.withValues(alpha: 0.75)
          : cs.surfaceContainerLowest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: TextStyle(
        fontSize: 12.5,
        color: cs.onSurfaceVariant.withValues(alpha: 0.72),
      ),
      labelStyle: TextStyle(
        fontFamily: 'monospace',
        fontSize: 11.5,
        color: cs.onSurfaceVariant,
      ),
      floatingLabelStyle: TextStyle(
        fontFamily: 'monospace',
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: cs.primary,
      ),
      prefixIconColor: cs.onSurfaceVariant,
      suffixIconColor: cs.onSurfaceVariant,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(2),
        borderSide: BorderSide(
          color: cs.outlineVariant.withValues(alpha: 0.85),
          width: 0.85,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(2),
        borderSide: BorderSide(
          color: cs.outlineVariant.withValues(alpha: 0.85),
          width: 0.85,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(2),
        borderSide: BorderSide(color: cs.primary, width: 1.25),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(2),
        borderSide: BorderSide(
          color: cs.outlineVariant.withValues(alpha: 0.45),
          width: 0.8,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        return cs.onSurfaceVariant;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return cs.primary;
        return cs.surfaceContainerHigh;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return cs.primary.withValues(alpha: 0.9);
        }
        return cs.outlineVariant.withValues(alpha: 0.85);
      }),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: cs.surfaceContainerLowest,
      selectedColor: cs.primaryContainer,
      disabledColor: cs.surfaceContainer,
      labelStyle: TextStyle(
        fontFamily: 'monospace',
        fontSize: 11.5,
        color: cs.onSurface,
      ),
      secondaryLabelStyle: TextStyle(
        fontFamily: 'monospace',
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: cs.onPrimaryContainer,
      ),
      side: BorderSide(
        color: cs.outlineVariant.withValues(alpha: 0.75),
        width: 0.85,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      showCheckmark: false,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cs.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: BorderSide(
          color: cs.outlineVariant.withValues(alpha: 0.9),
          width: 0.9,
        ),
      ),
      titleTextStyle: TextStyle(
        fontFamily: 'monospace',
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
        color: cs.onSurface,
      ),
      contentTextStyle: TextStyle(fontSize: 13, color: cs.onSurface),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(6),
      radius: Radius.zero,
      crossAxisMargin: 3,
      mainAxisMargin: 4,
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.dragged) ||
            states.contains(WidgetState.hovered)) {
          return cs.primary.withValues(alpha: 0.8);
        }
        return cs.outline.withValues(alpha: 0.55);
      }),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 350),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1C232C) : const Color(0xFF10151B),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.primary.withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      textStyle: const TextStyle(
        fontFamily: 'monospace',
        fontSize: 11,
        color: Color(0xFFF3F6FA),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: cs.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: BorderSide(
          color: cs.outlineVariant.withValues(alpha: 0.85),
          width: 0.85,
        ),
      ),
      textStyle: TextStyle(fontSize: 12.5, color: cs.onSurface),
    ),
    dividerTheme: DividerThemeData(
      color: cs.outlineVariant.withValues(alpha: 0.55),
      thickness: 1,
      space: 1,
    ),
    listTileTheme: ListTileThemeData(
      dense: true,
      visualDensity: VisualDensity.comfortable,
      titleTextStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        color: cs.onSurface,
      ),
      subtitleTextStyle: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
      iconColor: cs.onSurfaceVariant,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: tokens.chassis,
      foregroundColor: tokens.chassisInk,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'monospace',
        fontSize: 14.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
        color: tokens.chassisInk,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: tokens.chassis,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 64,
      indicatorColor: cs.primary.withValues(alpha: 0.22),
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
      ),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return IconThemeData(size: 20, color: tokens.chassisActive);
        }
        return IconThemeData(size: 20, color: tokens.chassisMuted);
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return TextStyle(
            fontFamily: 'monospace',
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: tokens.chassisActive,
          );
        }
        return TextStyle(
          fontFamily: 'monospace',
          fontSize: 9.5,
          color: tokens.chassisMuted,
        );
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: tokens.chassisPanel,
      contentTextStyle: TextStyle(fontSize: 12.5, color: tokens.chassisInk),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: BorderSide(color: tokens.chassisBorder, width: 0.85),
      ),
    ),
  );
}

Path _chamferPath(Rect rect, double cut) {
  return Path()
    ..moveTo(rect.left + cut, rect.top)
    ..lineTo(rect.right, rect.top)
    ..lineTo(rect.right, rect.bottom - cut)
    ..lineTo(rect.right - cut, rect.bottom)
    ..lineTo(rect.left, rect.bottom)
    ..lineTo(rect.left, rect.top + cut)
    ..close();
}

class RheinmetallCard extends StatelessWidget {
  final String title;
  final String? code;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;
  final bool amberAccent;

  const RheinmetallCard({
    super.key,
    required this.title,
    this.code,
    this.subtitle,
    this.trailing,
    required this.children,
    this.amberAccent = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final accent = amberAccent ? tokens.amber : cs.primary;

    return CustomPaint(
      painter: _RheinmetallPanelPainter(
        top: tokens.panelTop,
        bottom: tokens.panelBottom,
        border: cs.outlineVariant.withValues(alpha: 0.85),
        highlight: tokens.panelHighlight,
        accent: accent,
        cut: 9,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 3,
                        height: 6,
                        color: tokens.amber.withValues(alpha: 0.9),
                      ),
                      const SizedBox(height: 2),
                      Container(width: 3, height: 14, color: accent),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (code != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            code!,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.4,
                              color: accent,
                            ),
                          ),
                        ),
                      Text(
                        title,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.35,
                          height: 1.3,
                          color: cs.onSurface,
                        ),
                      ),
                      if (subtitle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            subtitle!,
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.3,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 10), trailing!],
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 1,
                    color: cs.outlineVariant.withValues(alpha: 0.45),
                  ),
                ),
                const SizedBox(width: 8),
                Container(width: 34, height: 1, color: accent),
              ],
            ),
            const SizedBox(height: 18),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _RheinmetallPanelPainter extends CustomPainter {
  const _RheinmetallPanelPainter({
    required this.top,
    required this.bottom,
    required this.border,
    required this.highlight,
    required this.accent,
    required this.cut,
  });

  final Color top;
  final Color bottom;
  final Color border;
  final Color highlight;
  final Color accent;
  final double cut;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = _chamferPath(rect, cut);

    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.28), 4, false);

    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [top, bottom],
      ).createShader(rect);
    canvas.drawPath(path, fill);

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = border;
    canvas.drawPath(path, stroke);

    final topEdge = Paint()
      ..strokeWidth = 0.8
      ..color = highlight;
    canvas.drawLine(
      Offset(rect.left + cut + 1, rect.top + 1),
      Offset(rect.right - 1, rect.top + 1),
      topEdge,
    );

    final accentPaint = Paint()
      ..strokeWidth = 1.4
      ..color = accent.withValues(alpha: 0.85);
    canvas.drawLine(
      Offset(rect.left + 1, rect.top + cut + 1),
      Offset(rect.left + cut * 0.55, rect.top + 1),
      accentPaint,
    );
    canvas.drawLine(
      Offset(rect.right - cut * 0.55, rect.bottom - 1),
      Offset(rect.right - 1, rect.bottom - cut * 0.55),
      accentPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RheinmetallPanelPainter oldDelegate) {
    return oldDelegate.top != top ||
        oldDelegate.bottom != bottom ||
        oldDelegate.border != border ||
        oldDelegate.highlight != highlight ||
        oldDelegate.accent != accent ||
        oldDelegate.cut != cut;
  }
}

class RheinmetallBackdrop extends StatelessWidget {
  final Widget child;

  const RheinmetallBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _RheinmetallGridPainter(
            canvasTop: tokens.canvasTop,
            canvasBottom: tokens.canvasBottom,
            grid: tokens.gridLine,
            gothic: tokens.gothic,
            pixel: tokens.pixel,
            glow: cs.primary,
          ),
        ),
        child,
      ],
    );
  }
}

class _RheinmetallGridPainter extends CustomPainter {
  const _RheinmetallGridPainter({
    required this.canvasTop,
    required this.canvasBottom,
    required this.grid,
    required this.glow,
    required this.gothic,
    required this.pixel,
  });

  final Color canvasTop;
  final Color canvasBottom;
  final Color grid;
  final Color glow;
  final bool gothic;
  final bool pixel;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bg = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [canvasTop, canvasBottom],
      ).createShader(rect);
    canvas.drawRect(rect, bg);

    final glowPaint = Paint()
      ..shader =
          RadialGradient(
            colors: [glow.withValues(alpha: 0.10), glow.withValues(alpha: 0.0)],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.82, -size.height * 0.12),
              radius: math.max(size.width, size.height) * 0.55,
            ),
          );
    canvas.drawRect(rect, glowPaint);

    if (pixel) {
      canvas.save();
      canvas.clipRect(rect);
      final tile = Paint()..isAntiAlias = false;
      const unit = 12.0;
      for (int i = 0; i * unit < size.width; i++) {
        final x = i * unit;
        final ridge = (5 + 3 * math.sin(i / 6) + 2 * math.cos(i / 3)).round();
        final y = size.height - unit * ridge;
        tile.color = grid.withValues(alpha: 0.20);
        canvas.drawRect(Rect.fromLTWH(x, y, unit, size.height-y), tile);
        tile.color = glow.withValues(alpha: 0.23);
        canvas.drawRect(Rect.fromLTWH(x, y, unit, unit), tile);
        if (i % 13 == 6) {
          tile.color = glow.withValues(alpha: 0.10);
          canvas.drawRect(Rect.fromLTWH(x, y-4*unit, unit, 4*unit),tile);
          canvas.drawRect(Rect.fromLTWH(x-2*unit,y-6*unit,5*unit,3*unit),tile);
          canvas.drawRect(Rect.fromLTWH(x-unit,y-7*unit,3*unit,unit),tile);
        }
        if (i % 5 == 1) {
          tile.color = glow.withValues(alpha: 0.16);
          canvas.drawRect(Rect.fromLTWH(x, ((i*37)%19+1)*unit, 3, 3),tile);
        }
      }
      canvas.restore();
      return;
    }
    if (gothic) {
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..color = glow.withValues(alpha: 0.11);
      canvas.save();
      canvas.clipRect(rect);
      for (double x = size.width / 2 % 180 - 180; x < size.width + 90; x += 180) {
        for (final r in [84.0, 78.0, 64.0]) {
          final y = 160 - r * 1.65;
          final arch = Path()
            ..moveTo(x - r, size.height)
            ..lineTo(x - r, 160)
            ..quadraticBezierTo(x - r, y + 48, x, y)
            ..quadraticBezierTo(x + r, y + 48, x + r, 160)
            ..lineTo(x + r, size.height);
          canvas.drawPath(arch, line);
        }
        canvas.drawCircle(Offset(x, 112), 20, line);
        for (final dx in [-1, 1]) {
          canvas.drawCircle(Offset(x + dx * 8, 117), 9, line);
        }
        canvas.drawCircle(Offset(x, 103), 9, line);
      }
      canvas.restore();
      return;
    }

    final minor = Paint()
      ..strokeWidth = 0.7
      ..color = grid.withValues(alpha: 0.07);
    final major = Paint()
      ..strokeWidth = 0.8
      ..color = grid.withValues(alpha: 0.11);

    const step = 40.0;
    const majorStep = 160.0;
    for (double x = 0; x <= size.width; x += step) {
      final isMajor = (x % majorStep).abs() < 0.01;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        isMajor ? major : minor,
      );
    }
    for (double y = 0; y <= size.height; y += step) {
      final isMajor = (y % majorStep).abs() < 0.01;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        isMajor ? major : minor,
      );
    }

    final tick = Paint()
      ..strokeWidth = 1
      ..color = grid.withValues(alpha: 0.20);
    for (double x = majorStep; x < size.width; x += majorStep) {
      for (double y = majorStep; y < size.height; y += majorStep) {
        canvas.drawLine(Offset(x - 3, y), Offset(x + 3, y), tick);
        canvas.drawLine(Offset(x, y - 3), Offset(x, y + 3), tick);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RheinmetallGridPainter oldDelegate) {
    return oldDelegate.pixel != pixel ||
        oldDelegate.gothic != gothic ||
        oldDelegate.canvasTop != canvasTop ||
        oldDelegate.canvasBottom != canvasBottom ||
        oldDelegate.grid != grid ||
        oldDelegate.glow != glow;
  }
}

class RheinmetallLogoMark extends StatelessWidget {
  final double size;

  const RheinmetallLogoMark({super.key, this.size = 38});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return CustomPaint(
      size: Size.square(size),
      painter: _LogoMarkPainter(
        top: Color.lerp(cs.primary, Colors.white, 0.16)!,
        bottom: Color.lerp(cs.primary, Colors.black, 0.42)!,
        amber: tokens.amber,
      ),
    );
  }
}

class _LogoMarkPainter extends CustomPainter {
  const _LogoMarkPainter({
    required this.top,
    required this.bottom,
    required this.amber,
  });

  final Color top;
  final Color bottom;
  final Color amber;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final cut = w * 0.2;

    final plate = Path()
      ..moveTo(cut * 0.55, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h - cut)
      ..lineTo(w - cut, h)
      ..lineTo(0, h)
      ..lineTo(0, cut * 0.55)
      ..close();

    canvas.drawShadow(plate, Colors.black.withValues(alpha: 0.35), 3, false);
    canvas.drawPath(
      plate,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [top, bottom],
        ).createShader(rect),
    );
    canvas.drawPath(
      plate,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.35),
    );

    final z = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.095
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter
      ..color = Colors.white;
    final zPath = Path()
      ..moveTo(w * 0.27, h * 0.27)
      ..lineTo(w * 0.73, h * 0.27)
      ..lineTo(w * 0.27, h * 0.73)
      ..lineTo(w * 0.73, h * 0.73);
    canvas.drawPath(zPath, z);

    canvas.drawRect(
      Rect.fromLTWH(w - w * 0.27, h * 0.71, w * 0.15, h * 0.15),
      Paint()..color = amber,
    );
  }

  @override
  bool shouldRepaint(covariant _LogoMarkPainter oldDelegate) {
    return oldDelegate.top != top ||
        oldDelegate.bottom != bottom ||
        oldDelegate.amber != amber;
  }
}

class RheinmetallHazardStripe extends StatelessWidget {
  final double height;
  final Color? color;

  const RheinmetallHazardStripe({super.key, this.height = 3, this.color});

  @override
  Widget build(BuildContext context) {
    final tokens = RheinmetallTokens.of(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _HazardPainter(color: color ?? tokens.amber)),
    );
  }
}

class _HazardPainter extends CustomPainter {
  const _HazardPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = Colors.black.withValues(alpha: 0.35);
    canvas.drawRect(Offset.zero & size, bg);
    final paint = Paint()
      ..color = color.withValues(alpha: 0.78)
      ..strokeWidth = size.height
      ..strokeCap = StrokeCap.butt;
    for (double x = -size.height; x < size.width + size.height; x += 10) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HazardPainter oldDelegate) =>
      oldDelegate.color != color;
}

class RheinmetallStatusPill extends StatelessWidget {
  final String label;
  final String value;
  final bool online;
  final bool amber;

  const RheinmetallStatusPill({
    super.key,
    required this.label,
    required this.value,
    this.online = true,
    this.amber = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final dotColor = amber
        ? tokens.amber
        : (online ? tokens.success : cs.error);
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow.withValues(alpha: 0.88),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.75),
          width: 0.85,
        ),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: dotColor.withValues(alpha: 0.45),
                  blurRadius: 5,
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 9,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.9,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: online ? cs.onSurface : tokens.amber,
            ),
          ),
        ],
      ),
    );
  }
}
