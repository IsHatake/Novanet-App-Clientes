import 'home_reference_icons.dart';
import 'dart:convert';
import 'package:provider/provider.dart';
import '../utils/colornotifire.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../widgets/focus_carousel.dart';

class HomeColors {
  static const orange = Color(0xFFFAA71B);
  static const ink = Color(0xFF1C1C1C);
  static const navy = Color(0xFF0D0D10);
  final bool dark;
  final ColorNotifire? _theme;
  const HomeColors(this.dark, [this._theme]);
  factory HomeColors.of(BuildContext context) {
    final theme = context.watch<ColorNotifire>();
    return HomeColors(theme.isDark, theme);
  }
  Color get background =>
      _theme?.backgroundColor ??
      (dark ? const Color(0xFF161616) : const Color(0xFFF5F4F2));
  Color get surface =>
      _theme?.surfaceColor ?? (dark ? const Color(0xFF222222) : Colors.white);
  Color get text => _theme?.textColor ?? (dark ? Colors.white : ink);
  Color get muted =>
      _theme?.secondaryTextColor ??
      (dark ? const Color(0xFFBDBBB7) : const Color(0xFF66635F));
  Color get border =>
      _theme?.borderColor ??
      (dark ? const Color(0xFF383838) : const Color(0xFFE3E0DB));
  Color get link =>
      _theme?.linkColor ?? (dark ? orange : const Color(0xFFA65F00));
  Color get icon => _theme?.iconColor ?? (dark ? Colors.white : ink);
  Color get success => dark ? const Color(0xFF9CDAB3) : const Color(0xFF20693D);
}

TextStyle homeText(HomeColors colors,
        {double size = 14,
        FontWeight weight = FontWeight.w400,
        Color? color}) =>
    GoogleFonts.inter(
        fontSize: size,
        height: 1.4,
        fontWeight: weight,
        color: color ?? colors.text);
TextStyle homeTitle(HomeColors colors, {double size = 23, Color? color}) =>
    GoogleFonts.manrope(
        fontSize: size,
        height: 1.2,
        fontWeight: FontWeight.w800,
        letterSpacing: -size * 0.025,
        color: color ?? colors.text);

double homeNumber(dynamic value) => value is num
    ? value.toDouble()
    : double.tryParse(value?.toString() ?? '') ?? 0;
DateTime? homeDate(dynamic value) =>
    value == null ? null : DateTime.tryParse(value.toString());
String homeDateLabel(dynamic value) {
  final date = homeDate(value);
  return date == null
      ? 'Fecha no disponible'
      : DateFormat('dd/MM/yyyy').format(date);
}

String homeMoney(dynamic amount, dynamic currency) => NumberFormat.currency(
        locale: 'en',
        symbol: currency?.toString() == '2' ? '\$' : 'L ',
        decimalDigits: 2)
    .format(homeNumber(amount));
String homeValue(dynamic value, {String fallback = 'No disponible'}) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty || text == 'null' ? fallback : text;
}

List<Map<String, dynamic>> homeList(dynamic value) {
  final decoded = value is String ? jsonDecode(value) : value;
  if (decoded is! List) return [];
  return decoded
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}

class HomePanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  const HomePanel(
      {Key? key,
      required this.child,
      this.padding = const EdgeInsets.all(16),
      this.radius = 18})
      : super(key: key);
  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    return Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
            color: c.surface,
            boxShadow: [
              BoxShadow(
                  color:
                      const Color(0xFF0A0A0F).withOpacity(c.dark ? 0.2 : 0.10),
                  blurRadius: 20,
                  offset: const Offset(0, 8))
            ],
            borderRadius: BorderRadius.circular(radius)),
        child: child);
  }
}

class HomeEmptyState extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback? onRetry;
  const HomeEmptyState(
      {Key? key, required this.title, required this.message, this.onRetry})
      : super(key: key);
  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    return HomePanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: homeText(c, weight: FontWeight.w600)),
      const SizedBox(height: 6),
      Text(message, style: homeText(c, size: 13, color: c.muted)),
      if (onRetry != null) ...[
        const SizedBox(height: 8),
        TextButton.icon(
            onPressed: onRetry,
            icon: const HomeIcon(Icons.refresh, size: 18),
            label: const Text('Reintentar'),
            style: TextButton.styleFrom(
                foregroundColor: c.text, textStyle: homeText(c)))
      ],
    ]));
  }
}

