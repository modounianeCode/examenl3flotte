import 'package:material_ui/material_ui.dart';

/// Thème de l'application : une direction « carnet de bord » sobre et
/// contrastée, pensée pour être lue en plein soleil comme dans un bureau.
class AppTheme {
  AppTheme._();

  // Palette de base
  static const Color encre = Color(0xFF122521);
  static const Color encreDouce = Color(0xFF5D6B67);
  static const Color couleurPrincipale = Color(0xFF0F4C44);
  static const Color couleurFond = Color(0xFFF4F2EB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color bordure = Color(0xFFE2E0D6);
  static const Color accentCarburant = Color(0xFFF0A83A);
  static const Color accentCarburantClair = Color(0xFFFDF1DC);
  static const Color succes = Color(0xFF2E7D55);
  static const Color alerte = Color(0xFFC77A12);
  static const Color danger = Color(0xFFB83B2E);

  static const BorderRadius rayonCarte = BorderRadius.all(Radius.circular(18));
  static const BorderRadius rayonChamp = BorderRadius.all(Radius.circular(14));
  static const BorderRadius rayonBouton = BorderRadius.all(Radius.circular(14));

  static ThemeData get clair {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: couleurPrincipale,
          brightness: Brightness.light,
        ).copyWith(
          primary: couleurPrincipale,
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFFD8EBE4),
          onPrimaryContainer: const Color(0xFF0A2E29),
          secondary: const Color(0xFF8A5A13),
          onSecondary: Colors.white,
          secondaryContainer: accentCarburantClair,
          onSecondaryContainer: const Color(0xFF3B2606),
          tertiary: const Color(0xFF3F5D7A),
          onTertiary: Colors.white,
          tertiaryContainer: const Color(0xFFDDE8F3),
          onTertiaryContainer: const Color(0xFF132A3E),
          error: danger,
          onError: Colors.white,
          errorContainer: const Color(0xFFF9E1DD),
          onErrorContainer: const Color(0xFF5A160E),
          surface: surface,
          onSurface: encre,
          onSurfaceVariant: encreDouce,
          outline: const Color(0xFFB9BDB5),
          outlineVariant: bordure,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: const Color(0xFFFAF9F4),
          surfaceContainer: const Color(0xFFF1EFE7),
          surfaceContainerHigh: const Color(0xFFECEAE1),
          surfaceContainerHighest: const Color(0xFFE7E5DC),
        );

    final bord = OutlineInputBorder(
      borderRadius: rayonChamp,
      borderSide: const BorderSide(color: Color(0xFFD7D6CC)),
    );

    final textTheme = _construireTypographie();

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Lato',
      colorScheme: scheme,
      scaffoldBackgroundColor: couleurFond,
      textTheme: textTheme,
      iconTheme: const IconThemeData(color: encreDouce, size: 22),
      appBarTheme: AppBarThemeData(
        backgroundColor: couleurFond,
        foregroundColor: encre,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 4,
        toolbarHeight: 60,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: encre,
          fontWeight: FontWeight.w700,
          fontSize: 21,
        ),
        iconTheme: const IconThemeData(color: encre, size: 24),
        actionsIconTheme: const IconThemeData(color: encre, size: 24),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: Colors.white,
        errorMaxLines: 3,
        isDense: false,
        labelStyle: const TextStyle(color: encreDouce, fontSize: 15),
        floatingLabelStyle: const TextStyle(
          color: couleurPrincipale,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: TextStyle(color: encreDouce.withValues(alpha: 0.75)),
        prefixIconColor: encreDouce,
        suffixIconColor: encreDouce,
        border: bord,
        enabledBorder: bord,
        focusedBorder: OutlineInputBorder(
          borderRadius: rayonChamp,
          borderSide: const BorderSide(color: couleurPrincipale, width: 1.8),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: rayonChamp,
          borderSide: const BorderSide(color: danger, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: rayonChamp,
          borderSide: const BorderSide(color: danger),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: rayonChamp,
          borderSide: const BorderSide(color: Color(0xFFE5E4DC)),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: const RoundedRectangleBorder(borderRadius: rayonBouton),
          textStyle: const TextStyle(
            fontFamily: 'Lato',
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: const RoundedRectangleBorder(borderRadius: rayonBouton),
          side: const BorderSide(color: Color(0xFFC9CEC4)),
          foregroundColor: encre,
          textStyle: const TextStyle(
            fontFamily: 'Lato',
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: couleurPrincipale,
          textStyle: const TextStyle(
            fontFamily: 'Lato',
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: rayonCarte,
          side: const BorderSide(color: bordure),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: bordure,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: encreDouce,
        textColor: encre,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        titleTextStyle: TextStyle(
          fontFamily: 'Lato',
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: encre,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: 'Lato',
          fontSize: 13.5,
          height: 1.35,
          color: encreDouce,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accentCarburant,
        foregroundColor: encre,
        elevation: 2,
        highlightElevation: 4,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        extendedTextStyle: const TextStyle(
          fontFamily: 'Lato',
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFFF1EFE7),
        selectedColor: const Color(0xFFD8EBE4),
        side: BorderSide.none,
        labelStyle: const TextStyle(
          fontFamily: 'Lato',
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: encre,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(22)),
        ),
        titleTextStyle: TextStyle(
          fontFamily: 'Lato',
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: encre,
        ),
        contentTextStyle: TextStyle(
          fontFamily: 'Lato',
          fontSize: 15,
          height: 1.4,
          color: encreDouce,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: Color(0xFFC6CBC2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: encre,
        contentTextStyle: const TextStyle(
          fontFamily: 'Lato',
          fontSize: 14.5,
          color: Colors.white,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : const Color(0xFF8F9791),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? couleurPrincipale
              : const Color(0xFFD9DCD5),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: couleurPrincipale,
      ),
    );
  }

  static TextTheme _construireTypographie() {
    const texte = TextStyle(fontFamily: 'Lato', color: encre, height: 1.35);
    return TextTheme(
      displaySmall: texte.copyWith(
        fontSize: 34,
        fontWeight: FontWeight.w900,
        height: 1.12,
        letterSpacing: -0.5,
      ),
      headlineMedium: texte.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w900,
        height: 1.15,
        letterSpacing: -0.3,
      ),
      headlineSmall: texte.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.2,
        letterSpacing: -0.2,
      ),
      titleLarge: texte.copyWith(
        fontSize: 21,
        fontWeight: FontWeight.w700,
        height: 1.25,
      ),
      titleMedium: texte.copyWith(
        fontSize: 16.5,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ),
      titleSmall: texte.copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ),
      bodyLarge: texte.copyWith(fontSize: 16, height: 1.45),
      bodyMedium: texte.copyWith(fontSize: 14.5, height: 1.4),
      bodySmall: texte.copyWith(fontSize: 13, height: 1.35, color: encreDouce),
      labelLarge: texte.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
      labelMedium: texte.copyWith(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
      ),
      labelSmall: texte.copyWith(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
      ),
    );
  }
}
