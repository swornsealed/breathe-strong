import 'package:material_ui/material_ui.dart';

/// Whether the app is on its light page. The program says which when it
/// loads and whenever the choice changes; the native screens follow.
final bsLight = ValueNotifier<bool>(false);

/// The Breathe Strong look (the screen pack, December 2026): a pale page
/// with white cards by day, a near-black page with dark cards by night, the
/// phone's own type and one blue for everything that can be tapped.
class BS {
  static bool get light => bsLight.value;
  static Color _c(int day, int night) => Color(light ? day : night);

  static Color get bg => _c(0xFFF1F3F8, 0xFF0F1115);
  static Color get card => _c(0xFFFFFFFF, 0xFF1C1F26);
  static Color get card2 => _c(0xFFE9EDF4, 0xFF262A33);
  static Color get deep => _c(0xFFF7F8FB, 0xFF14171C);
  static Color get ink => _c(0xFF171A21, 0xFFF2F3F5);
  static Color get mut => _c(0xFF5C6675, 0xFFB0B6C1);
  static Color get dim => _c(0xFF5C6675, 0xFFA3AAB6);

  /// Filled buttons.
  static Color get acc => _c(0xFF1A56B0, 0xFF3D7FE6);

  /// Text and icons in the accent colour.
  static Color get acct => _c(0xFF1A56B0, 0xFF8FBBFF);

  /// The pale blue behind an icon tile or a quiet button.
  static Color get tint => _c(0xFFE3ECFA, 0xFF1F2E45);

  /// The logo's blue disc, the same on the light page and the dark one.
  static const logo = Color(0xFF1A56B0);
  static Color get amb => _c(0xFFA8571F, 0xFFD98A55);
  static Color get air => _c(0xFF3E6FB5, 0xFF7E9CC4);
  static Color get line => _c(0xFFE4E7EE, 0xFF2C313B);
  static Color get edge => _c(0xFFC5CBD6, 0xFF434A57);

  /// The recording screen is dim at any hour: a phone by the bed at night.
  static const night = Color(0xFF0B0F1C);

  /// The colour of sleep data: the chart lines and the calendar shading.
  static Color get data => air;

  /// For the few worst events of a night, always shown with words as well.
  static Color get worst => _c(0xFFD92D2D, 0xFFFF3B3B);

  /// Kept for the few large numbers that still use it.
  static const condensed = 'Barlow Condensed';

  /// A secondary filled button: pale, so the solid blue stays for the one
  /// main action on a screen.
  static ButtonStyle get quiet => FilledButton.styleFrom(
    backgroundColor: tint,
    foregroundColor: acct,
    minimumSize: const Size.fromHeight(50),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
  );

  static TextStyle get _heading => TextStyle(
    fontWeight: FontWeight.w700,
    color: ink,
    height: 1.1,
    letterSpacing: -0.3,
  );

  static ThemeData theme() {
    final scheme = ColorScheme(
      brightness: light ? Brightness.light : Brightness.dark,
      primary: acc,
      onPrimary: Colors.white,
      secondary: air,
      onSecondary: bg,
      secondaryContainer: card2,
      onSecondaryContainer: ink,
      tertiary: amb,
      onTertiary: bg,
      error: light ? const Color(0xFFC62828) : const Color(0xFFFF8A80),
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
      scaffoldBackgroundColor: bg,
    );
    final text = base.textTheme
        .apply(bodyColor: ink, displayColor: ink)
        .copyWith(
          displayLarge: _heading.copyWith(fontSize: 60, height: 1),
          headlineMedium: _heading.copyWith(fontSize: 28),
          headlineSmall: _heading.copyWith(fontSize: 26),
          titleLarge: _heading.copyWith(fontSize: 22),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            color: ink,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(
            color: ink,
            fontSize: 18,
          ),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            color: ink,
            fontSize: 18,
          ),
          bodySmall: base.textTheme.bodySmall?.copyWith(
            color: mut,
            fontSize: 18,
          ),
          labelLarge: base.textTheme.labelLarge?.copyWith(fontSize: 18),
          labelMedium: base.textTheme.labelMedium?.copyWith(fontSize: 18),
          labelSmall: base.textTheme.labelSmall?.copyWith(fontSize: 14),
        );
    final button = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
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
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: acc,
          foregroundColor: Colors.white,
          disabledBackgroundColor: card2,
          disabledForegroundColor: dim,
          minimumSize: const Size.fromHeight(56),
          shape: button,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size.fromHeight(52),
          side: BorderSide(color: edge),
          shape: button,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: acct,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
      ),
      iconTheme: IconThemeData(color: ink),
      listTileTheme: ListTileThemeData(iconColor: ink, textColor: ink),
      dividerTheme: DividerThemeData(color: line),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.transparent,
        selectedColor: tint,
        side: BorderSide(color: edge),
        shape: const StadiumBorder(),
        labelStyle: TextStyle(
          color: ink,
          fontSize: 18,
          fontWeight: FontWeight.w500,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: acc),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titleTextStyle: _heading.copyWith(fontSize: 22),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: light ? const Color(0xFF171A21) : card2,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 18),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// The top of an inner screen: a round back button and a large bold title,
/// the same as the program's own inner screens.
class BsHeader extends StatelessWidget implements PreferredSizeWidget {
  const BsHeader(this.title, {super.key, this.actions = const []});
  final String title;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            if (canPop) ...[
              Semantics(
                button: true,
                label: 'Back',
                child: Material(
                  color: BS.card,
                  shape: const CircleBorder(),
                  elevation: 1,
                  shadowColor: Colors.black26,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.of(context).maybePop(),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Icon(Icons.chevron_left, color: BS.acct, size: 30),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: BS.ink,
                  ),
                ),
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }
}

/// The pale blue square behind a row's icon.
class BsTile extends StatelessWidget {
  const BsTile(this.icon, {super.key, this.round = false, this.size = 42});
  final IconData icon;
  final bool round;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: BS.tint,
      shape: round ? BoxShape.circle : BoxShape.rectangle,
      borderRadius: round ? null : BorderRadius.circular(12),
    ),
    child: Icon(icon, color: BS.acct, size: size * 0.55),
  );
}

/// A white card with the pack's rounded corners.
class BsCard extends StatelessWidget {
  const BsCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: 6),
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? BS.card,
      borderRadius: BorderRadius.circular(22),
    ),
    child: child,
  );
}

/// A section heading: bold, in ordinary sentence case.
class BsLabel extends StatelessWidget {
  const BsLabel(this.text, {super.key, this.trailing});
  final String text;

  /// A word or two on the right, such as "3 clips".
  final String? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 2, right: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              text,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: BS.ink,
              ),
            ),
          ),
        ),
        if (trailing != null)
          Text(trailing!, style: TextStyle(fontSize: 17, color: BS.mut)),
      ],
    ),
  );
}

/// A button label or screen title. It was once set in capitals; the screen
/// pack uses ordinary sentence case.
class BsCaps extends StatelessWidget {
  const BsCaps(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text(text, style: style);
}
