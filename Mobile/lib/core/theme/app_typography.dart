import 'package:flutter/material.dart';
import '../../ui/cn_tokens.dart';
import 'app_colors.dart';

/// LEGACY text theme bridge, now on bundled Poppins (no network font fetch).
///
/// New screens use `CnText` in `lib/ui/cn_tokens.dart`. This maps the
/// Material text roles onto the same Stitch type scale so un-rebuilt screens
/// already render in Poppins.
class AppTypography {
  AppTypography._();

  static TextTheme get textTheme => TextTheme(
        displayLarge: CnText.displayLg.copyWith(color: AppColors.textPrimary),
        displayMedium: CnText.displayMd.copyWith(color: AppColors.textPrimary),
        displaySmall: CnText.headlineLg.copyWith(color: AppColors.textPrimary),
        headlineLarge:
            CnText.headlineLg.copyWith(color: AppColors.textPrimary),
        headlineMedium:
            CnText.headlineMd.copyWith(color: AppColors.textPrimary),
        headlineSmall: CnText.titleSm.copyWith(color: AppColors.textPrimary),
        titleLarge: CnText.headlineMd.copyWith(color: AppColors.textPrimary),
        titleMedium: CnText.titleSm.copyWith(color: AppColors.textPrimary),
        titleSmall: CnText.labelLg.copyWith(color: AppColors.textPrimary),
        bodyLarge: CnText.bodyLg.copyWith(color: AppColors.textPrimary),
        bodyMedium: CnText.bodyMd.copyWith(color: AppColors.textPrimary),
        bodySmall: CnText.custom(size: 12, line: 18, color: AppColors.textSecondary),
        labelLarge: CnText.labelLg.copyWith(color: AppColors.textPrimary),
        labelMedium: CnText.labelMd.copyWith(color: AppColors.textSecondary),
        labelSmall: CnText.labelSm.copyWith(color: AppColors.textSecondary),
      );
}
