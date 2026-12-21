// ignore_for_file: camel_case_types, non_constant_identifier_names

import 'dart:convert';
import 'package:app_cliente_novanet/screens/referir_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

import '../api.dart';
import '../utils/color.dart';
import '../utils/colornotifire.dart';
import 'referidos_icons.dart';

// Diseño "Novanet · Referidos / Listado". Todos los colores salen de
// ColorNotifire para que funcione en modo claro y oscuro. El texto sobre el
// botón naranja es siempre oscuro (#1C1C1C en el diseño = darkColor).
Color get _onAccent => darkColor;

class referidos_Screen extends StatefulWidget {
  const referidos_Screen({Key? key}) : super(key: key);

  @override
  State<referidos_Screen> createState() => _referidos_ScreenState();
}

class _referidos_ScreenState extends State<referidos_Screen> {
  late ColorNotifire notifire;
  int _itemsPerPage = 10;
  List listadodereferidos = [];
  bool _isLoading = true;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _loadReferidos();
  }

  Future<void> _loadReferidos() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var piIDCliente = prefs.getString("fiIDCliente") ?? '0';

      final response = await http.post(Uri.parse(
          '${apiUrl}Servicio/ClientesReferidos_Listado_ByCliente?piIDEquifaxClienteReferente=$piIDCliente'));

      if (!mounted) return;
      if (response.statusCode == 200) {
        setState(() {
          listadodereferidos = jsonDecode(response.body);
          _isLoading = false;
          if (_currentPage >= _totalPages) _currentPage = 0;
        });
      } else {
        if (kDebugMode) print('Error en la solicitud: ${response.statusCode}');
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (kDebugMode) print('Excepción en la solicitud: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openReferir() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const ReferirScreen()));
    // Al volver se actualiza el listado por si se registró un referido.
    if (mounted) _loadReferidos();
  }

  List<dynamic> _getPaginatedItems() {
    final startIndex = _currentPage * _itemsPerPage;
    if (startIndex >= listadodereferidos.length) return [];
    final endIndex = (startIndex + _itemsPerPage) > listadodereferidos.length
        ? listadodereferidos.length
        : startIndex + _itemsPerPage;
    return listadodereferidos.sublist(startIndex, endIndex);
  }

  int get _totalPages => (listadodereferidos.length / _itemsPerPage).ceil();

  int get _activos =>
      listadodereferidos.where((r) => r['fbClienteInstalado'] == true).length;

  String _fecha(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null ? '--/--/----' : DateFormat('dd/MM/yyyy').format(date);
  }

  TextStyle _inter(Color color, double size,
          {FontWeight weight = FontWeight.w400, double? lineHeight}) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: lineHeight == null ? null : lineHeight / size,
      );

  Color get _text => notifire.getdarkscolor;
  Color get _muted => notifire.getdarkgreycolor;
  Color get _accent => notifire.getbluecolor;
  Color get _surface => notifire.getbackcolor;

  @override
  Widget build(BuildContext context) {
    notifire = Provider.of<ColorNotifire>(context);
    final paginatedItems = _getPaginatedItems();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: notifire.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: notifire.getprimerycolor,
        body: SafeArea(
          child: Column(
            children: [
              _buildNavBar(),
              Expanded(
                child: RefreshIndicator(
                  color: notifire.getorangeprimerycolor,
                  backgroundColor: _surface,
                  onRefresh: _loadReferidos,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                    children: [
                      _buildIntro(),
                      const SizedBox(height: 24),
                      _buildReferirButton(),
                      const SizedBox(height: 24),
                      if (_isLoading)
                        _buildLoadingState()
                      else if (listadodereferidos.isEmpty)
                        _buildEmptyState()
                      else ...[
                        _buildSummary(),
                        const SizedBox(height: 24),
                        _buildListHeader(),
                        const SizedBox(height: 24),
                        _buildReferidosList(paginatedItems),
                        const SizedBox(height: 24),
                        _buildPaginationControls(),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavBar() => Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 20, 4),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Regresar',
              onPressed: () => Navigator.maybePop(context),
              icon: ReferidosIcon(RfIcons.arrowLeft, size: 22, color: _text),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Text('Referidos',
                  style: _inter(_text, 17,
                      weight: FontWeight.w700, lineHeight: 25)),
            ),
          ],
        ),
      );

  Widget _buildIntro() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Lo bueno se comparte.',
            style: GoogleFonts.manrope(
              fontWeight: FontWeight.w800,
              color: _text,
              fontSize: 28,
              letterSpacing: -0.8,
              height: 34 / 28,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Invita a alguien que conoces y consulta el estado de tus referidos.',
            style: _inter(_muted, 13, lineHeight: 19),
          ),
        ],
      );

  Widget _buildReferirButton() => SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed: _openReferir,
          style: ElevatedButton.styleFrom(
            backgroundColor: notifire.getorangeprimerycolor,
            foregroundColor: _onAccent,
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text('Referir a un amigo',
              style: _inter(_onAccent, 14, weight: FontWeight.w700)),
        ),
      );

  Widget _buildLoadingState() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: Center(
          child:
              CircularProgressIndicator(color: notifire.getorangeprimerycolor),
        ),
      );

  Widget _buildEmptyState() => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            Container(
              height: 56,
              width: 56,
              decoration: BoxDecoration(
                color: notifire.getpurplcolor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Center(
                  child: ReferidosIcon(RfIcons.userPlus,
                      size: 26, color: _accent)),
            ),
            const SizedBox(height: 16),
            Text('Aún no tienes referidos',
                style: _inter(_text, 16, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              'Cuando invites a alguien, aparecerá aquí con su estado.',
              textAlign: TextAlign.center,
              style: _inter(_muted, 13, lineHeight: 19),
            ),
          ],
        ),
      );

  Widget _buildSummary() => Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          border: Border.symmetric(
            horizontal: BorderSide(color: notifire.borderColor, width: 1),
          ),
        ),
        child: Row(
          children: [
            Expanded(
                child: _summaryItem(
                    '${listadodereferidos.length}', 'Referidos')),
            const SizedBox(width: 10),
            Expanded(child: _summaryItem('$_activos', 'Activos')),
          ],
        ),
      );

  Widget _summaryItem(String value, String label) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style: _inter(_text, 28, weight: FontWeight.w700, lineHeight: 41)),
          const SizedBox(height: 2),
          Text(label, style: _inter(_muted, 12, lineHeight: 17)),
        ],
      );

  Widget _buildListHeader() => Row(
        children: [
          Expanded(
            child: Text('Mis referidos',
                style:
                    _inter(_text, 16, weight: FontWeight.w700, lineHeight: 23)),
          ),
          const SizedBox(width: 10),
          PopupMenuButton<int>(
            tooltip: 'Referidos por página',
            initialValue: _itemsPerPage,
            color: _surface,
            surfaceTintColor: Colors.transparent,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                        style: _inter(_text, 12,
                            weight: value == _itemsPerPage
                                ? FontWeight.w600
                                : FontWeight.w400),
                      ),
                    ))
                .toList(),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Mostrar $_itemsPerPage', style: _inter(_muted, 11)),
                  const SizedBox(width: 10),
                  ReferidosIcon(RfIcons.chevronDown, size: 14, color: _accent),
                ],
              ),
            ),
          ),
        ],
      );

  Widget _buildReferidosList(List<dynamic> items) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            for (int i = 0; i < items.length; i++)
              _buildReferidoRow(items[i], isLast: i == items.length - 1),
          ],
        ),
      );

  Widget _buildReferidoRow(dynamic item, {required bool isLast}) {
    final bool activo = item['fbClienteInstalado'] == true;
    final Color estadoColor = activo ? _accent : _muted;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : Border(bottom: BorderSide(color: notifire.borderColor, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  (item['fcNombreReferido'] ?? '').toString(),
                  style: _inter(_text, 14,
                      weight: FontWeight.w600, lineHeight: 20),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 10),
              Container(
                height: 8,
                width: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: activo ? estadoColor : Colors.transparent,
                  border: Border.all(color: estadoColor, width: 1.2),
                ),
              ),
              const SizedBox(width: 4),
              Text(activo ? 'Activo' : 'No activo',
                  style: _inter(estadoColor, 11, weight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Creado ${_fecha(item['fdFechaCreacion'])}  ·  Vence ${_fecha(item['fdFechaVencimiento'])}',
            style: _inter(_muted, 10, lineHeight: 15),
          ),
        ],
      ),
    );
  }

  Widget _pageArrow({
    required String icon,
    required String tooltip,
    required bool enabled,
    required VoidCallback onTap,
  }) =>
      IconButton(
        tooltip: tooltip,
        onPressed: enabled ? onTap : null,
        icon: ReferidosIcon(icon,
            size: 18, color: enabled ? _muted : _muted.withOpacity(0.35)),
      );

  Widget _buildPaginationControls() => Row(
        children: [
          _pageArrow(
            icon: RfIcons.chevronLeft,
            tooltip: 'Página anterior',
            enabled: _currentPage > 0,
            onTap: () => setState(() => _currentPage--),
          ),
          Expanded(
            child: Text(
              'Página ${_currentPage + 1} de $_totalPages',
              textAlign: TextAlign.center,
              style: _inter(_muted, 12, lineHeight: 17),
            ),
          ),
          _pageArrow(
            icon: RfIcons.chevronRight,
            tooltip: 'Página siguiente',
            enabled: _currentPage < _totalPages - 1,
            onTap: () => setState(() => _currentPage++),
          ),
        ],
      );
}
