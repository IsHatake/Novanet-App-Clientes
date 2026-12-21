import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'productos_icons.dart';
import 'productos_solicitudes_screen.dart';
import 'productos_store.dart';
import 'productos_ui.dart';

/// Opens Agregar productos sharing [store] with the caller.
Future<void> openProductCatalog(BuildContext context, ProductosStore store,
        {required bool fbprincipal, bool replace = false}) {
  final route = MaterialPageRoute<void>(
      builder: (_) => ChangeNotifierProvider<ProductosStore>.value(
          value: store,
          child: ProductosCatalogoScreen(fbprincipal: fbprincipal)));
  return replace
      ? Navigator.pushReplacement(context, route)
      : Navigator.push(context, route);
}

/// Agregar productos: searchable, paged catalog that fills the cart.
class ProductosCatalogoScreen extends StatefulWidget {
  final bool fbprincipal;
  const ProductosCatalogoScreen({Key? key, required this.fbprincipal})
      : super(key: key);

  @override
  State<ProductosCatalogoScreen> createState() =>
      _ProductosCatalogoScreenState();
}

class _ProductosCatalogoScreenState extends State<ProductosCatalogoScreen> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: context.read<ProductosStore>().query);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openRequests() => openProductRequests(
      context, context.read<ProductosStore>(),
      fbprincipal: widget.fbprincipal, history: false, fromCatalog: true);

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    final store = context.watch<ProductosStore>();
    final available = store.available;
    final count = store.cart.length;
    return PScaffold(
      title: 'Agregar productos',
      onBag: _openRequests,
      bagCount: count,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        const PIntro('Más posibilidades.',
            'Encuentra el próximo complemento para tu hogar.'),
        const SizedBox(height: 22),
        TextField(
          controller: _search,
          onChanged: store.search,
          textInputAction: TextInputAction.search,
          style: pText(c.text, size: 14, height: 20 / 14),
          cursorColor: c.accent,
          decoration: InputDecoration(
            hintText: 'Buscar productos…',
            hintStyle: pText(c.muted, size: 14, height: 20 / 14),
            filled: true,
            fillColor: c.surface,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 15),
            prefixIcon: Padding(
              padding: const EdgeInsets.only(left: 15, right: 12),
              child: ProductIcon(PIcons.search, size: 20, color: c.muted),
            ),
            prefixIconConstraints: const BoxConstraints(minWidth: 47),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Borrar búsqueda',
                    onPressed: () {
                      _search.clear();
                      store.search('');
                    },
                    icon: ProductIcon(PIcons.close, size: 18, color: c.muted)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: c.border)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: c.accent, width: 1.5)),
          ),
        ),
        const SizedBox(height: 22),
        Row(children: [
          ProductIcon(PIcons.bag, size: 18, color: c.accent),
          const SizedBox(width: 10),
          Expanded(
              child: Text(
                  'Agrega tus productos y revisa la solicitud antes de enviarla.',
                  style: pText(c.muted, size: 12, height: 17 / 12))),
        ]),
        const SizedBox(height: 22),
        Row(children: [
          Expanded(
              child: Text(
                  store.query.trim().isEmpty ? 'Productos sugeridos' : 'Resultados',
                  style: pText(c.text,
                      size: 16, weight: FontWeight.w700, height: 23 / 16))),
          if (!store.loadingCatalog)
            Text(
                available.length == 1
                    ? '1 disponible'
                    : '${available.length} disponibles',
                style: pText(c.muted, size: 11)),
        ]),
        if (store.loadingCatalog)
          const PLoading()
        else if (store.catalogError) ...[
          const SizedBox(height: 16),
          PEmpty(
            icon: PIcons.package,
            title: 'No pudimos cargar los productos.',
            message: 'Revisa tu conexión y vuelve a intentarlo.',
            actionLabel: 'Reintentar',
            onAction: store.loadCatalog,
          ),
        ] else if (available.isEmpty) ...[
          const SizedBox(height: 16),
          PEmpty(
            icon: PIcons.search,
            title: store.query.trim().isEmpty
                ? 'Ya tienes todo en tu solicitud.'
                : 'No encontramos productos.',
            message: store.query.trim().isEmpty
                ? 'Revisa tu carrito para enviar la solicitud.'
                : 'Prueba con otro nombre o borra la búsqueda.',
          ),
        ] else ...[
          for (final p in store.pageItems)
            PProductRow(
              icon: PIcons.forProduct(ProductosStore.text(p['fcProducto']),
                  ProductosStore.productType(p)),
              name: ProductosStore.text(p['fcProducto'], 'Producto'),
              subtitle: ProductosStore.productType(p),
              actionIcon: PIcons.plus,
              actionLabel: 'Agregar producto',
              onTap: () => showProductImage(context,
                  p['NombreArchivo']?.toString(),
                  ProductosStore.text(p['fcProducto'], 'Producto')),
              onAction: widget.fbprincipal
                  ? () {
                      store.add(p);
                      showProductMessage(context,
                          '${ProductosStore.text(p['fcProducto'], 'Producto')} se agregó a tu solicitud.');
                    }
                  : null,
            ),
          if (store.totalPages > 1) ...[
            const SizedBox(height: 10),
            Row(children: [
              IconButton(
                tooltip: 'Página anterior',
                onPressed: store.page > 0 ? store.previousPage : null,
                icon: ProductIcon(PIcons.chevronLeft,
                    size: 20,
                    color: store.page > 0 ? c.accent : c.muted),
              ),
              Expanded(
                  child: Text('Página ${store.page + 1} de ${store.totalPages}',
                      textAlign: TextAlign.center,
                      style: pText(c.muted, size: 12))),
              IconButton(
                tooltip: 'Página siguiente',
                onPressed:
                    store.page < store.totalPages - 1 ? store.nextPage : null,
                icon: ProductIcon(PIcons.chevronRight,
                    size: 20,
                    color: store.page < store.totalPages - 1
                        ? c.accent
                        : c.muted),
              ),
            ]),
          ],
        ],
        const SizedBox(height: 22),
        PPrimaryButton(
          icon: PIcons.bag,
          label: count == 0
              ? 'Ver solicitud'
              : 'Ver solicitud · ${pCount(count)}',
          onTap: _openRequests,
        ),
      ],
    );
  }
}
