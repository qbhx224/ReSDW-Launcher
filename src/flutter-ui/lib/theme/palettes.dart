import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SystemThemeData {
  final bool supported;
  final bool systemDark;
  final Map<String, dynamic>? light;
  final Map<String, dynamic>? dark;

  const SystemThemeData({
    required this.supported,
    required this.systemDark,
    this.light,
    this.dark,
  });

  factory SystemThemeData.fromJson(Map<String, dynamic> j) => SystemThemeData(
        supported: j['supported'] == true,
        systemDark: j['systemDark'] == true,
        light: j['light'] is Map<String, dynamic> ? j['light'] as Map<String, dynamic> : null,
        dark: j['dark'] is Map<String, dynamic> ? j['dark'] as Map<String, dynamic> : null,
      );
}

Color _hex(String? raw, Color fallback) {
  if (raw == null || raw.isEmpty) return fallback;
  final clean = raw.replaceFirst('#', '');
  final val = int.tryParse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
  return val != null ? Color(val) : fallback;
}

ColorScheme _schemeFromMap(Map<String, dynamic> m, Brightness brightness, ColorScheme fb) {
  return ColorScheme(
    brightness: brightness,
    primary: _hex(m['primary']?.toString(), fb.primary),
    onPrimary: _hex(m['onPrimary']?.toString(), fb.onPrimary),
    primaryContainer: _hex(m['primaryContainer']?.toString(), fb.primaryContainer),
    onPrimaryContainer: _hex(m['onPrimaryContainer']?.toString(), fb.onPrimaryContainer),
    secondary: _hex(m['secondary']?.toString(), fb.secondary),
    onSecondary: _hex(m['onSecondary']?.toString(), fb.onSecondary),
    secondaryContainer: _hex(m['secondaryContainer']?.toString(), fb.secondaryContainer),
    onSecondaryContainer: _hex(m['onSecondaryContainer']?.toString(), fb.onSecondaryContainer),
    tertiary: _hex(m['tertiary']?.toString(), fb.tertiary),
    onTertiary: _hex(m['onTertiary']?.toString(), fb.onTertiary),
    tertiaryContainer: _hex(m['tertiaryContainer']?.toString(), fb.tertiaryContainer),
    onTertiaryContainer: _hex(m['onTertiaryContainer']?.toString(), fb.onTertiaryContainer),
    error: _hex(m['error']?.toString(), fb.error),
    onError: _hex(m['onError']?.toString(), fb.onError),
    errorContainer: _hex(m['errorContainer']?.toString(), fb.errorContainer),
    onErrorContainer: _hex(m['onErrorContainer']?.toString(), fb.onErrorContainer),
    surface: _hex(m['surface']?.toString(), fb.surface),
    onSurface: _hex(m['onSurface']?.toString(), fb.onSurface),
    onSurfaceVariant: _hex(m['onSurfaceVariant']?.toString(), fb.onSurfaceVariant),
    outline: _hex(m['outline']?.toString(), fb.outline),
    outlineVariant: _hex(m['outlineVariant']?.toString(), fb.outlineVariant),
    surfaceContainerLowest: _hex(m['surfaceContainerLowest']?.toString(), fb.surfaceContainerLowest),
    surfaceContainerLow: _hex(m['surfaceContainerLow']?.toString(), fb.surfaceContainerLow),
    surfaceContainer: _hex(m['surfaceContainer']?.toString(), fb.surfaceContainer),
    surfaceContainerHigh: _hex(m['surfaceContainerHigh']?.toString(), fb.surfaceContainerHigh),
    surfaceContainerHighest: _hex(m['surfaceContainerHighest']?.toString(), fb.surfaceContainerHighest),
  );
}

