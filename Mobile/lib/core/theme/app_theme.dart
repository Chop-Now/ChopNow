// ignore: undefined_shown_name, unused_import
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import '../../ui/cn_tokens.dart';

/// The Material text roles on the Stitch type scale (bundled Poppins).
final TextTheme _text = TextTheme(
  displayLarge: CnText.displayLg.copyWith(color: CnColors.onSurface),
  displayMedium: CnText.displayMd.copyWith(color: CnColors.onSurface),
  displaySmall: CnText.headlineLg.copyWith(color: CnColors.onSurface),
  headlineLarge: CnText.headlineLg.copyWith(color: CnColors.onSurface),
  headlineMedium: CnText.headlineMd.copyWith(color: CnColors.onSurface),
  headlineSmall: CnText.titleSm.copyWith(color: CnColors.onSurface),
  titleLarge: CnText.headlineMd.copyWith(color: CnColors.onSurface),
  titleMedium: CnText.titleSm.copyWith(color: CnColors.onSurface),
  titleSmall: CnText.labelLg.copyWith(color: CnColors.onSurface),
  bodyLarge: CnText.bodyLg.copyWith(color: CnColors.onSurface),
  bodyMedium: CnText.bodyMd.copyWith(color: CnColors.onSurface),
  bodySmall: CnText.custom(size: 12, line: 18, color: CnColors.onSurfaceVariant),
  labelLarge: CnText.labelLg.copyWith(color: CnColors.onSurface),
  labelMedium: CnText.labelMd.copyWith(color: CnColors.onSurfaceVariant),
  labelSmall: CnText.labelSm.copyWith(color: CnColors.onSurfaceVariant),
);

/// The app's Material theme. The approved design is light only.
class AppTheme {
  AppTheme._();

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: const ColorScheme.light(
          primary: CnColors.primaryContainer,
          primaryContainer: CnColors.primaryFixed,
          secondary: CnColors.sunnyYellow,
          secondaryContainer: CnColors.secondaryFixed,
          surface: CnColors.surfaceContainerLowest,
          error: CnColors.error,
          onPrimary: Colors.white,
          onSecondary:
              CnColors.primary, // Char — white on Now Yellow is 1.58:1
          onSurface: CnColors.onSurface,
          onError: Colors.white,
          outline: CnColors.outlineVariant,
        ),
        scaffoldBackgroundColor: CnColors.surface,
        textTheme: _text,

        // AppBar
        appBarTheme: AppBarTheme(
          backgroundColor: CnColors.surfaceContainerLowest,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0.5,
          shadowColor: CnColors.outlineVariant,
          iconTheme:
              const IconThemeData(color: CnColors.onSurface, size: 22),
          actionsIconTheme:
              const IconThemeData(color: CnColors.onSurface, size: 22),
          titleTextStyle: _text.titleLarge?.copyWith(
            color: CnColors.onSurface,
            fontWeight: FontWeight.w700,
          ),
          centerTitle: false,
        ),

        // Card
        cardTheme: CardThemeData(
          color: CnColors.surfaceContainerLowest,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: CnColors.outlineVariant, width: 1),
          ),
          margin: EdgeInsets.zero,
        ),

        // Input
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: CnColors.surfaceContainerLowest,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: CnColors.outlineVariant),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: CnColors.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: CnColors.primaryContainer, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: CnColors.error),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: CnColors.error, width: 1.5),
          ),
          labelStyle: _text.bodyMedium
              ?.copyWith(color: CnColors.onSurfaceVariant),
          hintStyle: _text.bodyMedium
              ?.copyWith(color: CnColors.outline),
        ),

        // ElevatedButton
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: CnColors.primaryContainer,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: _text.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        // OutlinedButton
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: CnColors.primaryContainer,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            side: const BorderSide(color: CnColors.primaryContainer),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: _text.titleMedium,
          ),
        ),

        // TextButton
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: CnColors.primaryContainer,
            textStyle: _text.titleSmall,
          ),
        ),

        // Chip
        chipTheme: ChipThemeData(
          backgroundColor: CnColors.surfaceContainer,
          selectedColor: CnColors.primaryFixed,
          labelStyle: _text.labelMedium,
          side: const BorderSide(color: CnColors.outlineVariant),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        ),

        // BottomNavigationBar
        bottomNavigationBarTheme: BottomNavigationBarThemeData(
          backgroundColor: CnColors.surfaceContainerLowest,
          selectedItemColor: CnColors.primaryContainer,
          unselectedItemColor: CnColors.onSurfaceVariant,
          elevation: 0,
          selectedLabelStyle: _text.labelSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: _text.labelSmall,
          type: BottomNavigationBarType.fixed,
        ),

        // Divider
        dividerTheme: const DividerThemeData(
          color: CnColors.outlineVariant,
          thickness: 1,
          space: 1,
        ),

        // SnackBar
        snackBarTheme: SnackBarThemeData(
          backgroundColor: CnColors.onSurface,
          contentTextStyle:
              _text.bodyMedium?.copyWith(color: Colors.white),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          behavior: SnackBarBehavior.floating,
        ),

        // Time picker: the selected hour/minute box defaulted to pale green with
        // white digits (unreadable). Selected = Moringa with white digits.
        timePickerTheme: TimePickerThemeData(
          backgroundColor: CnColors.surfaceContainerLowest,
          hourMinuteColor: WidgetStateColor.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? CnColors.primaryContainer
                  : CnColors.surfaceContainerLow),
          hourMinuteTextColor: WidgetStateColor.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? Colors.white
                  : CnColors.primaryContainer),
        ),

        // Dialogs: white card, 20px corners, Anton title (the design's look).
        dialogTheme: DialogThemeData(
          backgroundColor: CnColors.surfaceContainerLowest,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CnRadius.lg),
          ),
          titleTextStyle: CnText.antonCustom(
            size: 26,
            line: 28,
            color: CnColors.primaryContainer,
          ),
          contentTextStyle:
              CnText.bodyLg.copyWith(color: CnColors.onSurfaceVariant),
        ),

        // Bottom sheets: white, 28px top corners.
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: CnColors.surfaceContainerLowest,
          modalBackgroundColor: CnColors.surfaceContainerLowest,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(CnRadius.xl),
            ),
          ),
          clipBehavior: Clip.antiAlias,
        ),

        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          },
        ),

        // NavigationBar (Material 3)
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: CnColors.surfaceContainerLowest,
          indicatorColor: CnColors.primaryFixed,
          iconTheme: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const IconThemeData(color: CnColors.primaryContainer, size: 22);
            }
            return const IconThemeData(
                color: CnColors.onSurfaceVariant, size: 22);
          }),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return _text.labelSmall?.copyWith(
                color: CnColors.primaryContainer,
                fontWeight: FontWeight.w700,
              );
            }
            return _text.labelSmall
                ?.copyWith(color: CnColors.onSurfaceVariant);
          }),
          height: 64,
          surfaceTintColor: Colors.transparent,
          shadowColor: CnColors.outlineVariant,
          elevation: 8,
        ),
      );
}
