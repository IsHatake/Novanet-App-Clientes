import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../utils/colornotifire.dart';
import 'deposito_icons.dart';

/// Text color on the orange buttons, the same in both themes.
const Color depositInk = Color(0xFF1C1C1C);

/// Error color of the Novanet design, light and dark.
Color depositError(ColorNotifire colors) =>
    colors.isDark ? const Color(0xFFFFB4AB) : const Color(0xFF9F2820);

TextStyle depositText(ColorNotifire colors,
        {double size = 14,
        FontWeight weight = FontWeight.w400,
        Color? color,
        double height = 1.45}) =>
    GoogleFonts.inter(
        fontSize: size,
        height: height,
        fontWeight: weight,
        color: color ?? colors.textColor);

TextStyle depositTitle(ColorNotifire colors,
        {double size = 27, double letterSpacing = 0}) =>
    GoogleFonts.manrope(
        fontSize: size,
        height: 1.25,
        fontWeight: FontWeight.w800,
        letterSpacing: letterSpacing,
        color: colors.textColor);

/// Top bar of the deposit screens: back arrow and title.
class DepositNavBar extends StatelessWidget {
  final ColorNotifire colors;
  final String title;
  final bool canGoBack;
  const DepositNavBar(
      {Key? key,
      required this.colors,
      required this.title,
      this.canGoBack = true})
      : super(key: key);
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 20, 4),
      child: Row(children: [
        if (canGoBack)
          IconButton(
              tooltip: 'Regresar',
              onPressed: () => Navigator.maybePop(context),
              icon: DepositIcon(DIcons.arrowLeft,
                  size: 22, color: colors.textColor))
        else
          const SizedBox(width: 48, height: 48),
        const SizedBox(width: 2),
        Expanded(
            child: Text(title,
                style: depositText(colors,
                    size: 17, weight: FontWeight.w700, height: 25 / 17))),
      ]));
}

class DepositPanel extends StatelessWidget {
  final ColorNotifire colors;
  final Widget child;
  final double radius;
  final bool bordered;
  final EdgeInsetsGeometry padding;
  const DepositPanel(
      {Key? key,
      required this.colors,
      required this.child,
      this.radius = 20,
      this.bordered = true,
      this.padding = const EdgeInsets.all(24)})
      : super(key: key);
  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
          color: colors.surfaceColor,
          border: bordered ? Border.all(color: colors.borderColor) : null,
          borderRadius: BorderRadius.circular(radius)),
      child: child);
}

/// Orange 48 px button of the design.
class DepositButton extends StatelessWidget {
  final ColorNotifire colors;
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  const DepositButton(
      {Key? key,
      required this.colors,
      required this.label,
      this.onPressed,
      this.busy = false})
      : super(key: key);
  @override
  Widget build(BuildContext context) {
    final text = Text(label,
        textAlign: TextAlign.center,
        style: depositText(colors,
            weight: FontWeight.w600, color: depositInk, height: 1.2));
    return FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
            backgroundColor: colors.accentColor,
            foregroundColor: depositInk,
            disabledBackgroundColor: colors.accentColor.withOpacity(0.55),
            disabledForegroundColor: depositInk,
            elevation: 0,
            minimumSize: const Size.fromHeight(48),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14))),
        child: busy
            ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: depositInk)),
                const SizedBox(width: 10),
                Flexible(child: text)
              ])
            : text);
  }
}

/// Centered text button in the accent color ("Ingresar otro monto").
class DepositLink extends StatelessWidget {
  final ColorNotifire colors;
  final String label;
  final VoidCallback? onPressed;
  final double size;
  final FontWeight weight;
  final bool alignLeft;
  const DepositLink(
      {Key? key,
      required this.colors,
      required this.label,
      required this.onPressed,
      this.size = 14,
      this.weight = FontWeight.w600,
      this.alignLeft = false})
      : super(key: key);
  @override
  Widget build(BuildContext context) => TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
          foregroundColor: colors.linkColor,
          alignment: alignLeft ? Alignment.centerLeft : Alignment.center,
          padding: alignLeft
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: 12),
          minimumSize: Size(0, alignLeft ? 32 : 48),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      child: Text(label,
          textAlign: alignLeft ? TextAlign.left : TextAlign.center,
          style: depositText(colors,
              size: size, weight: weight, color: colors.linkColor)));
}

class DepositAmountOption {
  final double value;
  final String source;
  const DepositAmountOption(this.value, this.source);
}

/// Dialog "Confirma el monto." with the amounts read from the receipt.
class DepositAmountDialog extends StatefulWidget {
  final ColorNotifire colors;
  final List<DepositAmountOption> options;
  final String detectedText;
  final String Function(double) format;
  final VoidCallback onManual;
  const DepositAmountDialog(
      {Key? key,
      required this.colors,
      required this.options,
      required this.detectedText,
      required this.format,
      required this.onManual})
      : super(key: key);
  @override
  State<DepositAmountDialog> createState() => _DepositAmountDialogState();
}

class _DepositAmountDialogState extends State<DepositAmountDialog> {
  int _selected = 0;
  bool _showText = false;