// Exact SDWManager MD3 Palettes
const ColorScheme sageLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF477A5B),
  onPrimary: Colors.white,
  primaryContainer: Color(0xFFC9E9CF),
  onPrimaryContainer: Color(0xFF102D1B),
  secondary: Color(0xFF886A35),
  onSecondary: Colors.white,
  secondaryContainer: Color(0xFFF5DFAC),
  onSecondaryContainer: Color(0xFF2A1C04),
  tertiary: Color(0xFF7F5A67),
  onTertiary: Colors.white,
  tertiaryContainer: Color(0xFFF6D8E4),
  onTertiaryContainer: Color(0xFF2B161F),
  error: Color(0xFFBA1A1A),
  onError: Colors.white,
  errorContainer: Color(0xFFFFDAD6),
  onErrorContainer: Color(0xFF410002),
  surface: Color(0xFFF7F4EC),
  onSurface: Color(0xFF1B1C18),
  onSurfaceVariant: Color(0xFF45483F),
  outline: Color(0xFF75786D),
  outlineVariant: Color(0xFFC5C8BC),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFF1EEE6),
  surfaceContainer: Color(0xFFEBE8E1),
  surfaceContainerHigh: Color(0xFFE5E3DB),
  surfaceContainerHighest: Color(0xFFDFDDD5),
);

const ColorScheme sageDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFA5D3AA),
  onPrimary: Color(0xFF12391F),
  primaryContainer: Color(0xFF2D5E3D),
  onPrimaryContainer: Color(0xFFC9E9CF),
  secondary: Color(0xFFE3C27D),
  onSecondary: Color(0xFF3F2D08),
  secondaryContainer: Color(0xFF5A461B),
  onSecondaryContainer: Color(0xFFF5DFAC),
  tertiary: Color(0xFFEABAC9),
  onTertiary: Color(0xFF442A35),
  tertiaryContainer: Color(0xFF613F4C),
  onTertiaryContainer: Color(0xFFF6D8E4),
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF690005),
  errorContainer: Color(0xFF93000A),
  onErrorContainer: Color(0xFFFFDAD6),
  surface: Color(0xFF121411),
  onSurface: Color(0xFFE3E3DB),
  onSurfaceVariant: Color(0xFFC5C8BC),
  outline: Color(0xFF8F9287),
  outlineVariant: Color(0xFF45483F),
  surfaceContainerLowest: Color(0xFF0D0F0C),
  surfaceContainerLow: Color(0xFF1A1C19),
  surfaceContainer: Color(0xFF1E201D),
  surfaceContainerHigh: Color(0xFF282B27),
  surfaceContainerHighest: Color(0xFF333632),
);

const ColorScheme bayLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF2E6FA8),
  onPrimary: Colors.white,
  primaryContainer: Color(0xFFCDE5FF),
  onPrimaryContainer: Color(0xFF001E33),
  secondary: Color(0xFF52606F),
  onSecondary: Colors.white,
  secondaryContainer: Color(0xFFD5E4F6),
  onSecondaryContainer: Color(0xFF0F1D2A),
  tertiary: Color(0xFF67597B),
  onTertiary: Colors.white,
  tertiaryContainer: Color(0xFFEEDDFF),
  onTertiaryContainer: Color(0xFF231635),
  error: Color(0xFFBA1A1A),
  onError: Colors.white,
  errorContainer: Color(0xFFFFDAD6),
  onErrorContainer: Color(0xFF410002),
  surface: Color(0xFFF5FAFF),
  onSurface: Color(0xFF171C21),
  onSurfaceVariant: Color(0xFF41484E),
  outline: Color(0xFF71787E),
  outlineVariant: Color(0xFFC1C7CE),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFEFF4FA),
  surfaceContainer: Color(0xFFE9EEF4),
  surfaceContainerHigh: Color(0xFFE3E9EF),
  surfaceContainerHighest: Color(0xFFDDE3E9),
);

