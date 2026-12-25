import 'package:material_ui/material_ui.dart';

class AppPalette {
  const AppPalette({
    required this.primary,
    required this.onPrimary,
    required this.primaryDark,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceMuted,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.inputFill,
    required this.chipFill,
    required this.tableHeader,
    required this.tableStripe,
    required this.success,
    required this.warning,
    required this.warningText,
    required this.warningBg,
    required this.warningBorder,
    required this.danger,
    required this.dangerText,
    required this.dangerBg,
    required this.dangerBorder,
    required this.info,
    required this.infoText,
    required this.infoBg,
    required this.infoBorder,
    required this.neutral,
    required this.inputHint,
    required this.iconMuted,
    required this.shadow,
    required this.snackBackground,
    required this.snackForeground,
  });

  final Color primary;
  final Color onPrimary;
  final Color primaryDark;
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceMuted;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color inputFill;
  final Color chipFill;
  final Color tableHeader;
  final Color tableStripe;
  final Color success;
  final Color warning;
  final Color warningText;
  final Color warningBg;
  final Color warningBorder;
  final Color danger;
  final Color dangerText;
  final Color dangerBg;
  final Color dangerBorder;
  final Color info;
  final Color infoText;
  final Color infoBg;
  final Color infoBorder;
  final Color neutral;
  final Color inputHint;
  final Color iconMuted;
  final Color shadow;
  final Color snackBackground;
  final Color snackForeground;

  static const AppPalette light = AppPalette(
    primary: Color(0xFF1558A6),
    onPrimary: Colors.white,
    primaryDark: Color(0xFF0F3F7A),
    background: Color(0xFFF3F6FA),
    surface: Colors.white,
    surfaceAlt: Color(0xFFFAFCFE),
    surfaceMuted: Color(0xFFEEF4FB),
    border: Color(0xFFE2E8F0),
    textPrimary: Color(0xFF18212F),
    textSecondary: Color(0xFF5B6778),
    textMuted: Color(0xFFA4AFBD),
    inputFill: Color(0xFFF7F9FC),
    chipFill: Color(0xFFF1F5FA),
    tableHeader: Color(0xFFF1F6FC),
    tableStripe: Color(0xFFFAFCFF),
    success: Color(0xFF0F7B6C),
    warning: Color(0xFF9A5B13),
    warningText: Color(0xFF7D4A0B),
    warningBg: Color(0xFFFFF8EC),
    warningBorder: Color(0xFFF2DDB8),
    danger: Color(0xFFC4402F),
    dangerText: Color(0xFF9C2F28),
    dangerBg: Color(0xFFFFF3F2),
    dangerBorder: Color(0xFFF3D5D1),
    info: Color(0xFF1D6FA5),
    infoText: Color(0xFF36577F),
    infoBg: Color(0xFFEFF5FC),
    infoBorder: Color(0xFFD9E7F7),
    neutral: Color(0xFF5A6677),
    inputHint: Color(0xFF94A3B8),
    iconMuted: Color(0xFF7C8A9E),
    shadow: Color(0x1A0E3F80),
    snackBackground: Color(0xFF1B2738),
    snackForeground: Colors.white,
  );

  static const AppPalette dark = AppPalette(
    primary: Color(0xFF7FBFFF),
    onPrimary: Color(0xFF062744),
    primaryDark: Color(0xFFA8D3FF),
    background: Color(0xFF0B121B),
    surface: Color(0xFF141D28),
    surfaceAlt: Color(0xFF182331),
    surfaceMuted: Color(0xFF1C2A3A),
    border: Color(0xFF263548),
    textPrimary: Color(0xFFE6EDF7),
    textSecondary: Color(0xFF98AAC0),
    textMuted: Color(0xFF71859D),
    inputFill: Color(0xFF18232F),
    chipFill: Color(0xFF1A2635),
    tableHeader: Color(0xFF1D2D40),
    tableStripe: Color(0xFF17222F),
    success: Color(0xFF4FD1B0),
    warning: Color(0xFFF0B35E),
    warningText: Color(0xFFF4C983),
    warningBg: Color(0xFF2A2113),
    warningBorder: Color(0xFF5A4523),
    danger: Color(0xFFFF8A80),
    dangerText: Color(0xFFFFB4AC),
    dangerBg: Color(0xFF2E1A1B),
    dangerBorder: Color(0xFF5C3033),
    info: Color(0xFF6AB8E8),
    infoText: Color(0xFFA7D3EE),
    infoBg: Color(0xFF142736),
    infoBorder: Color(0xFF284A63),
    neutral: Color(0xFFA6B4C7),
    inputHint: Color(0xFF66788D),
    iconMuted: Color(0xFF7E90A6),
    shadow: Color(0x66000000),
    snackBackground: Color(0xFF263548),
    snackForeground: Color(0xFFF0F5FC),
  );
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => AppTheme.paletteOf(this);
}

