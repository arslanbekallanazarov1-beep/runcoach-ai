import 'package:flutter/material.dart';

/// Elite Design System – Strava/Apple Fitness Level
abstract final class EliteColors {
  // Core Strava palette
  static const stravaOrange = Color(0xFFFC4C02);
  static const stravaOrangeLight = Color(0xFFFF6B35);
  static const stravaOrangeDark = Color(0xFFE04500);
  
  // Gradient accents
  static const gradientOrangeStart = Color(0xFFFC4C02);
  static const gradientOrangeEnd = Color(0xFFFF8B3D);
  static const gradientBlueStart = Color(0xFF0095FF);
  static const gradientBlueEnd = Color(0xFF66C4FF);
  
  // Background layers (dark theme)
  static const backgroundPrimary = Color(0xFF0A0A0C);
  static const backgroundBase = Color(0xFF0A0A0C);
  static const backgroundElevated = Color(0xFF141416);
  static const backgroundCard = Color(0xFF1A1A1C);
  static const backgroundHighlight = Color(0xFF242428);
  
  // Text hierarchy
  static const textPrimary = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFFB0B8C1);
  static const textTertiary = Color(0xFF6B7280);
  static const textAccent = Color(0xFFFC4C02);
  
  // Status colors
  static const statusSuccess = Color(0xFF10B981);
  static const statusWarning = Color(0xFFF59E0B);
  static const statusError = Color(0xFFEF4444);
  static const statusInfo = Color(0xFF3B82F6);
  
  // Heart rate zones (Z1-Z5)
  static const zoneZ1 = Color(0xFF10B981); // Green
  static const zoneZ2 = Color(0xFF3B82F6); // Blue
  static const zoneZ3 = Color(0xFFF59E0B); // Yellow
  static const zoneZ4 = Color(0xFFEF4444); // Red
  static const zoneZ5 = Color(0xFF8B5CF6); // Purple
  
  // Glow effects
  static const glowOrange = Color(0x40FC4C02);
  static const glowBlue = Color(0x400095FF);
  static const glowGreen = Color(0x4010B981);
}

/// Elite Typography System (Barlow/Barlow Condensed inspired)
abstract final class EliteTypography {
  /// Barlow Condensed (Headlines) - tight tracking, bold
  static TextStyle headlineLarge(BuildContext context) {
    return Theme.of(context).textTheme.headlineLarge!.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
      height: 1.1,
    );
  }
  
  static TextStyle headlineMedium(BuildContext context) {
    return Theme.of(context).textTheme.headlineMedium!.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
      height: 1.2,
    );
  }
  
  static TextStyle headlineSmall(BuildContext context) {
    return Theme.of(context).textTheme.headlineSmall!.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      height: 1.3,
    );
  }
  
  /// Barlow Regular (Body) - relaxed tracking
  static TextStyle titleLarge(BuildContext context) {
    return Theme.of(context).textTheme.titleLarge!.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
      height: 1.4,
    );
  }
  
  static TextStyle titleMedium(BuildContext context) {
    return Theme.of(context).textTheme.titleMedium!.copyWith(
      fontWeight: FontWeight.w500,
      letterSpacing: 0.1,
      height: 1.4,
    );
  }
  
  static TextStyle titleSmall(BuildContext context) {
    return Theme.of(context).textTheme.titleSmall!.copyWith(
      fontWeight: FontWeight.w500,
      letterSpacing: 0.15,
      height: 1.5,
    );
  }
  
  /// Barlow Condensed Bold (Metrics) - very tight
  static TextStyle metricLarge(BuildContext context) {
    return Theme.of(context).textTheme.headlineLarge!.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.8,
      height: 1.0,
    );
  }
  
  static TextStyle metricMedium(BuildContext context) {
    return Theme.of(context).textTheme.headlineMedium!.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.6,
      height: 1.0,
    );
  }
  
  static TextStyle metricSmall(BuildContext context) {
    return Theme.of(context).textTheme.headlineSmall!.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
      height: 1.0,
    );
  }
  
  /// Body text with better readability
  static TextStyle bodyLarge(BuildContext context) {
    return Theme.of(context).textTheme.bodyLarge!.copyWith(
      fontWeight: FontWeight.w400,
      letterSpacing: 0.15,
      height: 1.6,
    );
  }
  
  static TextStyle bodyMedium(BuildContext context) {
    return Theme.of(context).textTheme.bodyMedium!.copyWith(
      fontWeight: FontWeight.w400,
      letterSpacing: 0.15,
      height: 1.6,
    );
  }
  
  static TextStyle bodySmall(BuildContext context) {
    return Theme.of(context).textTheme.bodySmall!.copyWith(
      fontWeight: FontWeight.w400,
      letterSpacing: 0.2,
      height: 1.6,
    );
  }
  
  /// Labels and captions
  static TextStyle labelLarge(BuildContext context) {
    return Theme.of(context).textTheme.labelLarge!.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
      height: 1.4,
    );
  }
  
  static TextStyle labelMedium(BuildContext context) {
    return Theme.of(context).textTheme.labelMedium!.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
      height: 1.4,
    );
  }
  
  static TextStyle labelSmall(BuildContext context) {
    return Theme.of(context).textTheme.labelSmall!.copyWith(
      fontWeight: FontWeight.w500,
      letterSpacing: 0.5,
      height: 1.4,
    );
  }
}

