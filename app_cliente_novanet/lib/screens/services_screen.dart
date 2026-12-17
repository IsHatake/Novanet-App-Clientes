// ignore_for_file: camel_case_types, file_names
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'productos/productos_catalogo_screen.dart';
import 'productos/productos_icons.dart';
import 'productos/productos_solicitudes_screen.dart';
import 'productos/productos_store.dart';
import 'productos/productos_ui.dart';
import 'productos/servicios_carrusel.dart';

/// Mis servicios: the customer's services and installed products, with the
/// entry points to add products and to see their requests.
///
/// Keeps the previous constructor so the existing callers (home and the
/// product ads) keep working. When [productoBuscado] is set, the catalog
/// opens right away with that search.
class AddServices_Screen extends StatefulWidget {
  final String title;
  final bool fbprincipal;
  final String productoBuscado;

  /// Only for previews and tests: uses this data instead of the API.
  final ProductosStore? store;
  const AddServices_Screen(this.title,
      {Key? key,
      required this.fbprincipal,
      required this.productoBuscado,
      this.store})
      : super(key: key);

  @override
  State<AddServices_Screen> createState() => _AddServices_ScreenState();
}

class _AddServices_ScreenState extends State<AddServices_Screen> {
  late final ProductosStore _store = widget.store ?? ProductosStore();

  @override
  void initState() {
    super.initState();
    if (widget.store == null) _store.loadAll();
    final query = widget.productoBuscado.trim();
    if (query.isNotEmpty && widget.fbprincipal) {
      _store.search(query);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openCatalog();
      });
    }
  }

  @override
  void dispose() {
    if (widget.store == null) _store.dispose();
    super.dispose();
  }

  void _openCatalog() => openProductCatalog(context, _store,
      fbprincipal: widget.fbprincipal);

  void _openRequests({required bool history}) => openProductRequests(
      context, _store,
      fbprincipal: widget.fbprincipal, history: history);

  @override
  Widget build(BuildContext context) =>
      ChangeNotifierProvider<ProductosStore>.value(
        value: _store,
        child: Builder(builder: _buildPage),
      );

  Widget _buildPage(BuildContext context) {
    final c = PColors.of(context);
    final store = context.watch<ProductosStore>();
    return PScaffold(
      title: 'Mis servicios',
      onBag: widget.fbprincipal
          ? () => _openRequests(history: store.cart.isEmpty)
          : null,
      bagCount: store.cart.length,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        const PIntro('Todo para tu hogar.',
            'Administra tus equipos y amplía tu experiencia.'),
        const SizedBox(height: 24),
        if (store.loadingServices)
          const PLoading()
        else if (store.servicesError)
          PEmpty(
            icon: PIcons.wifi,
            title: 'No pudimos cargar tus servicios.',
            message: 'Revisa tu conexión y vuelve a intentarlo.',
            actionLabel: 'Reintentar',
            onAction: store.loadServices,
          )
        else if (store.services.isEmpty)
          const PEmpty(
            icon: PIcons.wifi,
            title: 'Todavía no hay servicios.',
            message: 'Aquí verás tus servicios y los equipos instalados.',
          )
        else
          ServiciosCarrusel(services: store.services),
        const SizedBox(height: 24),
        Row(children: [
          ProductIcon(PIcons.info, size: 16, color: c.muted),
          const SizedBox(width: 8),
          Expanded(
              child: Text('Productos asociados a tu cuenta familiar.',
                  style: pText(c.muted, size: 12, height: 17 / 12))),
        ]),
        if (widget.fbprincipal) ...[
          const SizedBox(height: 24),
          PCard(
            padding: const EdgeInsets.all(20),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProductIcon(PIcons.packagePlus, size: 28, color: c.accent),
                  const SizedBox(height: 14),
                  Text('Tu hogar puede hacer más.',
                      style: pText(c.text,
                          size: 20, weight: FontWeight.w700, height: 29 / 20)),
                  const SizedBox(height: 14),
                  Text(
                      'Explora productos y reúne lo que necesitas en una sola solicitud.',
                      style: pText(c.muted, size: 13, height: 19 / 13)),
                  const SizedBox(height: 14),
                  PPrimaryButton(
                      icon: PIcons.plus,
                      label: 'Explorar productos',
                      onTap: _openCatalog),
                ]),
          ),
        ],
        const SizedBox(height: 24),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openRequests(history: true),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              ProductIcon(PIcons.history, size: 20, color: c.muted),
              const SizedBox(width: 12),
              Expanded(
                  child: Text('Mis solicitudes',
                      style: pText(c.text,
                          size: 14, weight: FontWeight.w600, height: 20 / 14))),
              ProductIcon(PIcons.chevronRight, size: 18, color: c.muted),
            ]),
          ),
        ),
      ],
    );
  }
}