class AppTheme {
  static const Color primary = Color(0xFF1558A6);
  static const Color primaryDark = Color(0xFF0F3F7A);
  static const Color accent = Color(0xFF2F80D9);
  static const Color background = Color(0xFFF3F6FA);
  static const Color surface = Colors.white;
  static const Color textPrimary = Color(0xFF18212F);
  static const Color textSecondary = Color(0xFF5B6778);
  static const Color border = Color(0xFFE2E8F0);

  static const List<String> fontFallbacks = [
    'Noto Sans CJK SC',
    'Source Han Sans SC',
    'Microsoft YaHei',
    'PingFang SC',
    'sans-serif',
  ];

  static AppPalette paletteOf(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
  }

  static ThemeData get light => _build(AppPalette.light, Brightness.light);

  static ThemeData get dark => _build(AppPalette.dark, Brightness.dark);

  static ThemeData _build(AppPalette p, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
    ).copyWith(
      primary: p.primary,
      onPrimary: p.onPrimary,
      secondary: p.info,
      onSecondary: isDark ? const Color(0xFF062333) : Colors.white,
      error: p.danger,
      onError: isDark ? const Color(0xFF3D0806) : Colors.white,
      surface: p.surface,
      onSurface: p.textPrimary,
      onSurfaceVariant: p.textSecondary,
      outline: p.border,
      outlineVariant: p.border,
      surfaceContainerLowest: p.background,
      surfaceContainerLow: p.surfaceAlt,
      surfaceContainer: p.surfaceMuted,
      surfaceContainerHigh: p.surfaceMuted,
      surfaceContainerHighest: p.surfaceMuted,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      fontFamilyFallback: fontFallbacks,
      splashFactory: InkSparkle.splashFactory,
    );

    final textTheme = base.textTheme
        .apply(
          bodyColor: p.textPrimary,
          displayColor: p.textPrimary,
          fontFamilyFallback: fontFallbacks,
        )
        .copyWith(
          displaySmall: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            height: 1.2,
            letterSpacing: -0.6,
            color: p.textPrimary,
          ),
          headlineSmall: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            height: 1.25,
            letterSpacing: -0.3,
            color: p.textPrimary,
          ),
          titleLarge: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            height: 1.3,
            color: p.textPrimary,
          ),
          titleMedium: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            height: 1.35,
            color: p.textPrimary,
          ),
          titleSmall: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.35,
            color: p.textPrimary,
          ),
          bodyLarge: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            height: 1.6,
            color: p.textPrimary,
          ),
          bodyMedium: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            height: 1.55,
            color: p.textPrimary,
          ),
          bodySmall: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            height: 1.5,
            color: p.textSecondary,
          ),
          labelLarge: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
            color: p.textPrimary,
          ),
        );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: p.surface,
        foregroundColor: p.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: p.textPrimary,
          fontFamilyFallback: fontFallbacks,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.border),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: p.border,
        thickness: 1,
        space: 1,
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: p.chipFill,
        selectedColor: p.primary.withValues(alpha: isDark ? 0.2 : 0.12),
        side: BorderSide(color: p.border),
        labelStyle: TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 13,
          color: p.textSecondary,
        ),
        secondaryLabelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 13,
          color: p.primary,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.inputFill,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        labelStyle: TextStyle(color: p.textSecondary),
        hintStyle: TextStyle(color: p.inputHint),
        prefixIconColor: p.iconMuted,
        suffixIconColor: p.iconMuted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.danger, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            fontFamilyFallback: fontFallbacks,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          side: BorderSide(color: p.border),
          foregroundColor: p.textPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFamilyFallback: fontFallbacks,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFamilyFallback: fontFallbacks,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.primary.withValues(alpha: isDark ? 0.2 : 0.12),
        elevation: 0,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            fontSize: 11.5,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? p.primary
                : p.textSecondary,
            fontFamilyFallback: fontFallbacks,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          return IconThemeData(
            size: 23,
            color: states.contains(WidgetState.selected)
                ? p.primary
                : p.textSecondary,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.primary.withValues(alpha: isDark ? 0.2 : 0.12),
        selectedIconTheme: IconThemeData(color: p.primary, size: 22),
        unselectedIconTheme: IconThemeData(color: p.textSecondary, size: 22),
        selectedLabelTextStyle: TextStyle(
          color: p.primary,
          fontWeight: FontWeight.w700,
          fontSize: 13,
          fontFamilyFallback: fontFallbacks,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: p.textSecondary,
          fontWeight: FontWeight.w500,
          fontSize: 13,
          fontFamilyFallback: fontFallbacks,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.snackBackground,
        contentTextStyle: TextStyle(
          color: p.snackForeground,
          fontSize: 14,
          fontFamilyFallback: fontFallbacks,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: p.textPrimary,
          fontFamilyFallback: fontFallbacks,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.primary,
        linearTrackColor: p.surfaceMuted,
      ),
    );
  }
}
