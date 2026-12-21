import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../api.dart';

/// Result of sending the current cart.
class SendResult {
  final bool ok;
  final String message;
  const SendResult(this.ok, this.message);
}

/// Shared state for Mis servicios, Agregar productos and Mis solicitudes:
/// the customer's own products, the catalog, the current cart and the
/// history of requests. Uses the same endpoints as the previous screen.
class ProductosStore extends ChangeNotifier {
  static const itemsPerPage = 5;

  List<Map<String, dynamic>> services = [];
  List<Map<String, dynamic>> _catalog = [];
  List<Map<String, dynamic>> cart = [];
  List<Map<String, dynamic>> history = [];

  bool loadingServices = true;
  bool loadingCatalog = true;
  bool loadingHistory = true;
  bool servicesError = false;
  bool catalogError = false;
  bool sending = false;

  String query = '';
  int page = 0;

  // Detail of the request selected in Historial.
  Map<String, dynamic>? selectedRequest;
  List<Map<String, dynamic>> selectedDetails = [];
  bool loadingDetails = false;

  bool _disposed = false;

  Future<String> _accountId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('fiIDCuentaFamiliar') ?? '';
  }

  static List<Map<String, dynamic>> _list(dynamic value) {
    final decoded = value is String ? jsonDecode(value) : value;
    if (decoded is! List) return [];
    return decoded
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static String text(dynamic value, [String fallback = '']) {
    final t = value?.toString().trim() ?? '';
    return t.isEmpty || t == 'null' ? fallback : t;
  }

  /// Products bundled in a service (fcDetalles is a JSON string).
  static List<Map<String, dynamic>> serviceProducts(Map<String, dynamic> s) {
    try {
      return _list(s['fcDetalles']);
    } catch (_) {
      return [];
    }
  }

  /// Category shown under a product name.
  static String productType(Map<String, dynamic> p) => text(
      p['fcTipoProducto'] ?? p['TipoProducto'] ?? p['fcCategoria'],
      text(p['fcMarca']));

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> loadAll() =>
      Future.wait([loadServices(), loadCatalog(), loadHistory()]);

  Future<void> loadServices() async {
    loadingServices = true;
    servicesError = false;
    _notify();
    try {
      final id = await _accountId();
      final response = await http.get(Uri.parse(
          '${apiUrl}Servicio/Productos_ListaPorCliente?piIDSolicitud=$id'));
      if (response.statusCode != 200) throw Exception(response.statusCode);
      services = _list(response.body);
    } catch (e) {
      debugPrint('Error fetching productos propios: $e');
      services = [];
      servicesError = true;
    }
    loadingServices = false;
    _notify();
  }

  Future<void> loadCatalog() async {
    loadingCatalog = true;
    catalogError = false;
    _notify();
    try {
      final id = await _accountId();
      final response = await http.get(Uri.parse(
          '${apiUrl}Servicio/ProductosAsolicitud_ListaPorCliente?piIDSolicitud=$id'));
      if (response.statusCode != 200) throw Exception(response.statusCode);
      _catalog = _list(response.body);
    } catch (e) {
      debugPrint('Error fetching productos no adquiridos: $e');
      _catalog = [];
      catalogError = true;
    }
    loadingCatalog = false;
    _clampPage();
    _notify();
  }

  Future<void> loadHistory() async {
    loadingHistory = true;
    _notify();
    try {
      final id = await _accountId();
      final response = await http.get(Uri.parse(
          '${apiUrl}Servicio/Solicitudes_AdicionProducto_Listado?piIDSolicitud=$id'));
      if (response.statusCode == 200) history = _list(response.body);
    } catch (e) {
      debugPrint('Error fetching solicitudes hechas: $e');
      history = [];
    }
    loadingHistory = false;
    _notify();
  }

  // ---------------------------------------------------------------- catalog

  bool inCart(Map<String, dynamic> product) =>
      cart.any((c) => c['fiIDAdicionProduto'] == product['RowNum']);

  /// Catalog products not yet in the cart, filtered by the search text.
  List<Map<String, dynamic>> get available {
    final q = query.trim().toLowerCase();
    return _catalog
        .where((p) => !inCart(p))
        .where((p) => q.isEmpty || text(p['fcProducto']).toLowerCase().contains(q))
        .toList();
  }

  int get totalPages {
    final pages = (available.length / itemsPerPage).ceil();
    return pages < 1 ? 1 : pages;
  }

  List<Map<String, dynamic>> get pageItems {
    final items = available;
    final start = page * itemsPerPage;
    if (start >= items.length) return [];
    final end = start + itemsPerPage;
    return items.sublist(start, end > items.length ? items.length : end);
  }

  void _clampPage() {
    if (page > totalPages - 1) page = totalPages - 1;
    if (page < 0) page = 0;
  }

  void search(String value) {
    query = value;
    page = 0;
    _notify();
  }

  void nextPage() {
    if (page < totalPages - 1) {
      page++;
      _notify();
    }
  }

  void previousPage() {
    if (page > 0) {
      page--;
      _notify();
    }
  }

  // ------------------------------------------------------------------- cart

  void add(Map<String, dynamic> product) {
    if (inCart(product)) return;
    cart.add({
      'fiIDAdicionProduto': product['RowNum'],
      'fiIDProducto': product['fiIDProducto'],
      'fcProducto': product['fcProducto'],
      'NombreArchivo': product['NombreArchivo'],
      'fcMarca': product['fcMarca'],
      'fcTipoProducto': productType(product),
      'fiCantidad': 1,
    });
    _clampPage();
    _notify();
  }

  void remove(Map<String, dynamic> item) {
    cart.removeWhere((c) => c['fiIDAdicionProduto'] == item['fiIDAdicionProduto']);
    _notify();
  }

  Future<SendResult> send() async {
    if (cart.isEmpty || sending) {
      return const SendResult(false, 'Agrega al menos un producto.');
    }
    final id = await _accountId();
    final accountId = int.tryParse(id);
    if (accountId == null) {
      return const SendResult(false, 'No pudimos identificar tu cuenta.');
    }
    sending = true;
    _notify();
    try {
      final payload = jsonEncode({
        'fiIDSolicitud': accountId,
        'jsondetalles': cart
            .map((d) => {
                  'fiIDAdicionProduto': d['fiIDAdicionProduto'],
                  'fiIDProducto': d['fiIDProducto'],
                  'fiCantidad': d['fiCantidad'] ?? 1,
                })
            .toList(),
      });
      final response = await http.post(
        Uri.parse('${apiUrl}Servicio/SolicitudesAdicionProducto_Insertar'),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
        body: payload,
      );
      final decoded = jsonDecode(response.body);
      final message = decoded is Map ? text(decoded['message']) : '';
      if (response.statusCode == 200 && decoded is Map && decoded['code'] == 200) {
        cart.clear();
        sending = false;
        _notify();
        await Future.wait([loadHistory(), loadCatalog()]);
        return SendResult(true,
            message.isEmpty ? 'Tu solicitud fue enviada.' : message);
      }
      sending = false;
      _notify();
      return SendResult(false,
          message.isEmpty ? 'No pudimos enviar tu solicitud.' : message);
    } catch (e) {
      debugPrint('Error sending solicitud: $e');
      sending = false;
      _notify();
      return const SendResult(
          false, 'No pudimos enviar tu solicitud. Revisa tu conexión.');
    }
  }

  // ---------------------------------------------------------------- history

  Future<void> openRequest(Map<String, dynamic> request) async {
    if (selectedRequest != null &&
        selectedRequest!['fiIDAdicionProduto'] == request['fiIDAdicionProduto']) {
      closeRequest();
      return;
    }
    selectedRequest = request;
    selectedDetails = [];
    loadingDetails = true;
    _notify();
    try {
      final response = await http.get(Uri.parse(
          '${apiUrl}Servicio/Solicitudes_AdicionProducto_Detalles?piIDAdicionProducto=${request['fiIDAdicionProduto']}'));
      if (selectedRequest != request) return;
      if (response.statusCode == 200) selectedDetails = _list(response.body);
    } catch (e) {
      debugPrint('Error fetching solicitud detalles: $e');
    }
    if (selectedRequest == request) {
      loadingDetails = false;
      _notify();
    }
  }

  void closeRequest() {
    selectedRequest = null;
    selectedDetails = [];
    loadingDetails = false;
    _notify();
  }
}
