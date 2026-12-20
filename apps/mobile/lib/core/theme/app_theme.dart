import 'package:flutter/material.dart';

abstract final class AppColors {
  static const indigo = Color(0xff514aca);
  static const ink = Color(0xff191b36);
  static const paper = Color(0xfffafaff);
  static const midnight = Color(0xff101222);
  static const periwinkle = Color(0xffb7b4ff);
  static const apricot = Color(0xffffd49e);
}

abstract final class Motion {
  static const quick = Duration(milliseconds: 150);
  static const standard = Duration(milliseconds: 250);
  static const reveal = Duration(milliseconds: 400);
  static const delight = Duration(milliseconds: 500);
  static const smooth = Cubic(.22, 1, .36, 1);

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Duration duration(BuildContext context, Duration value) =>
      reduced(context) ? Duration.zero : value;

  static AnimationStyle sheet(BuildContext context) => reduced(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(duration: standard, reverseDuration: quick);
}

ThemeData nextbellTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final panel = dark ? const Color(0xff1c1f34) : Colors.white;
  final ink = dark ? const Color(0xfff5f5ff) : AppColors.ink;
  final secondary = dark ? const Color(0xffb0b3cd) : const Color(0xff626680);

  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.indigo,
    brightness: brightness,
    primary: dark ? AppColors.periwinkle : AppColors.indigo,
    onPrimary: dark ? AppColors.midnight : Colors.white,
    surface: dark ? AppColors.midnight : AppColors.paper,
    onSurface: ink,
    onSurfaceVariant: secondary,
    surfaceContainerLow: dark
        ? const Color(0xff252941)
        : const Color(0xffeff0fa),
    outlineVariant: dark ? const Color(0xff32364e) : const Color(0xffe4e5f0),
    primaryContainer: dark ? const Color(0xff343560) : const Color(0xffeae9ff),
    onPrimaryContainer: dark
        ? const Color(0xffdbdaff)
        : const Color(0xff403aa4),
  );

  TextStyle type(
    double size,
    FontWeight weight, {
    double spacing = 0,
    double height = 1.35,
    Color? color,
  }) => TextStyle(
    fontFamily: 'Manrope',
    fontSize: size,
    fontWeight: weight,
    letterSpacing: spacing,
    height: height,
    color: color ?? ink,
  );

  final text = TextTheme(
    headlineLarge: type(34, FontWeight.w800, spacing: -1.25, height: 1.16),
    headlineMedium: type(27, FontWeight.w800, spacing: -.9, height: 1.2),
    titleLarge: type(21, FontWeight.w800, spacing: -.6),
    titleMedium: type(16, FontWeight.w700, spacing: -.25),
    titleSmall: type(14, FontWeight.w700),
    bodyLarge: type(16, FontWeight.w500, height: 1.5),
    bodyMedium: type(14, FontWeight.w500, height: 1.5, color: secondary),
    bodySmall: type(13, FontWeight.w500, color: secondary),
    labelLarge: type(15, FontWeight.w700),
    labelMedium: type(13, FontWeight.w700),
    labelSmall: type(12, FontWeight.w700, color: secondary),
  );

  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide.none,
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Manrope',
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    textTheme: text,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: text.titleMedium!.copyWith(fontSize: 17),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      color: panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: text.titleMedium,
      subtitleTextStyle: text.bodySmall,
      iconColor: scheme.primary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      minLeadingWidth: 24,
      horizontalTitleGap: 14,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 54),
        shape: buttonShape,
        textStyle: text.titleMedium,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        side: BorderSide(color: scheme.outlineVariant, width: 1.5),
        shape: buttonShape,
        textStyle: text.titleMedium,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      selectedColor: scheme.primaryContainer,
      checkmarkColor: scheme.onPrimaryContainer,
      labelStyle: text.titleSmall,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: panel,
      showDragHandle: true,
      dragHandleColor: scheme.outlineVariant,
      dragHandleSize: const Size(40, 5),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
  );
}
