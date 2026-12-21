import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../utils/colornotifire.dart';

/// Uses the same palette, bundled fonts, backgrounds and rounded panels as
/// Novanet's existing screens, including its saved light/dark preference.
class TuyaPage extends StatelessWidget {
  const TuyaPage(
      {Key? key,
      required this.children,
      this.panel = true,
      this.lazy = false,
      this.title = 'Hogar inteligente'})
      : super(key: key);

  final List<Widget> children;
  final bool panel;
  final bool lazy;
  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.watch<ColorNotifire>();
    final Color accent = colors.getorangeprimerycolor;
    final Color foreground = colors.getdarkscolor;
    final Color background = colors.getprimerycolor;
    final pageBackground =
        !panel && !colors.isDark ? const Color(0xFFF5F6F8) : background;
    final rounded =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    );
    final theme = ThemeData(
      useMaterial3: false,
      brightness: colors.isDark ? Brightness.dark : Brightness.light,
      fontFamily: 'Gilroy Medium',
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: colors.isDark ? Brightness.dark : Brightness.light,
      ).copyWith(
          primary: accent,
          onPrimary: Colors.black,
          surface: !panel
              ? (colors.isDark ? const Color(0xFF242A34) : Colors.white)
              : background,
          onSurface: foreground),
      scaffoldBackgroundColor: pageBackground,
      textTheme: Theme.of(context).textTheme.apply(
            fontFamily: 'Gilroy Medium',
            bodyColor: foreground,
            displayColor: foreground,
          ),
      appBarTheme: AppBarTheme(
        backgroundColor: pageBackground,
        foregroundColor: foreground,
        elevation: 0,
        titleTextStyle: TextStyle(
            color: foreground, fontFamily: 'Gilroy Heavy', fontSize: 20),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.gettabwhitecolor,
        border: border,
        enabledBorder: border,
        disabledBorder: border,
        focusedBorder:
            border.copyWith(borderSide: BorderSide(color: accent, width: 1.5)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        labelStyle: TextStyle(color: foreground.withOpacity(0.8)),
        helperStyle:
            TextStyle(color: foreground.withOpacity(0.7), fontSize: 12),
        helperMaxLines: 2,
        errorMaxLines: 2,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: Colors.black,
        elevation: 0,
        minimumSize: const Size.fromHeight(52),
        shape: rounded,
        textStyle: const TextStyle(fontFamily: 'Gilroy Heavy', fontSize: 16),
      )),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
        foregroundColor: foreground,
        side: BorderSide(color: accent),
        shape: rounded,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      )),
      textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
        foregroundColor: colors.isDark ? accent : const Color(0xFF9B6100),
        textStyle: const TextStyle(fontFamily: 'Gilroy Heavy', fontSize: 14),
      )),
    );
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Stack(children: [
          if (panel)
            Positioned.fill(
                child: Image.asset(
              colors.isDark ? 'images/bg-dark.png' : 'images/bg.png',
              fit: BoxFit.cover,
            )),
          SafeArea(
            child: lazy
                ? Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 548),
                        child: ListView.builder(
                          padding: const EdgeInsets.all(24),
                          cacheExtent: 100,
                          addAutomaticKeepAlives: false,
                          itemCount: children.length,
                          itemBuilder: (_, index) => children[index],
                        )))
                : SingleChildScrollView(
                    padding: EdgeInsets.all(panel ? 20 : 24),
                    child: Center(
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 500),
                        width: double.infinity,
                        padding: EdgeInsets.all(panel ? 24 : 0),
                        decoration: panel
                            ? BoxDecoration(
                                color: background.withOpacity(0.95),
                                borderRadius: BorderRadius.circular(32),
                                boxShadow: [
                                  BoxShadow(
                                      color: Colors.black.withOpacity(0.12),
                                      blurRadius: 30,
                                      offset: const Offset(0, 15))
                                ],
                              )
                            : null,
                        child: Material(
                          type: MaterialType.transparency,
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: children),
                        ),
                      ),
                    ),
                  ),
          ),
        ]),
      ),
    );
  }
}