class HomeAction {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;
  const HomeAction(this.label, this.icon, this.onTap, {this.primary = false});
}

class HomeActionTray extends StatelessWidget {
  final List<HomeAction> actions;
  const HomeActionTray({Key? key, required this.actions}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    return LayoutBuilder(builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final count = box.maxWidth / actions.length >= 62 && scale <= 1.25
          ? actions.length
          : math.min(actions.length, box.maxWidth >= 300 ? 3 : 2);
      final width = (box.maxWidth - 4 * (count - 1)) / count;
      return Wrap(
          spacing: 4,
          runSpacing: 16,
          children: actions
              .map((a) => SizedBox(
                    width: width,
                    child: InkWell(
                        onTap: a.onTap,
                        borderRadius: BorderRadius.circular(20),
                        child: Column(children: [
                          Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                  color: a.primary ? null : c.surface,
                                  gradient: a.primary
                                      ? const LinearGradient(
                                          begin: Alignment.topRight,
                                          end: Alignment.bottomLeft,
                                          colors: [
                                              Color(0xFFFFC24A),
                                              Color(0xFFFF7A18)
                                            ])
                                      : null,
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: [
                                    BoxShadow(
                                        color: const Color(0xFF0A0A0F)
                                            .withOpacity(0.12),
                                        blurRadius: 16,
                                        offset: const Offset(0, 8))
                                  ]),
                              child: HomeIcon(a.icon,
                                  size: 26,
                                  color: a.primary ? Colors.white : c.icon)),
                          const SizedBox(height: 10),
                          SizedBox(
                              width: double.infinity,
                              height:
                                  MediaQuery.textScalerOf(context).scale(11) *
                                      1.4,
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(a.label,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: homeText(c,
                                          size: 11,
                                          weight: a.primary
                                              ? FontWeight.w700
                                              : FontWeight.w600)))),
                        ])),
                  ))
              .toList());
    });
  }
}

class HomePaymentSummary extends StatefulWidget {
  final List<Map<String, dynamic>> services;
  final VoidCallback? onPay;
  const HomePaymentSummary({Key? key, required this.services, this.onPay})
      : super(key: key);
  @override
  State<HomePaymentSummary> createState() => _HomePaymentSummaryState();
}

