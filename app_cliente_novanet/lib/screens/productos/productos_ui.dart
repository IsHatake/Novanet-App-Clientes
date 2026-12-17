import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../utils/colornotifire.dart';
import 'productos_icons.dart';

/// Colors of the Novanet · Productos design, light and dark.
class PColors {
  static const orange = Color(0xFFFAA71B);
  static const ink = Color(0xFF1C1C1C);
  final ColorNotifire n;
  PColors(this.n);
  factory PColors.of(BuildContext context) =>
      PColors(context.watch<ColorNotifire>());

  bool get dark => n.isDark;
  Color get background => n.getprimerycolor as Color; // #161616 / #F5F4F2
  Color get surface => n.getbackcolor as Color; // #222222 / #FFFFFF
  Color get tile => n.getpurplcolor as Color; // #2C2C2C / #EDECEA
  Color get border => n.borderColor; // #383838 / #E3E0DB
  Color get text => n.getdarkscolor as Color; // #F5F5F5 / #1C1C1C
  Color get muted => n.getdarkgreycolor as Color; // #BDBBB7 / #66635F
  Color get accent => n.getbluecolor as Color; // #FAA71B / #A65F00
  Color get error => dark ? const Color(0xFFFFB4AB) : const Color(0xFF9F2820);
}

TextStyle pText(Color color,
        {double size = 14, FontWeight weight = FontWeight.w400, double? height}) =>
    GoogleFonts.inter(
        fontSize: size, fontWeight: weight, color: color, height: height);

TextStyle pTitle(Color color) => GoogleFonts.manrope(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.8,
    height: 1.25,
    color: color);

String pDate(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '');
  return date == null ? 'Fecha no disponible' : DateFormat('dd/MM/yyyy').format(date);
}

String pCount(int n) => n == 1 ? '1 producto' : '$n productos';

/// Page frame: status bar colors, top navigation and scrolling content.
class PScaffold extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final VoidCallback? onBag;
  final int bagCount;
  final EdgeInsets padding;
  const PScaffold({
    Key? key,
    required this.title,
    required this.children,
    this.onBag,
    this.bagCount = 0,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 28),
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: c.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: c.background,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 20, 20),
              child: Row(children: [
                IconButton(
                  tooltip: 'Regresar',
                  onPressed: () => Navigator.maybePop(context),
                  icon: ProductIcon(PIcons.arrowLeft, size: 22, color: c.text),
                ),
                const SizedBox(width: 2),
                Expanded(
                    child: Text(title,
                        style: pText(c.text,
                            size: 17, weight: FontWeight.w700, height: 25 / 17))),
                if (onBag != null) PBagButton(onTap: onBag!, count: bagCount),
              ]),
            ),
            Expanded(
              child: GestureDetector(
                onTap: () => FocusScope.of(context).unfocus(),
                behavior: HitTestBehavior.translucent,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView(padding: padding, children: children),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Square button with the shopping bag, plus a badge with the cart size.
class PBagButton extends StatelessWidget {
  final VoidCallback onTap;
  final int count;
  const PBagButton({Key? key, required this.onTap, this.count = 0})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    return Semantics(
      button: true,
      label: count > 0 ? 'Mis solicitudes, ${pCount(count)} en el carrito' : 'Mis solicitudes',
      child: SizedBox(
        width: 44,
        height: 44,
        child: Stack(clipBehavior: Clip.none, children: [
          Material(
            color: c.tile,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Center(
                  child: ProductIcon(PIcons.bag, size: 22, color: c.text)),
            ),
          ),
          if (count > 0)
            Positioned(
              right: -4,
              top: -4,
              child: IgnorePointer(
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18),
                  height: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: PColors.orange,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: c.background, width: 2)),
                  child: Text('$count',
                      style: pText(PColors.ink,
                          size: 10, weight: FontWeight.w700, height: 1)),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Big title and description at the top of every screen.
class PIntro extends StatelessWidget {
  final String title;
  final String description;
  const PIntro(this.title, this.description, {Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: pTitle(c.text)),
      const SizedBox(height: 6),
      Text(description, style: pText(c.muted, size: 13, height: 19 / 13)),
    ]);
  }
}

/// Rounded surface used for cards.
class PCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  const PCard(
      {Key? key,
      required this.child,
      this.padding = const EdgeInsets.all(18),
      this.radius = 20})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
          color: c.surface, borderRadius: BorderRadius.circular(radius)),
      child: child,
    );
  }
}

/// Icon on a rounded tile (44 for headers, 52×56 for products).
class PTile extends StatelessWidget {
  final String icon;
  final Color color;
  final double width;
  final double height;
  final double iconSize;
  const PTile(this.icon,
      {Key? key,
      required this.color,
      this.width = 52,
      this.height = 56,
      this.iconSize = 26})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: c.tile, borderRadius: BorderRadius.circular(14)),
      child: ProductIcon(icon, size: iconSize, color: color),
    );
  }
}

/// A product line: tile, name, subtitle and one trailing action.
class PProductRow extends StatelessWidget {
  final String icon;
  final String name;
  final String subtitle;
  final String actionIcon;
  final String actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onTap;
  final bool divider;