const ColorScheme bayDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFF94CCFF),
  onPrimary: Color(0xFF003352),
  primaryContainer: Color(0xFF004A75),
  onPrimaryContainer: Color(0xFFCDE5FF),
  secondary: Color(0xFFB9C8DA),
  onSecondary: Color(0xFF243140),
  secondaryContainer: Color(0xFF3A4858),
  onSecondaryContainer: Color(0xFFD5E4F6),
  tertiary: Color(0xFFD1C0E6),
  onTertiary: Color(0xFF392B4B),
  tertiaryContainer: Color(0xFF504162),
  onTertiaryContainer: Color(0xFFEEDDFF),
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF690005),
  errorContainer: Color(0xFF93000A),
  onErrorContainer: Color(0xFFFFDAD6),
  surface: Color(0xFF101418),
  onSurface: Color(0xFFDFE2E8),
  onSurfaceVariant: Color(0xFFC1C7CE),
  outline: Color(0xFF8B9298),
  outlineVariant: Color(0xFF41484E),
  surfaceContainerLowest: Color(0xFF0B0F13),
  surfaceContainerLow: Color(0xFF181C21),
  surfaceContainer: Color(0xFF1C2025),
  surfaceContainerHigh: Color(0xFF262B30),
  surfaceContainerHighest: Color(0xFF31353B),
);

const ColorScheme lavaLight = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFFC44A2B),
  onPrimary: Colors.white,
  primaryContainer: Color(0xFFFFDBD1),
  onPrimaryContainer: Color(0xFF390B00),
  secondary: Color(0xFF77574D),
  onSecondary: Colors.white,
  secondaryContainer: Color(0xFFFFDBD1),
  onSecondaryContainer: Color(0xFF2C150E),
  tertiary: Color(0xFF6B5E2F),
  onTertiary: Colors.white,
  tertiaryContainer: Color(0xFFF5E2A8),
  onTertiaryContainer: Color(0xFF221B00),
  error: Color(0xFFBA1A1A),
  onError: Colors.white,
  errorContainer: Color(0xFFFFDAD6),
  onErrorContainer: Color(0xFF410002),
  surface: Color(0xFFFFF8F6),
  onSurface: Color(0xFF231916),
  onSurfaceVariant: Color(0xFF53433E),
  outline: Color(0xFF85736C),
  outlineVariant: Color(0xFFD8C2BA),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFFFF1EC),
  surfaceContainer: Color(0xFFF9EBE6),
  surfaceContainerHigh: Color(0xFFF3E5E0),
  surfaceContainerHighest: Color(0xFFEDDFDA),
);

const ColorScheme lavaDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFFFB59E),
  onPrimary: Color(0xFF561E0A),
  primaryContainer: Color(0xFF7C3218),
  onPrimaryContainer: Color(0xFFFFDBD1),
  secondary: Color(0xFFE7BDB0),
  onSecondary: Color(0xFF442A21),
  secondaryContainer: Color(0xFF5D4036),
  onSecondaryContainer: Color(0xFFFFDBD1),
  tertiary: Color(0xFFD8C68D),
  onTertiary: Color(0xFF393005),
  tertiaryContainer: Color(0xFF50451A),
  onTertiaryContainer: Color(0xFFF5E2A8),
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF690005),
  errorContainer: Color(0xFF93000A),
  onErrorContainer: Color(0xFFFFDAD6),
  surface: Color(0xFF1D110C),
  onSurface: Color(0xFFF1DFD9),
  onSurfaceVariant: Color(0xFFD8C2BA),
  outline: Color(0xFFA08C84),
  outlineVariant: Color(0xFF53433E),
  surfaceContainerLowest: Color(0xFF170C07),
  surfaceContainerLow: Color(0xFF261813),
  surfaceContainer: Color(0xFF2B1C17),
  surfaceContainerHigh: Color(0xFF362620),
  surfaceContainerHighest: Color(0xFF41312B),
);

ColorScheme resolveColorScheme({
  required String theme,
  required Brightness brightness,
  SystemThemeData? sys,
}) {
  final isDark = brightness == Brightness.dark;
  if (theme == 'md3' && sys != null && sys.supported) {
    final map = isDark ? sys.dark : sys.light;
    if (map != null) {
      return _schemeFromMap(map, brightness, isDark ? sageDark : sageLight);
    }
  }
  if (theme == 'bay') return isDark ? bayDark : bayLight;
  if (theme == 'lava') return isDark ? lavaDark : lavaLight;
  return isDark ? sageDark : sageLight;
}