class _HomePaymentSummaryState extends State<HomePaymentSummary> {
  int _page = 0;
  double _drag = 0;
  @override
  void didUpdateWidget(covariant HomePaymentSummary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_page >= widget.services.length) _page = 0;
  }

  void _go(int page) {
    if (page >= 0 && page < widget.services.length) {
      setState(() => _page = page);
    }
  }

  String? _due(Map<String, dynamic> s) {
    final date = homeDate(s['fdFechaProximoPago']);
    if (date == null) return null;
    final now = DateTime.now();
    final days = DateTime(date.year, date.month, date.day)
        .difference(DateTime(now.year, now.month, now.day))
        .inDays;
    if (days < 0) return 'Fecha vencida';
    if (days == 0) return 'Vence hoy';
    return days == 1 ? 'Vence mañana' : 'Vence en $days días';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.services.isEmpty) {
      return const HomeEmptyState(
          title: 'Tu próxima cuota',
          message: 'No hay servicios registrados para consultar una cuota.');
    }
    final c = HomeColors.of(context);
    final s = widget.services[_page];
    final overdue = homeValue(s['fcCuotasEnAtraso'], fallback: '').isNotEmpty &&
        homeNumber(s['fitotal_debe']) != 0;
    final amount = homeMoney(
        overdue ? s['fitotal_debe'] : s['fnCuotaMensual'], s['fiIDMoneda']);
    final due = _due(s);
    return GestureDetector(
      onHorizontalDragStart: (_) => _drag = 0,
      onHorizontalDragUpdate: (d) => _drag += d.primaryDelta ?? 0,
      onHorizontalDragEnd: (d) {
        final speed = d.primaryVelocity ?? 0;
        if (_drag.abs() > 40 || speed.abs() > 200) {
          _go(_page + ((_drag.abs() > 40 ? _drag : speed) < 0 ? 1 : -1));
        }
      },
      child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    Color(0xFFFFC94D),
                    Color(0xFFFF8A1F),
                    Color(0xFFF96D12)
                  ]),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x40F96D12),
                    blurRadius: 28,
                    offset: Offset(0, 12))
              ]),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  Text(overdue ? 'TU SALDO PENDIENTE' : 'TU PRÓXIMA CUOTA',
                      style: homeText(c,
                              size: 11,
                              weight: FontWeight.w700,
                              color: Colors.white)
                          .copyWith(letterSpacing: 1.3)),
                  if (due != null)
                    Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                            color: const Color(0x9CFFFFFF),
                            borderRadius: BorderRadius.circular(99)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const HomeIcon(Icons.alarm,
                              size: 14, color: Color(0xFF804000)),
                          const SizedBox(width: 5),
                          Text(due,
                              style: homeText(c,
                                  size: 11,
                                  weight: FontWeight.w700,
                                  color: const Color(0xFF804000)))
                        ])),
                ]),
            const SizedBox(height: 18),
            Semantics(
                label: 'Cuota ${_page + 1} de ${widget.services.length}',
                liveRegion: true,
                child: Row(children: [
                  _arrow(Icons.chevron_left, 'Servicio anterior',
                      _page > 0 ? () => _go(_page - 1) : null),
                  Expanded(
                      child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(amount,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: homeTitle(c,
                                      size: 42, color: Colors.white))))),
                  _arrow(
                      Icons.chevron_right,
                      'Servicio siguiente',
                      _page < widget.services.length - 1
                          ? () => _go(_page + 1)
                          : null)
                ])),
            const SizedBox(height: 16),
            Text(
                'Servicio #${homeValue(s['fcIDPrestamo'])} (${homeValue(s['fcMunicipio'])} - ${homeValue(s['fcDireccionDetallada'])}) \n${overdue ? homeValue(s['fcCuotasEnAtraso']) : 'Próximo pago ${homeDateLabel(s['fdFechaProximoPago'])}'}',
                style: homeText(c,
                    size: 13, weight: FontWeight.w600, color: Colors.white)),
            if (widget.services.length > 1)
              Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      children: List.generate(
                          widget.services.length,
                          (i) => Semantics(
                              label: 'Cuota ${i + 1}',
                              selected: i == _page,
                              child: InkWell(
                                  onTap: () => _go(i),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 6),
                                      child: AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 180),
                                          width: _page == i ? 22 : 5,
                                          height: 5,
                                          decoration: BoxDecoration(
                                              color: _page == i
                                                  ? const Color(0xFF874000)
                                                  : const Color(0x60874000),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      3))))))))),
            if (widget.onPay != null) ...[
              const SizedBox(height: 4),
              FilledButton(
                  onPressed: widget.onPay,
                  style: FilledButton.styleFrom(
                      backgroundColor: HomeColors.navy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 16),
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16))),
                  child: Row(children: [
                    Expanded(
                        child: Text('Pagar ahora',
                            style:
                                homeTitle(c, size: 15, color: Colors.white))),
                    const HomeIcon(Icons.arrow_forward,
                        color: Colors.white, size: 20)
                  ])),
            ],
          ])),
    );
  }

  Widget _arrow(IconData icon, String label, VoidCallback? onTap) => IconButton(
      onPressed: onTap,
      tooltip: label,
      style: IconButton.styleFrom(
          backgroundColor: const Color(0x50FFFFFF),
          foregroundColor: HomeColors.ink,
          disabledForegroundColor: const Color(0x661B1200),
          minimumSize: const Size(40, 44),
          side: const BorderSide(color: Color(0x80FFFFFF)),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
      icon: HomeIcon(icon, size: 22));
}

class HomeServiceCard extends StatefulWidget {
  final Map<String, dynamic> service;
  final VoidCallback onLocation;

  /// Set inside the services carousel: 0 when the card is in focus (details
  /// open) and 1 when it is a blurred neighbor (only the header, fixed size).
  /// Null keeps the tap-to-expand behavior.
  final double? collapse;
  const HomeServiceCard(
      {Key? key,
      required this.service,
      required this.onLocation,
      this.collapse})
      : super(key: key);
  @override
  State<HomeServiceCard> createState() => _HomeServiceCardState();
}

