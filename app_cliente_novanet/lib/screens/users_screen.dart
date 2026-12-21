// ignore_for_file: non_constant_identifier_names, camel_case_types

import 'dart:convert';
import 'package:app_cliente_novanet/screens/adduserFamily.dart';
import 'package:cherry_toast/cherry_toast.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import '../api.dart';
import '../utils/color.dart';
import '../utils/colornotifire.dart';

// Diseño "Novanet · Usuarios". Todos los colores salen de ColorNotifire para
// que funcione en modo claro y oscuro. El texto sobre el botón naranja es
// siempre oscuro (#1C1C1C en el diseño = darkColor de utils/color.dart).
Color get _onAccent => darkColor;

class usuarios_Screen extends StatefulWidget {
  final bool fbprincipal;
  const usuarios_Screen({Key? key, required this.fbprincipal})
      : super(key: key);

  @override
  State<usuarios_Screen> createState() => _usuarios_ScreenState();
}

class _usuarios_ScreenState extends State<usuarios_Screen> {
  late ColorNotifire notifire;
  int _itemsPerPage = 10;
  int _currentPage = 0;
  List listadodeusuarios = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUsuarios();
  }

  Future<void> _loadUsuarios() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var piIDCliente = prefs.getString("fiIDCliente") ?? '0';

      final response = await http.get(Uri.parse(
          '${apiUrl}Usuario/Usuarios_Listado_ByCliente?piIDCuentaFamiliar=$piIDCliente'));

      if (response.statusCode == 200) {
        setState(() {
          listadodeusuarios = jsonDecode(response.body);
          _isLoading = false;
        });
      } else {
        if (kDebugMode) print('Error en la solicitud: ${response.statusCode}');
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (kDebugMode) print('Excepción en la solicitud: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteUsuario(int id) async {
    try {
      final response = await http.post(Uri.parse('${apiUrl}Usuario/Usuarios_Delete?piIDUnico=$id'));
      final decodedJson = jsonDecode(response.body);
      final codeStatus = decodedJson["code"];
      final messageStatus = decodedJson["message"];

      if (response.statusCode == 200 && codeStatus.toString() == '200') {
        CherryToast.success(
          backgroundColor: notifire.getbackcolor,
          title: Text(messageStatus, style: TextStyle(color: notifire.getdarkscolor)),
          borderRadius: 5,
        ).show(context);
        await _loadUsuarios(); // Refresh the list
      } else {
        CherryToast.warning(
          backgroundColor: notifire.getbackcolor,
          title: Text(messageStatus, style: TextStyle(color: notifire.getdarkscolor)),
          borderRadius: 5,
        ).show(context);
      }
    } catch (e) {
      if (kDebugMode) print('Excepción en la solicitud: $e');
      CherryToast.error(
        backgroundColor: notifire.getbackcolor,
        title: Text('Error al eliminar usuario', style: TextStyle(color: notifire.getdarkscolor)),
      ).show(context);
    }
  }

  Future<void> _openAddUser() async {
    final prefs = await SharedPreferences.getInstance();
    int fiIDEquifax = int.parse(prefs.getString("fiIDCuentaFamiliar") ?? '0');
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdduserFamily(
          fiIDEquifax: fiIDEquifax,
          redireccion: false,
          fbprincipal: widget.fbprincipal,
        ),
      ),
    );
  }

  List<dynamic> _getPaginatedItems() {
    final startIndex = _currentPage * _itemsPerPage;
    if (startIndex >= listadodeusuarios.length) return [];
    final endIndex = (startIndex + _itemsPerPage) > listadodeusuarios.length
        ? listadodeusuarios.length
        : startIndex + _itemsPerPage;
    return listadodeusuarios.sublist(startIndex, endIndex);
  }

  int get _totalPages => (listadodeusuarios.length / _itemsPerPage).ceil();

  @override
  Widget build(BuildContext context) {
    notifire = Provider.of<ColorNotifire>(context);
    final paginatedItems = _getPaginatedItems();

    return Scaffold(
      backgroundColor: notifire.getprimerycolor,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 10,
        backgroundColor: notifire.getprimerycolor,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Usuarios',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            color: notifire.getdarkscolor,
            fontSize: 17,
            height: 25 / 17,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: notifire.getdarkscolor, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Conectados en familia.',
                style: GoogleFonts.manrope(
                  fontWeight: FontWeight.w800,
                  color: notifire.getdarkscolor,
                  fontSize: 28,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Administra quiénes comparten tu cuenta Novanet.',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w400,
                  color: notifire.getdarkgreycolor,
                  fontSize: 13,
                  height: 19 / 13,
                ),
              ),
              const SizedBox(height: 24),
              _buildAddButton(),
              const SizedBox(height: 24),
              if (_isLoading)
                _buildLoadingState()
              else if (listadodeusuarios.isEmpty)
                _buildEmptyState()
              else ...[
                _buildSummaryRow(),
                const SizedBox(height: 24),
                _buildUsuariosList(paginatedItems),
                const SizedBox(height: 24),
                _buildPaginationControls(),
                const SizedBox(height: 24),
                _buildProtectionNote(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAddButton() => SizedBox(
        width: double.infinity,
        height: 48,
        child: ElevatedButton(
          onPressed: _openAddUser,
          style: ElevatedButton.styleFrom(
            backgroundColor: notifire.getorangeprimerycolor,
            foregroundColor: _onAccent,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(
            'Agregar usuario familiar',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w600,
              color: _onAccent,
              fontSize: 14,
            ),
          ),
        ),
      );

  Widget _buildLoadingState() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: Center(
          child: CircularProgressIndicator(color: notifire.getorangeprimerycolor),
        ),
      );

  Widget _buildEmptyState() => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
        decoration: BoxDecoration(
          color: notifire.getbackcolor,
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
              child: Icon(Icons.group_outlined,
                  color: notifire.getdarkgreycolor, size: 28),
            ),
            const SizedBox(height: 16),
            Text(
              'No Hay Usuarios',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                color: notifire.getdarkscolor,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Agrega usuarios para verlos aquí',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w400,
                color: notifire.getdarkgreycolor,
                fontSize: 13,
                height: 19 / 13,
              ),
            ),
          ],
        ),
      );

  Widget _buildSummaryRow() => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              '${listadodeusuarios.length} ${listadodeusuarios.length == 1 ? 'usuario' : 'usuarios'}',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: notifire.getdarkscolor,
                fontSize: 14,
                height: 20 / 14,
              ),
            ),
          ),
          const SizedBox(width: 10),
          PopupMenuButton<int>(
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
                        style: GoogleFonts.inter(
                          fontWeight: value == _itemsPerPage
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: notifire.getdarkscolor,
                          fontSize: 12,
                        ),
                      ),
                    ))
                .toList(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: notifire.getbackcolor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Mostrar $_itemsPerPage',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w400,
                      color: notifire.getdarkgreycolor,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.keyboard_arrow_down,
                      color: notifire.getdarkgreycolor, size: 16),
                ],
              ),
            ),
          ),
        ],
      );

  Widget _buildUsuariosList(List<dynamic> items) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: notifire.getbackcolor,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            for (int i = 0; i < items.length; i++)
              _buildUsuarioRow(items[i], isLast: i == items.length - 1),
          ],
        ),
      );

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final p = parts.first;
      return (p.length >= 2 ? p.substring(0, 2) : p).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  Widget _buildUsuarioRow(dynamic item, {required bool isLast}) {
    final bool isPrincipal = item['fiTipodeUsuario'] == 1;
    final String nombre = item['fcNombreUsuario'].toString();

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : Border(
                bottom: BorderSide(color: notifire.borderColor, width: 1),
              ),
      ),
      child: Row(
        children: [
          Container(
            height: 42,
            width: 42,
            decoration: BoxDecoration(
              color: notifire.getpurplcolor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                _initials(nombre),
                style: GoogleFonts.manrope(
                  fontWeight: FontWeight.w800,
                  color: isPrincipal
                      ? notifire.getbluecolor
                      : notifire.getdarkgreycolor,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    color: notifire.getdarkscolor,
                    fontSize: 14,
                    height: 20 / 14,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  isPrincipal ? 'Usuario principal' : 'Usuario familiar',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w400,
                    color: isPrincipal
                        ? notifire.getbluecolor
                        : notifire.getdarkgreycolor,
                    fontSize: 11,
                    height: 16 / 11,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item['fcUsuarioAcceso'].toString(),
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w400,
                    color: notifire.getdarkgreycolor,
                    fontSize: 11,
                    height: 16 / 11,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (isPrincipal)
            SizedBox(
              height: 44,
              width: 32,
              child: Center(
                child: Icon(Icons.shield_outlined,
                    color: notifire.getdarkgreycolor, size: 18),
              ),
            )
          else
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _showDeleteDialog(
                nombre,
                item['fcUsuarioAcceso'].toString(),
                item['fiIDUnico'],
              ),
              child: SizedBox(
                height: 44,
                width: 32,
                child: Center(
                  child: Icon(Icons.delete_outline,
                      color: notifire.getdarkgreycolor, size: 18),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pageArrow({
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) =>
      InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          height: 40,
          width: 40,
          child: Center(
            child: Icon(
              icon,
              size: 20,
              color: enabled
                  ? notifire.getdarkgreycolor
                  : notifire.getdarkgreycolor.withOpacity(0.35),
            ),
          ),
        ),
      );

  Widget _buildPaginationControls() => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _pageArrow(
            icon: Icons.chevron_left,
            enabled: _currentPage > 0,
            onTap: () => setState(() => _currentPage--),
          ),
          Text(
            'Página ${_currentPage + 1} de $_totalPages',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w400,
              color: notifire.getdarkgreycolor,
              fontSize: 12,
            ),
          ),
          _pageArrow(
            icon: Icons.chevron_right,
            enabled: _currentPage < _totalPages - 1,
            onTap: () => setState(() => _currentPage++),
          ),
        ],
      );

  Widget _buildProtectionNote() => Row(
        children: [
          Icon(Icons.shield_outlined,
              color: notifire.getdarkgreycolor, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'El usuario principal no se puede eliminar desde esta pantalla.',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w400,
                color: notifire.getdarkgreycolor,
                fontSize: 11,
                height: 16 / 11,
              ),
            ),
          ),
        ],
      );

  Future<void> _showDeleteDialog(String usuario, String correo, int id) async {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: notifire.getbackcolor,
              borderRadius: BorderRadius.circular(24),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.person_off_outlined,
                      color: notifire.getbluecolor, size: 30),
                  const SizedBox(height: 20),
                  Text(
                    '¿Eliminar usuario?',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      color: notifire.getdarkscolor,
                      fontSize: 24,
                      height: 35 / 24,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '$usuario dejará de tener acceso a esta cuenta familiar.',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w400,
                      color: notifire.getdarkgreycolor,
                      fontSize: 14,
                      height: 20 / 14,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    correo,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w400,
                      color: notifire.getdarkgreycolor,
                      fontSize: 12,
                      height: 17 / 12,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: notifire.getorangeprimerycolor,
                        foregroundColor: _onAccent,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text(
                        'Conservar usuario',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          color: _onAccent,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        await _deleteUsuario(id);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: notifire.getdarkscolor,
                        side: BorderSide(color: notifire.borderColor, width: 1),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text(
                        'Sí, eliminar usuario',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          color: notifire.getdarkscolor,
                          fontSize: 14,
                          height: 20 / 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
