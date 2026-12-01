import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ============ BRAND (kuning + oranye Sikepal) ============
  static const brandYellow = Color(0xFFFFC107);
  static const brandAmber = Color(0xFFFFB300);
  static const brandDeep = Color(0xFFFFA000);
  static const accent = Color(0xFFFF7043);
  static const accentDark = Color(0xFFF4511E);

  static const brandGradient = LinearGradient(
    colors: [brandYellow, brandAmber],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const headerGradient = LinearGradient(
    colors: [Color(0xFFFFCA28), brandAmber, brandDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const accentGradient = LinearGradient(
    colors: [Color(0xFFFF8A65), accent, accentDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ============ SEMANTIC ============
  static const primary = accent;
  static const primaryDark = accentDark;
  static const primaryLight = Color(0xFFFFF3E0);

  static const background = Color(0xFFF6F7FB);
  static const surface = Colors.white;
  static const border = Color(0xFFE9ECF2);

  static const textPrimary = Color(0xFF111827);
  static const textSecondary = Color(0xFF6B7280);
  static const textHint = Color(0xFF9CA3AF);

  static const success = Color(0xFF16A34A);
  static const successLight = Color(0xFFDCFCE7);
  static const warning = Color(0xFFF59E0B);
  static const warningLight = Color(0xFFFEF3C7);
  static const danger = Color(0xFFDC2626);
  static const dangerLight = Color(0xFFFEE2E2);
  static const info = Color(0xFF1976D2);
  static const purple = Color(0xFF9333EA);

  // ============ SHADOWS ============
  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: const Color(0xFF1F2937).withValues(alpha: 0.06),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ];

  static List<BoxShadow> get liftShadow => [
        BoxShadow(
          color: const Color(0xFF1F2937).withValues(alpha: 0.10),
          blurRadius: 28,
          offset: const Offset(0, 12),
        ),
      ];

  static List<BoxShadow> glow(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.35),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ];
}