class _HomeServiceCardState extends State<HomeServiceCard> {
  bool _expanded = false;
  bool _showProducts = false;
  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    final s = widget.service;
    final carousel = widget.collapse != null;
    final active = s['fiEstadoServicio']?.toString() == '1';
    final statusColor = active
        ? c.success
        : (c.dark ? const Color(0xFFFFB4AB) : const Color(0xFF9F2820));
    final status = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
            color: statusColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(7)),
        child: Text(active ? 'Activo' : 'Inactivo',
            style: homeText(c,
                size: 12, weight: FontWeight.w600, color: statusColor)));
    final location = IconButton(
        tooltip: 'Ver ubicación del servicio',
        onPressed: widget.onLocation,
        style: IconButton.styleFrom(
            backgroundColor: const Color(0xFFFFF1D5),
            foregroundColor: HomeColors.ink,
            minimumSize: const Size(44, 44),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10))),
        icon: const HomeIcon(Icons.location_on_outlined, size: 20));
    final info =
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(homeValue(s['fcBarrio'], fallback: 'Servicio de internet'),
          style: homeTitle(c, size: 15)),
      const SizedBox(height: 5),
      Text('#${homeValue(s['fcIDPrestamo'])}',
          style: homeText(c, size: 12, color: c.muted)),
      const SizedBox(height: 5),
      Text('Inicio · ${homeDateLabel(s['fdFechaCreacionSolicitud'])}',
          style: homeText(c, size: 12, color: c.muted)),
    ]);
    return HomePanel(
        padding: EdgeInsets.zero,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
              button: true,
              expanded: _expanded,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: carousel
                    ? null
                    : () => setState(() => _expanded = !_expanded),
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: LayoutBuilder(builder: (context, box) {
                      final narrow = box.maxWidth < 300 ||
                          MediaQuery.textScalerOf(context).scale(1) > 1.3;
                      final leading = Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF2A2A32), HomeColors.ink],
                              ),
                              borderRadius: BorderRadius.circular(14)),
                          child: const HomeIcon(Icons.wifi,
                              size: 22, color: HomeColors.orange));
                      final arrow = carousel
                          ? const SizedBox.shrink()
                          : HomeIcon(
                              _expanded ? Icons.expand_less : Icons.expand_more,
                              size: 20,
                              color: c.muted);
                      if (narrow) {
                        return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(children: [
                                leading,
                                const SizedBox(width: 10),
                                Expanded(child: info),
                                const SizedBox(width: 6),
                                arrow
                              ]),
                              const SizedBox(height: 12),
                              Row(children: [status, const Spacer(), location]),
                            ]);
                      }
                      return Row(children: [
                        leading,
                        const SizedBox(width: 10),
                        Expanded(child: info),
                        const SizedBox(width: 10),
                        Column(children: [
                          status,
                          const SizedBox(height: 8),
                          location
                        ]),
                        const SizedBox(width: 10),
                        arrow
                      ]);
                    })),
              )),
          if (carousel)
            CollapsiblePeek(
                collapsedHeight: 0,
                collapse: widget.collapse!,
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: _details(c, s)))
          else if (_expanded)
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _details(c, s)),
        ]));
  }

  Widget _details(HomeColors c, Map<String, dynamic> s) {
    List<Map<String, dynamic>> products;
    try {
      products = homeList(s['Detalles']);
    } catch (_) {
      products = [];
    }
    final place = [
      homeValue(s['fcMunicipio'], fallback: ''),
      homeValue(s['fcDepartamento'], fallback: ''),
    ].where((v) => v.isNotEmpty).join(', ');
    Widget info(String label, String value) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: homeText(c, size: 12, color: c.muted)),
              const SizedBox(height: 2),
              Text(value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: homeText(c, size: 13, weight: FontWeight.w500)),
            ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Divider(color: c.border, height: 1),
      const SizedBox(height: 14),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child: info('Plazo', homeValue(s['fiPlazoSeleccionado']))),
        const SizedBox(width: 12),
        Expanded(
            flex: 2,
            child: info(
                'Ubicación', place.isEmpty ? 'No disponible' : place)),
      ]),
      const SizedBox(height: 12),
      info('Dirección', homeValue(s['fcDireccionDetallada'])),
      const SizedBox(height: 10),
      Semantics(
        button: true,
        expanded: _showProducts,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: products.isEmpty
              ? null
              : () => setState(() => _showProducts = !_showProducts),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              Expanded(
                child: Text(
                    products.isEmpty
                        ? 'Sin productos detallados'
                        : 'Productos incluidos · ${products.length}',
                    style: homeText(c, size: 13, weight: FontWeight.w600)),
              ),
              if (products.isNotEmpty) ...[
                Text(_showProducts ? 'Ocultar' : 'Ver',
                    style: homeText(c,
                        size: 13, weight: FontWeight.w600, color: c.link)),
                const SizedBox(width: 2),
                HomeIcon(
                    _showProducts ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: c.link),
              ],
            ]),
          ),
        ),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: !_showProducts
            ? const SizedBox(width: double.infinity)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                    for (final product in products)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                HomeIcon(Icons.check,
                                    size: 16, color: c.success),
                                const SizedBox(width: 8),
                                Expanded(
                                    child: Text(
                                        homeValue(product['fcProducto']),
                                        style: homeText(c,
                                            size: 13, color: c.muted)))
                              ])),
                  ]),
      ),
    ]);
  }
}

