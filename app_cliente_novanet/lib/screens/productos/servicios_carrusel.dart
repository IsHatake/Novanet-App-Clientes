import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../widgets/focus_carousel.dart';
import 'productos_icons.dart';
import 'productos_store.dart';
import 'productos_ui.dart';

/// Carousel of the customer's services in Mis servicios.
class ServiciosCarrusel extends StatelessWidget {
  final List<Map<String, dynamic>> services;
  const ServiciosCarrusel({Key? key, required this.services}) : super(key: key);

  @override
  Widget build(BuildContext context) => FocusCarousel(
        itemCount: services.length,
        itemBuilder: (context, i, collapse) =>
            ServiceCard(service: services[i], main: i == 0, collapse: collapse),
      );
}

/// One service: cover, location, references and installed products.
class ServiceCard extends StatelessWidget {
  final Map<String, dynamic> service;
  final bool main;

  /// 0 shows everything (focused card); 1 shows only the fixed top part
  /// that every blurred card has.
  final double collapse;

  /// Height of the content visible in a blurred card: cover, name and
  /// references.
  static const collapsedContentHeight = 176.0;
  const ServiceCard(
      {Key? key, required this.service, required this.main, this.collapse = 0})
      : super(key: key);

  String _capitalize(String s) => s
      .toLowerCase()
      .split(' ')
      .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
      .join(' ');

  Future<void> _openMap(BuildContext context) async {
    final geo = ProductosStore.text(service['fcGeolocalizacion']);
    final parts = geo.split(',');
    final lat = parts.isNotEmpty ? double.tryParse(parts[0].trim()) : null;
    final lng = parts.length > 1 ? double.tryParse(parts[1].trim()) : null;
    if (lat == null || lng == null) {
      showProductMessage(
          context, 'Este servicio no tiene ubicación registrada.',
          error: true);
      return;
    }
    final uri =
        Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      showProductMessage(context, 'No pudimos abrir el mapa.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    final products = ProductosStore.serviceProducts(service);
    final barrio = ProductosStore.text(service['fcBarrio']);
    final request = ProductosStore.text(service['fiIDSolicitud']);
    final account = ProductosStore.text(service['fcIDPrestamo']);
    final reference = [
      if (request.isNotEmpty) 'Solicitud $request',
      if (account.isNotEmpty) 'Cuenta $account',
    ].join(' · ');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.border, width: 1),
      ),
      child: CollapsiblePeek(
        collapsedHeight: collapsedContentHeight,
        collapse: collapse,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            height: 80,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: c.tile, borderRadius: BorderRadius.circular(16)),
            child: ProductIcon(PIcons.wifi, size: 48, color: c.accent),
          ),
          const SizedBox(height: 12),
          Row(children: [
            PTile(PIcons.wifi,
                color: c.accent, width: 44, height: 44, iconSize: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(main ? 'Servicio principal' : 'Servicio adicional',
                        style: pText(c.text,
                            size: 15,
                            weight: FontWeight.w700,
                            height: 22 / 15)),
                    if (barrio.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(_capitalize(barrio),
                          style: pText(c.muted, size: 12, height: 17 / 12)),
                    ],
                  ]),
            ),
            SizedBox(
              width: 36,
              height: 44,
              child: IconButton(
                tooltip: 'Ver ubicación del servicio',
                padding: EdgeInsets.zero,
                onPressed: () => _openMap(context),
                icon: ProductIcon(PIcons.mapPin, size: 20, color: c.accent),
              ),
            ),
          ]),
          if (reference.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(reference, style: pText(c.muted, size: 11, height: 16 / 11)),
          ],
          if (products.isEmpty) ...[
            const SizedBox(height: 12),
            Text('No hay equipos detallados para este servicio.',
                style: pText(c.muted, size: 12, height: 17 / 12)),
          ] else
            for (final p in products)
              PProductRow(
                compact: true,
                icon: PIcons.forProduct(ProductosStore.text(p['fcProducto']),
                    ProductosStore.productType(p)),
                name: ProductosStore.text(p['fcProducto'], 'Producto'),
                subtitle: [
                  ProductosStore.text(p['fcMarca']),
                  ProductosStore.text(p['TipoProducto'] ?? p['fcTipoProducto']),
                ].where((s) => s.isNotEmpty).join(' · '),
                actionIcon: PIcons.image,
                actionLabel: 'Ver producto',
                onAction: () => showProductImage(
                    context,
                    p['NombreArchivo']?.toString(),
                    ProductosStore.text(p['fcProducto'], 'Producto')),
              ),
        ]),
      ),
    );
  }
}