/// Semantic status colors shared across launcher badges, log pills, and alerts.
@immutable
class LauncherSemanticColors extends ThemeExtension<LauncherSemanticColors> {
  final Color warning;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color cautionContainer;
  final Color onCautionContainer;
  final Color success;
  final Color successContainer;
  final Color onSuccessContainer;

  const LauncherSemanticColors({
    required this.warning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.cautionContainer,
    required this.onCautionContainer,
    required this.success,
    required this.successContainer,
    required this.onSuccessContainer,
  });

  static const light = LauncherSemanticColors(
    warning: Color(0xFF9C5700),
    warningContainer: Color(0xFFFFE0B5),
    onWarningContainer: Color(0xFF5C390C),
    cautionContainer: Color(0xFFFFEFAE),
    onCautionContainer: Color(0xFF514714),
    success: Color(0xFF216740),
    successContainer: Color(0xFFCFF3D8),
    onSuccessContainer: Color(0xFF17572C),
  );

  static const dark = LauncherSemanticColors(
    warning: Color(0xFFFFD18A),
    warningContainer: Color(0xFF5C390C),
    onWarningContainer: Color(0xFFFFE0B5),
    cautionContainer: Color(0xFF514714),
    onCautionContainer: Color(0xFFFFEFAE),
    success: Color(0xFF99D9AE),
    successContainer: Color(0xFF1A4329),
    onSuccessContainer: Color(0xFF9EE3B2),
  );

  static LauncherSemanticColors forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  static LauncherSemanticColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<LauncherSemanticColors>() ?? forBrightness(theme.brightness);
  }

  @override
  LauncherSemanticColors copyWith({
    Color? warning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? cautionContainer,
    Color? onCautionContainer,
    Color? success,
    Color? successContainer,
    Color? onSuccessContainer,
  }) {
    return LauncherSemanticColors(
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      cautionContainer: cautionContainer ?? this.cautionContainer,
      onCautionContainer: onCautionContainer ?? this.onCautionContainer,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
    );
  }

  @override
  LauncherSemanticColors lerp(ThemeExtension<LauncherSemanticColors>? other, double t) {
    if (other is! LauncherSemanticColors) return this;
    return LauncherSemanticColors(
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
      onWarningContainer: Color.lerp(onWarningContainer, other.onWarningContainer, t)!,
      cautionContainer: Color.lerp(cautionContainer, other.cautionContainer, t)!,
      onCautionContainer: Color.lerp(onCautionContainer, other.onCautionContainer, t)!,
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer: Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
    );
  }
}

ThemeData buildMd3Theme(ColorScheme scheme) {
  final isDark = scheme.brightness == Brightness.dark;
  final inputBorderRadius = BorderRadius.circular(14);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    extensions: [isDark ? LauncherSemanticColors.dark : LauncherSemanticColors.light],
    scaffoldBackgroundColor: scheme.surface,
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: inputBorderRadius,
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: inputBorderRadius,
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: inputBorderRadius,
        borderSide: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.45)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: inputBorderRadius,
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: inputBorderRadius,
        borderSide: BorderSide(color: scheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: inputBorderRadius,
        borderSide: BorderSide(color: scheme.error, width: 1.6),
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLow,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: isDark
          ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent)
          : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 560),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        side: WidgetStatePropertyAll(
          BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.75),
            width: 1.0,
          ),
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.primaryContainer;
          }
          return scheme.surfaceContainerLow;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.onPrimaryContainer;
          }
          return scheme.onSurface;
        }),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      selectedColor: scheme.primaryContainer,
      checkmarkColor: scheme.onPrimaryContainer,
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        color: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.onPrimaryContainer;
          }
          return scheme.onSurface;
        }),
      ),
      side: BorderSide(
        color: scheme.outlineVariant.withValues(alpha: 0.65),
        width: 1.0,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: 0.45),
      thickness: 0.8,
      space: 1,
    ),
  );
}
