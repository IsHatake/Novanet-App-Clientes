import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'productos_catalogo_screen.dart';
import 'productos_icons.dart';
import 'productos_store.dart';
import 'productos_ui.dart';

/// Opens Mis solicitudes sharing [store] with the caller.
Future<void> openProductRequests(BuildContext context, ProductosStore store,
    {required bool fbprincipal,
    required bool history,
    bool fromCatalog = false}) {
  return Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => ChangeNotifierProvider<ProductosStore>.value(
              value: store,
              child: ProductosSolicitudesScreen(
                  fbprincipal: fbprincipal,
                  initialHistory: history,
                  fromCatalog: fromCatalog))));
}

/// Mis solicitudes: the current cart and the history of sent requests.
class ProductosSolicitudesScreen extends StatefulWidget {
  final bool fbprincipal;
  final bool initialHistory;
  final bool fromCatalog;
  const ProductosSolicitudesScreen(
      {Key? key,
      required this.fbprincipal,
      this.initialHistory = false,
      this.fromCatalog = false})
      : super(key: key);

  @override
  State<ProductosSolicitudesScreen> createState() =>
      _ProductosSolicitudesScreenState();
}

class _ProductosSolicitudesScreenState
    extends State<ProductosSolicitudesScreen> {
  late bool _history = widget.initialHistory || !widget.fbprincipal;

  void _keepAdding() {
    final store = context.read<ProductosStore>();
    if (widget.fromCatalog) {
      Navigator.pop(context);
    } else {
      openProductCatalog(context, store,
          fbprincipal: widget.fbprincipal, replace: true);
    }
  }

  Future<void> _send() async {
    final store = context.read<ProductosStore>();
    final result = await store.send();
    if (!mounted) return;
    showProductMessage(context, result.message, error: !result.ok);
    if (result.ok) setState(() => _history = true);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ProductosStore>();
    return PScaffold(
      title: 'Mis solicitudes',
      onBag: widget.fbprincipal
          ? () => setState(() => _history = false)
          : null,
      bagCount: store.cart.length,
      children: [
        _history
            ? const PIntro('Tus solicitudes.',
                'Consulta lo que has solicitado para tu hogar.')
            : const PIntro('Un paso más.',
                'Revisa los productos antes de enviar tu solicitud.'),
        const SizedBox(height: 24),
        if (widget.fbprincipal) ...[
          _Tabs(
            history: _history,
            cartCount: store.cart.length,
            onChanged: (h) => setState(() => _history = h),
          ),
          const SizedBox(height: 24),
        ],
        ...(_history ? _historyTab(context, store) : _cartTab(context, store)),
      ],
    );
  }

  List<Widget> _cartTab(BuildContext context, ProductosStore store) {
    final c = PColors.of(context);
    if (store.cart.isEmpty) {
      return [
        PEmpty(
          icon: PIcons.bag,
          title: 'Tu carrito está vacío.',
          message:
              'Agrega productos desde el catálogo y envíalos en una sola solicitud.',
        ),
        const SizedBox(height: 24),
        PPrimaryButton(
            icon: PIcons.plus, label: 'Explorar productos', onTap: _keepAdding),
      ];
    }
    final count = store.cart.length;
    return [
      Text(
          count == 1
              ? '1 producto seleccionado'
              : '$count productos seleccionados',
          style: pText(c.text, size: 15, weight: FontWeight.w700, height: 22 / 15)),
      const SizedBox(height: 8),
      for (final item in store.cart)
        PProductRow(
          icon: PIcons.forProduct(ProductosStore.text(item['fcProducto']),
              ProductosStore.text(item['fcTipoProducto'])),
          name: ProductosStore.text(item['fcProducto'], 'Producto'),
          subtitle: 'Cantidad: ${item['fiCantidad'] ?? 1}',
          actionIcon: PIcons.trash,
          actionLabel: 'Quitar producto',
          onTap: () => showProductImage(context, item['NombreArchivo']?.toString(),
              ProductosStore.text(item['fcProducto'], 'Producto')),
          onAction: store.sending ? null : () => store.remove(item),
        ),
      const SizedBox(height: 24),
      PCard(
        radius: 18,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ProductIcon(PIcons.clipboard, size: 24, color: c.accent),
          const SizedBox(height: 10),
          Text('Tu solicitud, en un solo lugar.',
              style: pText(c.text,
                  size: 16, weight: FontWeight.w700, height: 23 / 16)),
          const SizedBox(height: 10),
          Text(
              'Al enviarla, podrás consultar los productos solicitados desde el historial.',
              style: pText(c.muted, size: 13, height: 19 / 13)),
        ]),
      ),
      const SizedBox(height: 24),
      PPrimaryButton(
        icon: PIcons.send,
        label: 'Enviar solicitud · ${pCount(count)}',
        loading: store.sending,
        onTap: _send,
      ),
      const SizedBox(height: 14),
      PTextLink('Seguir agregando productos', onTap: _keepAdding),
    ];
  }

  List<Widget> _historyTab(BuildContext context, ProductosStore store) {
    if (store.loadingHistory && store.history.isEmpty) {
      return const [PLoading()];
    }
    if (store.history.isEmpty) {
      return [
        PEmpty(
          icon: PIcons.receipt,
          title: 'Todavía no tienes solicitudes.',
          message: 'Cuando envíes una solicitud de productos, aparecerá aquí.',
          actionLabel: widget.fbprincipal ? 'Explorar productos' : null,
          onAction: widget.fbprincipal ? _keepAdding : null,
        ),
      ];
    }
    final selected = store.selectedRequest;
    return [
      for (final r in store.history)
        PProductRow(
          icon: PIcons.receipt,
          name: 'Solicitud #${ProductosStore.text(r['fiIDAdicionProduto'])}',
          subtitle: pDate(r['fdFechadeSolicitud']),
          actionIcon: PIcons.chevronRight,
          actionLabel: 'Ver solicitud',
          onTap: () => store.openRequest(r),
          onAction: () => store.openRequest(r),
        ),
      if (selected != null) ...[
        const SizedBox(height: 24),
        _RequestDetail(store: store, request: selected),
      ],
    ];
  }
}