class HomePaymentRow extends StatelessWidget {
  final Map<String, dynamic> payment;
  final VoidCallback onInvoice;
  final bool grouped;
  const HomePaymentRow(
      {Key? key,
      required this.payment,
      required this.onInvoice,
      this.grouped = false})
      : super(key: key);
  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    final content = LayoutBuilder(builder: (context, box) {
      final title = Text(
          '${homeValue(payment['fiIDTransaccion'], fallback: '')} · ${homeValue(payment['fcOperacion'], fallback: 'Pago de servicio')}',
          style: homeText(c, size: 13, weight: FontWeight.w700));
      final money = Text(
          homeMoney(payment['fnValorAbonado'], payment['fiIDMoneda']),
          style: homeTitle(c, size: 15));
      final narrow =
          box.maxWidth < 315 || MediaQuery.textScalerOf(context).scale(1) > 1.3;
      return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                color:
                    c.dark ? const Color(0xFF33333B) : const Color(0xFFF1F1F4),
                borderRadius: BorderRadius.circular(13)),
            child:
                HomeIcon(Icons.receipt_long_outlined, size: 20, color: c.icon)),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (narrow) ...[title, const SizedBox(height: 4), money] else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: title),
              const SizedBox(width: 8),
              money
            ]),
          const SizedBox(height: 6),
          Text(
              homeValue(payment['fcLugarResidencia'],
                  fallback: 'Ubicación no disponible'),
              style: homeText(c, size: 12, color: c.muted)),
          const SizedBox(height: 6),
          Text(homeDateLabel(payment['fdFechaTransaccion']),
              style: homeText(c, size: 12, color: c.muted)),
        ])),
        const SizedBox(width: 10),
        IconButton(
            tooltip:
                'Ver factura ${homeValue(payment['fiIDTransaccion'], fallback: '')}',
            onPressed: onInvoice,
            style: IconButton.styleFrom(
                backgroundColor: const Color(0xFFFFF4E4),
                foregroundColor: const Color(0xFFA65F00),
                minimumSize: const Size(44, 44),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12))),
            icon: const HomeIcon(Icons.description_outlined, size: 20)),
      ]);
    });
    if (grouped) {
      return Padding(padding: const EdgeInsets.all(14), child: content);
    }
    return HomePanel(child: content);
  }
}

class HomeSectionHeading extends StatelessWidget {
  final String title;
  final VoidCallback? onViewAll;
  const HomeSectionHeading({Key? key, required this.title, this.onViewAll})
      : super(key: key);
  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    final heading = Text(title, style: homeTitle(c, size: 18));
    final action = TextButton(
        onPressed: onViewAll,
        style: TextButton.styleFrom(
            foregroundColor: c.link, padding: EdgeInsets.zero),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('Ver todo',
              style: homeText(c,
                  size: 12, weight: FontWeight.w600, color: c.link)),
          const SizedBox(width: 3),
          const HomeIcon(Icons.chevron_right, size: 16)
        ]));
    if (onViewAll == null) return heading;
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 330 ||
          MediaQuery.textScalerOf(context).scale(1) > 1.3) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [heading, action]);
      }
      return Row(children: [
        Expanded(child: heading),
        const SizedBox(width: 8),
        action
      ]);
    });
  }
}
