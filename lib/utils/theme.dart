import 'package:material_ui/material_ui.dart';

/// Thème Material 3 de l'application.
class AppTheme {
  AppTheme._();

  static const Color couleurPrincipale = Color(0xFF0F766E);
  static const Color couleurFond = Color(0xFFF4F7F6);

  static ThemeData get clair {
    final scheme = ColorScheme.fromSeed(seedColor: couleurPrincipale);
    final bord = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFCFD8DC)),
    );
    const rayon = BorderRadius.all(Radius.circular(12));

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: couleurFond,
      appBarTheme: AppBarThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        centerTitle: true,
        elevation: 0,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: Colors.white,
        errorMaxLines: 3,
        border: bord,
        enabledBorder: bord,
        focusedBorder: OutlineInputBorder(
          borderRadius: rayon,
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: rayon,
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: rayon,
          borderSide: BorderSide(color: scheme.error),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: const RoundedRectangleBorder(borderRadius: rayon),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE3EAE8)),
        ),
      ),
    );
  }
}