class _Tabs extends StatelessWidget {
  final bool history;
  final int cartCount;
  final ValueChanged<bool> onChanged;
  const _Tabs(
      {Key? key,
      required this.history,
      required this.cartCount,
      required this.onChanged})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    Widget tab(String label, bool value) {
      final active = value == history;
      return Expanded(
        child: Semantics(
          selected: active,
          button: true,
          child: Material(
            color: active ? c.tile : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onChanged(value),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                child: Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: pText(active ? c.text : c.muted,
                        size: 13,
                        weight: active ? FontWeight.w700 : FontWeight.w400)),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
          color: c.surface, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        tab('Carrito actual', false),
        const SizedBox(width: 4),
        tab('Historial', true),
      ]),
    );
  }
}

class _RequestDetail extends StatelessWidget {
  final ProductosStore store;
  final Map<String, dynamic> request;
  const _RequestDetail({Key? key, required this.store, required this.request})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    final details = store.selectedDetails;
    final date = pDate(request['fdFechadeSolicitud']);
    return PCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(
                  'Solicitud #${ProductosStore.text(request['fiIDAdicionProduto'])}',
                  style: pText(c.text,
                      size: 16, weight: FontWeight.w700, height: 23 / 16))),
          SizedBox(
            width: 36,
            height: 36,
            child: IconButton(
              tooltip: 'Cerrar detalle',
              padding: EdgeInsets.zero,
              onPressed: store.closeRequest,
              icon: ProductIcon(PIcons.close, size: 18, color: c.muted),
            ),
          ),
        ]),
        const SizedBox(height: 4),
        Text(store.loadingDetails ? date : '$date · ${pCount(details.length)}',
            style: pText(c.muted, size: 12, height: 17 / 12)),
        if (store.loadingDetails)
          const PLoading()
        else if (details.isEmpty) ...[
          const SizedBox(height: 16),
          Text('No pudimos cargar los productos de esta solicitud.',
              style: pText(c.muted, size: 12, height: 17 / 12)),
        ] else
          for (final d in details)
            PProductRow(
              icon: PIcons.forProduct(ProductosStore.text(d['fcProducto']),
                  ProductosStore.productType(d)),
              name: ProductosStore.text(d['fcProducto'], 'Producto'),
              subtitle: [
                ProductosStore.productType(d),
                'Cantidad: ${ProductosStore.text(d['fiCantidad'], '1')}',
              ].where((s) => s.isNotEmpty).join(' · '),
              actionIcon: PIcons.image,
              actionLabel: 'Ver producto',
              onAction: () => showProductImage(context,
                  d['NombreArchivo']?.toString(),
                  ProductosStore.text(d['fcProducto'], 'Producto')),
            ),
      ]),
    );
  }
}
