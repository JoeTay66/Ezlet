import 'package:flutter/material.dart';

class AppColors {
  static const Color primaryPink = Color(0xFFFC8EAC);
  static const Color lightPink = Color(0xFFFFD1DC);
  static const Color darkPink = Color(0xFFE91E63);

  static const Color transferBackground = Color.fromARGB(255, 251, 236, 241); 
  static const Color transferCardBackground = Colors.white; 
  static const Color transferBorder = Color.fromARGB(255, 246, 226, 226);
  static const Color swapButtonBackground = Color.fromARGB(255, 251, 242, 242); 

  // Light theme colors 
  static const Color lightBackground = Color(0xFFFAF8FC);
  static const Color lightSurface = Colors.white;
  static const Color lightCard = Colors.white; 
  static const Color lightTextPrimary = Colors.black;
  static const Color lightTextSecondary = Color(0xFF757575);
  static const Color lightDivider = Color(0xFFE0E0E0);
  
  // Dark theme colors
  static const Color darkBackground = Color(0xFF121212);
  static const Color darkSurface = Color(0xFF1E1E1E);
  static const Color darkCard = Color(0xFF2D2D2D);
  static const Color darkTextPrimary = Colors.white;
  static const Color darkTextSecondary = Color(0xFFBDBDBD);
  static const Color darkDivider = Color(0xFF424242);
  
  // Status colors
  static const Color warningRed = Color(0xFFFF4757);
  static const Color warningRedDark = Color(0xFFFF3838);
  static const Color success = Color(0xFF4CAF50);
  static const Color error = Color(0xFFFF5252);
  static const Color info = Color(0xFF2196F3);
  static const Color gold = Color(0xFFFFD700);
  static const Color goldSecondary = Color(0xFFFFB74D);
  
  /// Get background color for current theme
  static Color getBackgroundColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkBackground
        : lightBackground;
  }
  
  /// Get surface color for current theme
  static Color getSurfaceColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkSurface
        : lightSurface;
  }
  
  /// Get card color for current theme 
  static Color getCardColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const Color.fromARGB(255, 60, 56, 62)
        : const Color.fromARGB(255, 246, 242, 242); 
  }

  static BoxDecoration getCardDecoration(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark
      ? BoxDecoration(
         gradient: AppColors.darkcardGradient,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color.fromARGB(255, 45, 44, 44),
          ),
        )
      : BoxDecoration(
          gradient: AppColors.lightcardGradient,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color.fromARGB(255, 252, 231, 236),
          ),

        );
}

  /// Get transfer input background 
  static Color getTransferInputBackground(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const Color.fromARGB(255, 60, 56, 62)
        : transferBackground;
  }

  /// Get swap button background
  static Color getSwapButtonBackground(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const Color.fromARGB(255, 80, 76, 82)
        : swapButtonBackground;
  }

  /// Get swap button border 
  static Color getSwapButtonBorder(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? primaryPink.withOpacity(0.3)
        : transferBorder;
  }
  
  /// Get primary text color for current theme
  static Color getTextPrimaryColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkTextPrimary
        : lightTextPrimary;
  }
  
  /// Get secondary text color for current theme
  static Color getTextSecondaryColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkTextSecondary
        : lightTextSecondary;
  }
  
  /// Get divider color for current theme
  static Color getDividerColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkDivider
        : lightDivider;
  }
    
  /// Get primary pink with opacity
  static Color getPinkWithOpacity(double opacity) {
    return primaryPink.withOpacity(opacity);
  }
  
  /// Get light pink with opacity
  static Color getLightPinkWithOpacity(double opacity) {
    return const Color.fromARGB(255, 240, 136, 160).withOpacity(opacity);
  }
  
  /// Get dark pink with opacity
  static Color getDarkPinkWithOpacity(double opacity) {
    return darkPink.withOpacity(opacity);
  }
  
  /// Primary pink theme gradient
  static LinearGradient get primaryPinkGradient => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryPink, darkPink],
  );
  
  /// Warning color gradient
  static LinearGradient get warningGradient => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [warningRed, warningRedDark],
  );
  
  /// Gold color gradient
  static RadialGradient get goldGradient => const RadialGradient(
    colors: [gold, goldSecondary],
  );
  
  /// Dark mode background gradient
  static LinearGradient get darkBackgroundGradient => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1A1A1A),
      Color(0xFF4A1A3A),
      Color(0xFF2D1B2E),
      Color(0xFF1A1A1A),
    ],
  );
  
  /// Light mode background gradient 
  static LinearGradient get lightBackgroundGradient => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Colors.white,
      Color(0xFFFFE1EC), 
      Colors.white,
    ],
  );

  static LinearGradient get darkcardGradient => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF4A1A3A),
      Color(0xFF1A1A1A),
      Color(0xFF1A1A1A),
      Color(0xFF2D1B2E),
    ],
  );

  static LinearGradient get lightcardGradient => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFFFE1EC), 
      Colors.white,
      Color(0xFFFFE1EC), 

    ],
  );

  /// Transfer chart container gradient 
  static LinearGradient get transferChartGradient => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Colors.white,
      Color(0xFFFFE1EC), 
      Colors.white,
    ],
  );
    
  /// Get background gradient based on current theme
  static LinearGradient getBackgroundGradient(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkBackgroundGradient
        : transferChartGradient; 
  }
  
  /// Get shadow color based on current theme
  static Color getShadowColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.black.withOpacity(0.5)
        : Colors.black.withOpacity(0.1); 
  }
  
  /// Get border color based on current theme
  static Color getBorderColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.black.withOpacity(0.5)
        : const Color.fromARGB(0, 210, 139, 139); 
  }

  /// Get focus border color 
  static Color getFocusBorderColor(BuildContext context) {
    return primaryPink; 
  }
}