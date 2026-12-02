import 'package:material_ui/material_ui.dart';

/// The Breathe Strong look, taken from the program's own stylesheet: iron
/// background, steel cards, chalk text, plate-orange actions, air-green
/// for progress and sleep data, set in Barlow and Barlow Condensed.
class BS {
  static const bg = Color(0xFF17181B);
  static const card = Color(0xFF24272C);
  static const card2 = Color(0xFF2B2E33);
  static const deep = Color(0xFF0F1012);
  static const ink = Color(0xFFF2F0EC);
  static const mut = Color(0xFFB9B6B0);
  static const dim = Color(0xFF9A9791);
  static const acc = Color(0xFFFF5A1F);
  static const acct = Color(0xFFFF7A45);
  static const amb = Color(0xFFE8B04B);
  static const air = Color(0xFF7FB7A4);
  static const line = Color(0xFF3A3D43);
  static const edge = Color(0xFF4A4E55);

  /// The colour of sleep data: the chart lines and the calendar shading.
  /// Air green, the same as the snore score card on the program's Home.
  static const data = air;

  /// For the few worst events of a night. Redder than the action orange,
  /// and always shown with words as well.
  static const worst = Color(0xFFFF3B3B);

  static const condensed = 'Barlow Condensed';

  /// A secondary filled button: steel, so orange stays for the one main
  /// action on a screen.
  static final quiet = FilledButton.styleFrom(
    backgroundColor: card2,
    foregroundColor: ink,
    minimumSize: const Size.fromHeight(50),
    textStyle: const TextStyle(
        fontFamily: 'Barlow', fontWeight: FontWeight.w600, fontSize: 19),
  );

  static const _heading = TextStyle(
      fontFamily: condensed, fontWeight: FontWeight.w800, color: ink, height: 1.02);

  static ThemeData theme() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: acc,
      onPrimary: bg,
      secondary: air,
      onSecondary: bg,
      secondaryContainer: card2,
      onSecondaryContainer: ink,
      tertiary: amb,
      onTertiary: bg,
      error: Color(0xFFFF8A80),
      onError: bg,
      surface: bg,
      onSurface: ink,
      onSurfaceVariant: mut,
      surfaceContainerLowest: deep,
      surfaceContainerLow: card,
      surfaceContainer: card,
      surfaceContainerHigh: card,
      surfaceContainerHighest: card2,
      outline: edge,
      outlineVariant: line,
      inverseSurface: ink,
      onInverseSurface: bg,
    );
    final base = ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        fontFamily: 'Barlow',
        scaffoldBackgroundColor: bg);
    final text = base.textTheme
        .apply(bodyColor: ink, displayColor: ink)
        .copyWith(
          displayLarge: _heading.copyWith(fontSize: 96, height: 1),
          headlineMedium: _heading.copyWith(fontSize: 34),
          headlineSmall: _heading.copyWith(fontSize: 30),
          titleLarge: _heading.copyWith(fontSize: 26),
          titleMedium: base.textTheme.titleMedium
              ?.copyWith(color: ink, fontWeight: FontWeight.w600, fontSize: 20),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(color: ink, fontSize: 20),
          bodyMedium:
              base.textTheme.bodyMedium?.copyWith(color: ink, fontSize: 18.5),
          bodySmall:
              base.textTheme.bodySmall?.copyWith(color: mut, fontSize: 17),
          labelLarge: base.textTheme.labelLarge?.copyWith(fontSize: 17),
          labelMedium: base.textTheme.labelMedium?.copyWith(fontSize: 15),
          labelSmall: base.textTheme.labelSmall?.copyWith(fontSize: 14),
        );
    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: _heading.copyWith(fontSize: 26),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: acc,
          foregroundColor: bg,
          disabledBackgroundColor: card2,
          disabledForegroundColor: dim,
          minimumSize: const Size.fromHeight(54),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
              fontFamily: condensed, fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size.fromHeight(50),
          side: const BorderSide(color: edge),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
              fontFamily: 'Barlow', fontWeight: FontWeight.w600, fontSize: 19),
        ),
      ),
      textButtonTheme:
          TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: acct)),
      iconTheme: const IconThemeData(color: ink),
      listTileTheme: const ListTileThemeData(iconColor: ink, textColor: ink),
      dividerTheme: const DividerThemeData(color: line),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.transparent,
        selectedColor: const Color(0xFF24332F),
        side: const BorderSide(color: edge),
        shape: const StadiumBorder(),
        labelStyle: const TextStyle(
            color: ink, fontFamily: 'Barlow', fontSize: 18, fontWeight: FontWeight.w500),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: acc),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: _heading.copyWith(fontSize: 26),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: card2,
        contentTextStyle: TextStyle(color: ink, fontFamily: 'Barlow', fontSize: 18),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// The program's small section heading: capitals, letter-spaced, dim.
class BsLabel extends StatelessWidget {
  const BsLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Semantics(
          header: true,
          label: text,
          excludeSemantics: true,
          child: Text(
            text.toUpperCase(),
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: BS.dim),
          ),
        ),
      );
}

/// A button label or screen title in the program's capitals, read aloud as
/// the ordinary words.
class BsCaps extends StatelessWidget {
  const BsCaps(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), semanticsLabel: text, style: style);
}