  Widget _option(ColorNotifire c, int i) {
    final option = widget.options[i];
    final selected = _selected == i;
    return Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Semantics(
            selected: selected,
            button: true,
            child: Material(
                color: c.backgroundColor,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                        color: selected ? c.accentColor : c.borderColor)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    onTap: () => setState(() => _selected = i),
                    child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(children: [
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text('L ${widget.format(option.value)}',
                                    style: depositText(c,
                                        size: 20,
                                        weight: FontWeight.w700,
                                        height: 29 / 20)),
                                const SizedBox(height: 5),
                                Text('Texto detectado: ${option.source}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: depositText(c,
                                        size: 11,
                                        height: 16 / 11,
                                        color: c.secondaryTextColor)),
                              ])),
                          const SizedBox(width: 10),
                          DepositIcon(
                              selected ? DIcons.circleCheck : DIcons.circle,
                              size: 20,
                              color: selected
                                  ? c.linkColor
                                  : c.secondaryTextColor),
                        ]))))));
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: widget.colors,
      builder: (context, _) {
        final c = widget.colors;
        return Dialog(
            backgroundColor: c.surfaceColor,
            surfaceTintColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(20),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: c.borderColor)),
            child: ConstrainedBox(
                constraints: BoxConstraints(
                    maxWidth: 500,
                    maxHeight: MediaQuery.of(context).size.height * 0.88),
                child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(children: [
                            DepositIcon(DIcons.scanText,
                                size: 28, color: c.linkColor),
                            const Spacer(),
                            SizedBox(
                                width: 36,
                                height: 36,
                                child: IconButton(
                                    tooltip: 'Cerrar',
                                    padding: EdgeInsets.zero,
                                    onPressed: () => Navigator.pop(context),
                                    icon: DepositIcon(DIcons.x,
                                        size: 20,
                                        color: c.secondaryTextColor))),
                          ]),
                          const SizedBox(height: 20),
                          Text('Confirma el monto.',
                              style: depositTitle(c, size: 25)),
                          const SizedBox(height: 20),
                          Text(
                              'Encontramos varios valores. Elige el que corresponde al depósito.',
                              style: depositText(c,
                                  size: 13,
                                  height: 19 / 13,
                                  color: c.secondaryTextColor)),
                          const SizedBox(height: 20),
                          for (var i = 0; i < widget.options.length; i++)
                            _option(c, i),
                          DepositButton(
                              colors: c,
                              label:
                                  'Usar L ${widget.format(widget.options[_selected].value)}',
                              onPressed: () => Navigator.pop(
                                  context, widget.options[_selected])),
                          const SizedBox(height: 20),
                          DepositLink(
                              colors: c,
                              label: 'Ingresar otro monto',
                              onPressed: widget.onManual),
                          const SizedBox(height: 12),
                          DepositLink(
                              colors: c,
                              alignLeft: true,
                              size: 12,
                              weight: FontWeight.w400,
                              label: _showText
                                  ? 'Ocultar texto detectado'
                                  : 'Ver todo el texto detectado',
                              onPressed: () =>
                                  setState(() => _showText = !_showText)),
                          if (_showText)
                            Container(
                                margin: const EdgeInsets.only(top: 8),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                    color: c.backgroundColor,
                                    borderRadius: BorderRadius.circular(14),
                                    border:
                                        Border.all(color: c.borderColor)),
                                child: SelectableText(widget.detectedText,
                                    style: depositText(c,
                                        size: 12,
                                        color: c.secondaryTextColor))),
                        ]))));
      });
}

/// Screen "Comprobante enviado".
class DepositSuccess extends StatelessWidget {
  final ColorNotifire colors;
  final String amount, filename;
  final VoidCallback onReturn;
  const DepositSuccess(
      {Key? key,
      required this.colors,
      required this.amount,
      required this.filename,
      required this.onReturn})
      : super(key: key);
  @override
  Widget build(BuildContext context) => LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 540),
                      child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                    width: 80,
                                    height: 80,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                        color: colors.getpurplcolor as Color,
                                        borderRadius:
                                            BorderRadius.circular(28)),
                                    child: DepositIcon(DIcons.check,
                                        size: 36, color: colors.linkColor)),
                                const SizedBox(height: 22),
                                Semantics(
                                    header: true,
                                    liveRegion: true,
                                    child: Text('Comprobante enviado',
                                        textAlign: TextAlign.center,
                                        style: depositTitle(colors))),
                                const SizedBox(height: 22),
                                Text(
                                    'Tu depósito se registró correctamente. Esto no confirma todavía la aplicación del pago.',
                                    textAlign: TextAlign.center,
                                    style: depositText(colors,
                                        height: 20 / 14,
                                        color: colors.secondaryTextColor)),
                                const SizedBox(height: 22),
                                DepositPanel(
                                    colors: colors,
                                    radius: 18,
                                    bordered: false,
                                    padding: const EdgeInsets.all(20),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text('Monto registrado',
                                              style: depositText(colors,
                                                  size: 12,
                                                  height: 17 / 12,
                                                  color: colors
                                                      .secondaryTextColor)),
                                          const SizedBox(height: 12),
                                          Text('L $amount',
                                              style: depositText(colors,
                                                  size: 28,
                                                  weight: FontWeight.w700,
                                                  height: 41 / 28)),
                                          if (filename.isNotEmpty) ...[
                                            const SizedBox(height: 12),
                                            Text(filename,
                                                maxLines: 2,
                                                overflow:
                                                    TextOverflow.ellipsis,
                                                style: depositText(colors,
                                                    size: 12,
                                                    height: 17 / 12,
                                                    color: colors
                                                        .secondaryTextColor)),
                                          ],
                                        ])),
                                const SizedBox(height: 22),
                                SizedBox(
                                    width: double.infinity,
                                    child: DepositButton(
                                        colors: colors,
                                        label: 'Volver a pagos',
                                        onPressed: onReturn)),
                              ])))))));
}