  /// Smaller version used inside the service carousel cards.
  final bool compact;
  const PProductRow({
    Key? key,
    required this.icon,
    required this.name,
    required this.subtitle,
    required this.actionIcon,
    required this.actionLabel,
    this.onAction,
    this.onTap,
    this.divider = true,
    this.compact = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: compact ? 12 : 16),
        decoration: BoxDecoration(
            border: divider
                ? Border(bottom: BorderSide(color: c.border, width: 1))
                : null),
        child: Row(children: [
          compact
              ? PTile(icon, color: c.muted, width: 36, height: 44, iconSize: 22)
              : PTile(icon, color: c.muted),
          SizedBox(width: compact ? 8 : 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  style: compact
                      ? pText(c.text,
                          size: 12, weight: FontWeight.w600, height: 17 / 12)
                      : pText(c.text,
                          size: 14, weight: FontWeight.w600, height: 20 / 14)),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(subtitle,
                    style: compact
                        ? pText(c.muted, size: 10, height: 15 / 10)
                        : pText(c.muted, size: 12, height: 17 / 12)),
              ],
            ]),
          ),
          SizedBox(width: compact ? 0 : 4),
          SizedBox(
            width: compact ? 36 : 44,
            height: 44,
            child: IconButton(
              tooltip: actionLabel,
              onPressed: onAction,
              icon: ProductIcon(actionIcon, size: 20, color: c.accent),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Orange button with icon and label.
class PPrimaryButton extends StatelessWidget {
  final String icon;
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  const PPrimaryButton(
      {Key? key,
      required this.icon,
      required this.label,
      this.onTap,
      this.loading = false})
      : super(key: key);

  @override
  Widget build(BuildContext context) => Material(
        color: onTap == null && !loading
            ? PColors.orange.withOpacity(0.45)
            : PColors.orange,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: loading ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (loading)
                const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.2, color: PColors.ink))
              else
                ProductIcon(icon, size: 20, color: PColors.ink),
              const SizedBox(width: 12),
              Flexible(
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: pText(PColors.ink, size: 14, weight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      );
}

/// Small centered text link in the accent color.
class PTextLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const PTextLink(this.label, {Key? key, required this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    return Center(
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
            foregroundColor: c.accent, padding: const EdgeInsets.all(10)),
        child: Text(label,
            style: pText(c.accent, size: 13, weight: FontWeight.w600)),
      ),
    );
  }
}

/// Message shown when a list is empty or failed to load.
class PEmpty extends StatelessWidget {
  final String icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const PEmpty(
      {Key? key,
      required this.icon,
      required this.title,
      required this.message,
      this.actionLabel,
      this.onAction})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    return PCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ProductIcon(icon, size: 24, color: c.accent),
        const SizedBox(height: 10),
        Text(title,
            style: pText(c.text, size: 16, weight: FontWeight.w700, height: 23 / 16)),
        const SizedBox(height: 6),
        Text(message, style: pText(c.muted, size: 13, height: 19 / 13)),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                  foregroundColor: c.accent,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 40)),
              child: Text(actionLabel!,
                  style: pText(c.accent, size: 13, weight: FontWeight.w600)),
            ),
          ),
        ],
      ]),
    );
  }
}

class PLoading extends StatelessWidget {
  const PLoading({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
            child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                    strokeWidth: 2.5, color: PColors.of(context).accent))),
      );
}

/// Shows the product photo (NombreArchivo) in a dialog.
void showProductImage(BuildContext context, String? url, String name) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final c = PColors.of(dialogContext);
      final size = MediaQuery.of(dialogContext).size;
      final src = (url ?? '').trim();
      Widget placeholder(String text) => Container(
            height: 220,
            alignment: Alignment.center,
            color: c.tile,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ProductIcon(PIcons.image, size: 32, color: c.muted),
              const SizedBox(height: 8),
              Text(text, style: pText(c.muted, size: 12)),
            ]),
          );
      return Dialog(
        backgroundColor: c.surface,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 10, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                  child: Text(name,
                      style: pText(c.text, size: 16, weight: FontWeight.w700))),
              IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.pop(dialogContext),
                icon: ProductIcon(PIcons.close, size: 18, color: c.muted),
              ),
            ]),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: size.height * 0.55),
                  child: src.isEmpty
                      ? placeholder('Imagen no disponible')
                      : Image.network(
                          src,
                          fit: BoxFit.contain,
                          loadingBuilder: (context, child, progress) =>
                              progress == null
                                  ? child
                                  : SizedBox(
                                      height: 220,
                                      child: Center(
                                          child: CircularProgressIndicator(
                                              color: c.accent))),
                          errorBuilder: (context, error, stack) =>
                              placeholder('No pudimos cargar la imagen'),
                        ),
                ),
              ),
            ),
          ]),
        ),
      );
    },
  );
}

/// Short confirmation at the bottom of the screen.
void showProductMessage(BuildContext context, String message,
    {bool error = false}) {
  final c = PColors(context.read<ColorNotifire>());
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.dark ? const Color(0xFF2C2C2C) : PColors.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      content: Text(message,
          style: pText(error ? const Color(0xFFFFB4AB) : Colors.white,
              size: 13, weight: FontWeight.w500)),
      duration: const Duration(seconds: 2),
    ));
}