/// Elite gradient system
abstract final class EliteGradients {
  /// Primary orange gradient (Strava style)
  static const LinearGradient primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      EliteColors.gradientOrangeStart,
      EliteColors.gradientOrangeEnd,
    ],
  );
  
  /// Blue gradient for recovery/cool data
  static const LinearGradient blue = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      EliteColors.gradientBlueStart,
      EliteColors.gradientBlueEnd,
    ],
  );
  
  /// Card background gradient
  static const LinearGradient cardBackground = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1A1A1C),
      Color(0xFF141416),
    ],
  );
}

/// Complete Elite Theme Data
abstract final class EliteTheme {
  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);
    
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: EliteColors.stravaOrange,
        onPrimary: Colors.white,
        secondary: EliteColors.stravaOrangeLight,
        onSecondary: Colors.white,
        surface: EliteColors.backgroundCard,
        surfaceContainerHighest: EliteColors.backgroundHighlight,
        surfaceContainerHigh: EliteColors.backgroundElevated,
        surfaceContainer: EliteColors.backgroundCard,
        surfaceContainerLow: EliteColors.backgroundElevated,
        surfaceContainerLowest: EliteColors.backgroundBase,
        outline: EliteColors.textTertiary,
        outlineVariant: const Color(0x1AFFFFFF),
      ),
      scaffoldBackgroundColor: EliteColors.backgroundBase,
      appBarTheme: AppBarTheme(
        backgroundColor: EliteColors.backgroundElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        titleTextStyle: base.textTheme.titleLarge!.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: EliteColors.backgroundCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: EliteColors.stravaOrange,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: EliteColors.stravaOrange,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: EliteColors.backgroundElevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: EliteColors.textTertiary.withAlpha(64)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: EliteColors.textTertiary.withAlpha(64)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: EliteColors.stravaOrange, width: 1.5),
        ),
        labelStyle: const TextStyle(color: EliteColors.textSecondary),
        hintStyle: const TextStyle(color: EliteColors.textTertiary),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0x1AFFFFFF),
        space: 1,
        thickness: 0.5,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: EliteColors.backgroundHighlight,
        selectedColor: EliteColors.stravaOrange.withAlpha(40),
        checkmarkColor: EliteColors.stravaOrange,
        labelStyle: const TextStyle(
          color: EliteColors.textSecondary,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.1,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        side: BorderSide.none,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: EliteColors.stravaOrange,
        linearTrackColor: EliteColors.backgroundHighlight,
      ),
    );
  }
  
  /// Create a gradient overlay effect for cards
  static BoxDecoration cardDecoration({
    bool withGradient = false,
    bool withGlow = false,
    Color glowColor = EliteColors.stravaOrange,
  }) {
    return BoxDecoration(
      color: EliteColors.backgroundCard,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: const Color(0x14FFFFFF),
        width: 1,
      ),
      boxShadow: [
        ...EliteShadows.deepCard,
        if (withGlow) ...EliteShadows.glow(glowColor),
      ],
      gradient: withGradient ? EliteGradients.cardBackground : null,
    );
  }
  
  /// Elite card widget builder
  static Widget buildEliteCard({
    required BuildContext context,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(20),
    bool withGradient = false,
    bool withGlow = false,
    Color glowColor = EliteColors.stravaOrange,
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: cardDecoration(
        withGradient: withGradient,
        withGlow: withGlow,
        glowColor: glowColor,
      ),
      child: child,
    );
  }
}

/// Re-add missing EliteShadows class
abstract final class EliteShadows {
  /// Deep neomorphic shadows for elevated cards
  static const List<BoxShadow> deepCard = [
    BoxShadow(
      color: Color(0x30000000),
      blurRadius: 32,
      offset: Offset(0, 16),
      spreadRadius: -12,
    ),
    BoxShadow(
      color: Color(0x15000000),
      blurRadius: 12,
      offset: Offset(0, 4),
      spreadRadius: -2,
    ),
  ];
  
  /// Soft inner shadow for inset effects
  static const List<BoxShadow> innerSoft = [
    BoxShadow(
      color: Color(0x0A000000),
      blurRadius: 8,
      offset: Offset(0, 2),
      spreadRadius: -1,
    ),
    BoxShadow(
      color: Color(0x08FFFFFF),
      blurRadius: 4,
      offset: Offset(0, -1),
      spreadRadius: -1,
    ),
  ];
  
  /// Neon glow effect for metrics and highlights
  static List<BoxShadow> glow(Color color) => [
    BoxShadow(
      color: color.withAlpha(64),
      blurRadius: 24,
      spreadRadius: -4,
    ),
    BoxShadow(
      color: color.withAlpha(32),
      blurRadius: 12,
      spreadRadius: -2,
    ),
  ];
  
  /// Floating button shadow
  static const List<BoxShadow> floatingButton = [
    BoxShadow(
      color: Color(0x40000000),
      blurRadius: 20,
      offset: Offset(0, 8),
    ),
    BoxShadow(
      color: Color(0x20000000),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];
}