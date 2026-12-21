// ignore_for_file: non_constant_identifier_names

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:cherry_toast/cherry_toast.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../utils/color.dart';
import '../utils/colornotifire.dart';
import '../utils/string.dart';

// Diseño "Novanet · Historial de pagos", alineado con el home:
// encabezado con el degradado del home (navy -> ámbar), tarjetas con la
// superficie, radio y sombra de HomePanel y filas con el estilo de
// HomePaymentRow. Todos los colores salen de ColorNotifire para que funcione
// en modo claro y oscuro.

class Seealltransaction extends StatefulWidget {
  const Seealltransaction({Key? key}) : super(key: key);

  @override
  State<Seealltransaction> createState() => _SeealltransactionState();
}

class _SeealltransactionState extends State<Seealltransaction> {
  late ColorNotifire notifire;
  int _itemsPerPage = 10;
  List listadodepagos = [];
  bool _isLoading = true;
  int _currentPage = 0;

  bool get _isDark => notifire.isDark;

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  Future<void> _loadTransactions({bool fromRefresh = false}) async {
    if (fromRefresh && mounted && listadodepagos.isEmpty) {
      setState(() => _isLoading = true);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      var piIDCliente = prefs.getString("fiIDCliente") ?? '0';
      var fiIDSolicitud = prefs.getString("fiIDCliente") ?? '0';

      final response = await http.get(Uri.parse(
          '${apiUrl}Servicio/PagosByCliente?piIDCliente=$piIDCliente&piIDSolicitud=$fiIDSolicitud'));

      if (!mounted) return;
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        setState(() {
          listadodepagos = decoded is List ? decoded : [];
          if (_currentPage >= _totalPages) {
            _currentPage = _totalPages > 0 ? _totalPages - 1 : 0;
          }
          _isLoading = false;
        });
      } else {
        if (kDebugMode) print('Error en la solicitud: ${response.statusCode}');
        setState(() => _isLoading = false);
        CherryToast.error(
          title: const Text("Error"),
          description: Text("No se pudieron cargar las transacciones: ${response.statusCode}"),
        ).show(context);
      }
    } catch (e) {
      if (kDebugMode) print('Excepción en la solicitud: $e');
      if (!mounted) return;
      setState(() => _isLoading = false);
      CherryToast.error(
        title: const Text("Error"),
        description: Text("Error al cargar transacciones: $e"),
      ).show(context);
    }
  }

  List<dynamic> _getPaginatedItems() {
    final startIndex = _currentPage * _itemsPerPage;
    if (startIndex >= listadodepagos.length) return [];
    final endIndex = (startIndex + _itemsPerPage) > listadodepagos.length
        ? listadodepagos.length
        : startIndex + _itemsPerPage;
    return listadodepagos.sublist(startIndex, endIndex);
  }

  int get _totalPages => (listadodepagos.length / _itemsPerPage).ceil();

  // Función para visualizar la factura
  Future<void> _viewInvoice(String transactionId) async {
    final url = 'https://ptdto.com/dt/fac.aspx?$transactionId';
    await _launchUrlManual(url);
  }

  Future<void> _launchUrlManual(String url) async {
    final uri = Uri.parse(url);
    bool opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (kDebugMode) print('No se pudo abrir la factura: $e');
      opened = false;
    }
    if (!opened && mounted) {
      CherryToast.error(
        backgroundColor: notifire.getbackcolor,
        title: Text(
          'No se pudo abrir el enlace: $url',
          style: TextStyle(color: notifire.getdarkscolor),
        ),
      ).show(context);
    }
  }

  // ---------- Estilos (mismos del home) ----------

  TextStyle _title({double size = 23, Color? color}) => GoogleFonts.manrope(
        fontSize: size,
        height: 1.2,
        fontWeight: FontWeight.w800,
        letterSpacing: -size * 0.025,
        color: color ?? notifire.getdarkscolor,
      );

  TextStyle _text({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color? color,
  }) =>
      GoogleFonts.inter(
        fontSize: size,
        height: 1.4,
        fontWeight: weight,
        color: color ?? notifire.getdarkscolor,
      );

  BoxDecoration _panelDecoration({double radius = 18}) => BoxDecoration(
        color: notifire.getbackcolor,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A0A0F).withOpacity(_isDark ? 0.2 : 0.10),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      );

  String _money(dynamic item) => NumberFormat.currency(
        locale: 'en',
        symbol: item['fiIDMoneda'] == 1 ? 'L' : '\$',
        decimalDigits: 2,
      ).format(double.tryParse(item['fnValorAbonado']?.toString() ?? '0') ?? 0);

  String _dateLabel(dynamic value) {
    final date = value == null ? null : DateTime.tryParse(value.toString());
    return date == null ? 'Fecha no disponible' : DateFormat('dd/MM/yyyy').format(date);
  }

  String _textValue(dynamic value, String fallback) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty || text == 'null' ? fallback : text;
  }

  @override
  Widget build(BuildContext context) {
    notifire = Provider.of<ColorNotifire>(context);
    final paginatedItems = _getPaginatedItems();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: notifire.getprimerycolor,
        body: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: RefreshIndicator(
                color: notifire.getorangeprimerycolor,
                backgroundColor: notifire.getbackcolor,
                onRefresh: () => _loadTransactions(fromRefresh: true),
                child: _buildBody(paginatedItems),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Encabezado con el degradado del home (navy -> ámbar) y esquinas inferiores
  // redondeadas.
  Widget _buildHeader() => Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF0D0D10), Color(0xFF29231C), Color(0xFF785021)],
            stops: [0, 0.45, 1],
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
        ),
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 16, 20),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Regresar',
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 24),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        CustomStrings.alltransaction,
                        style: _title(size: 21, color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildItemsPerPageSelector(),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _buildItemsPerPageSelector() => PopupMenuButton<int>(
        tooltip: 'Elementos por página',
        initialValue: _itemsPerPage,
        color: notifire.getbackcolor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onSelected: (int newValue) {
          setState(() {
            _itemsPerPage = newValue;
            _currentPage = 0;
          });
        },
        itemBuilder: (context) => [10, 25, 50]
            .map((int value) => PopupMenuItem<int>(
                  value: value,
                  child: Text(
                    'Mostrar $value',
                    style: _text(
                      size: 13,
                      weight: value == _itemsPerPage ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ))
            .toList(),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.22)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Mostrar $_itemsPerPage',
                style: _text(size: 12, weight: FontWeight.w600, color: Colors.white),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 18),
            ],
          ),
        ),
      );

  Widget _buildBody(List<dynamic> paginatedItems) {
    if (_isLoading) return _scrollableFill(_buildLoadingState());
    if (listadodepagos.isEmpty) return _scrollableFill(_buildEmptyState());

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSummaryStrip(),
              const SizedBox(height: 18),
              _buildTransactionsList(paginatedItems),
              const SizedBox(height: 18),
              _buildPaginationControls(),
            ],
          ),
        ),
      ),
    );
  }

  // Permite el "deslizar para actualizar" aunque no haya lista.
  Widget _scrollableFill(Widget child) => LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
              child: Center(child: child),
            ),
          ),
        ),
      );

  Widget _buildLoadingState() => Center(
        child: CircularProgressIndicator(color: notifire.getorangeprimerycolor),
      );

  Widget _buildEmptyState() => Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 520),
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        decoration: _panelDecoration(radius: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 84,
              width: 84,
              decoration: BoxDecoration(
                color: _isDark ? const Color(0xFF33333B) : const Color(0xFFF1F1F4),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Center(
                child: Image.asset(
                  'images/sin-dinero.png',
                  height: 46,
                  color: notifire.getorangeprimerycolor.withOpacity(0.9),
                  errorBuilder: (_, __, ___) => Icon(
                    Icons.receipt_long_outlined,
                    size: 38,
                    color: notifire.getorangeprimerycolor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'No Hay Transacciones',
              textAlign: TextAlign.center,
              style: _title(size: 18),
            ),
            const SizedBox(height: 6),
            Text(
              'No tienes pagos realizados aún',
              textAlign: TextAlign.center,
              style: _text(size: 13, color: notifire.getdarkgreycolor),
            ),
          ],
        ),
      );

  // Resumen: cantidad de pagos y total por moneda, calculado con los datos
  // reales que devuelve el servicio. Usa el degradado de la tarjeta de pagos
  // del home.
  Widget _buildSummaryStrip() {
    final totals = <String, double>{};
    for (final item in listadodepagos) {
      if (item is! Map) continue;
      final symbol = item['fiIDMoneda'] == 1 ? 'L' : '\$';
      final value = double.tryParse(item['fnValorAbonado']?.toString() ?? '0') ?? 0;
      totals[symbol] = (totals[symbol] ?? 0) + value;
    }
    final count = listadodepagos.length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFFFC94D), Color(0xFFFF8A1F), Color(0xFFF96D12)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40F96D12),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0x9CFFFFFF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.receipt_long_outlined, size: 22, color: Color(0xFF804000)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total pagado',
                  style: _text(size: 12, weight: FontWeight.w600, color: const Color(0xFF804000)),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  children: totals.entries
                      .map((e) => Text(
                            NumberFormat.currency(
                              locale: 'en',
                              symbol: e.key,
                              decimalDigits: 2,
                            ).format(e.value),
                            style: _title(size: 20, color: darkColor),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0x50FFFFFF),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0x80FFFFFF)),
            ),
            child: Text(
              '$count ${count == 1 ? 'pago' : 'pagos'}',
              style: _text(size: 12, weight: FontWeight.w700, color: darkColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsList(List<dynamic> items) {
    final first = _currentPage * _itemsPerPage + 1;
    final last = _currentPage * _itemsPerPage + items.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Todas las Transacciones', style: _title(size: 18))),
            const SizedBox(width: 8),
            Text(
              '$first-$last de ${listadodepagos.length}',
              style: _text(size: 12, weight: FontWeight.w600, color: notifire.getdarkgreycolor),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (int i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _buildTransactionCard(items[i]),
        ],
      ],
    );
  }

  Widget _buildTransactionCard(dynamic item) {
    final String id = _textValue(item['fiIDTransaccion'], '');
    final String operacion = _textValue(item['fcOperacion'], 'Pago de servicio');
    final String lugar = _textValue(item['fcLugarResidencia'], 'Sin ubicación');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: _panelDecoration(),
      child: LayoutBuilder(builder: (context, box) {
        final title = Text(
          id.isEmpty ? operacion : '$id · $operacion',
          style: _text(size: 13, weight: FontWeight.w700),
        );
        final money = Text(_money(item), style: _title(size: 15));
        final narrow = box.maxWidth < 315 || MediaQuery.textScalerOf(context).scale(1) > 1.3;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: _isDark ? const Color(0xFF33333B) : const Color(0xFFF1F1F4),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Center(
                child: Image.asset(
                  'images/logos.png',
                  height: 22,
                  errorBuilder: (_, __, ___) => Icon(
                    Icons.receipt_long_outlined,
                    size: 20,
                    color: notifire.getdarkscolor,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (narrow) ...[title, const SizedBox(height: 4), money] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: title),
                        const SizedBox(width: 8),
                        money,
                      ],
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.place_outlined, size: 14, color: notifire.getdarkgreycolor),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          lugar,
                          style: _text(size: 12, color: notifire.getdarkgreycolor),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.calendar_today_outlined, size: 13, color: notifire.getdarkgreycolor),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _dateLabel(item['fdFechaTransaccion']),
                          style: _text(size: 12, color: notifire.getdarkgreycolor),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            _buildInvoiceButton(item),
          ],
        );
      }),
    );
  }

  // Botón de factura igual al de las filas de pago del home.
  Widget _buildInvoiceButton(dynamic item) {
    final String id = _textValue(item['fiIDTransaccion'], '');
    return IconButton(
      tooltip: 'Ver factura $id',
      onPressed: () => _viewInvoice(item['fiIDTransaccion'].toString()),
      style: IconButton.styleFrom(
        backgroundColor: _isDark ? const Color(0x33FAA71B) : const Color(0xFFFFF4E4),
        foregroundColor: _isDark ? const Color(0xFFFAA71B) : const Color(0xFFA65F00),
        minimumSize: const Size(44, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: const Icon(Icons.receipt_long_rounded, size: 20),
    );
  }

  Widget _pageArrow({
    required IconData icon,
    required String tooltip,
    required bool enabled,
    required VoidCallback onTap,
  }) =>
      Material(
        color: notifire.getbackcolor,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Tooltip(
            message: tooltip,
            child: SizedBox(
              height: 42,
              width: 42,
              child: Center(
                child: Icon(
                  icon,
                  size: 20,
                  color: enabled
                      ? notifire.getdarkscolor
                      : notifire.getdarkgreycolor.withOpacity(0.35),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _buildPaginationControls() => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _pageArrow(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Página anterior',
            enabled: _currentPage > 0,
            onTap: () => setState(() => _currentPage--),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: notifire.getbackcolor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Página ${_currentPage + 1} de $_totalPages',
              style: _text(size: 12, weight: FontWeight.w600, color: notifire.getdarkgreycolor),
            ),
          ),
          _pageArrow(
            icon: Icons.chevron_right_rounded,
            tooltip: 'Página siguiente',
            enabled: _currentPage < _totalPages - 1,
            onTap: () => setState(() => _currentPage++),
          ),
        ],
      );
}
