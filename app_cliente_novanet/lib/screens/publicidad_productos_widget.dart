import '../home/home_reference_icons.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'package:app_cliente_novanet/api.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../home/home_components.dart';
import 'services_screen.dart';

class AdItem {
  final String imageUrl;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  const AdItem(
      {required this.imageUrl,
      required this.title,
      required this.subtitle,
      this.onTap});
}

class PublicidadProductosWidget extends StatefulWidget {
  final double? cardSize;
  final EdgeInsetsGeometry padding;
  final double spacing;
  final bool showTitles;
  final Color? titleColor;
  final String title;
  final bool fbprincipal;
  const PublicidadProductosWidget(
      {Key? key,
      this.cardSize,
      this.padding = EdgeInsets.zero,
      this.spacing = 12,
      this.showTitles = true,
      this.titleColor,
      this.title = 'Cosas que te pueden interesar',
      this.fbprincipal = true})
      : super(key: key);
  @override
  State<PublicidadProductosWidget> createState() =>
      _PublicidadProductosWidgetState();
}

class _PublicidadProductosWidgetState extends State<PublicidadProductosWidget> {
  List<AdItem> _products = [];
  bool _loading = true;
  bool _error = false;
  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final requestId = prefs.getString('fiIDCuentaFamiliar') ?? '';
      final response = await http.get(
          Uri.parse('${apiUrl}Servicio/ProductosAsolicitud_ListaPorCliente')
              .replace(queryParameters: {'piIDSolicitud': requestId}));
      if (response.statusCode != 200) {
        throw const FormatException('Products unavailable');
      }
      final data = jsonDecode(response.body);
      if (data is! List) throw const FormatException('Invalid product list');
      final products = data
          .whereType<Map>()
          .where((item) => item['fbPrioridadVisualizacion'] == true)
          .map((item) => AdItem(
              imageUrl: item['NombreArchivo']?.toString() ?? '',
              title: homeValue(item['fcProducto'], fallback: 'Producto'),
              subtitle: '',
              onTap: () {
                if (!mounted) return;
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => AddServices_Screen('Servicios',
                            fbprincipal: widget.fbprincipal,
                            productoBuscado:
                                item['fcProducto']?.toString() ?? '')));
              }))
          .toList();
      if (mounted) setState(() => _products = products);
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HomeSectionHeading(
          title: widget.title,
          onViewAll: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => AddServices_Screen('Servicios',
                      fbprincipal: widget.fbprincipal, productoBuscado: '')))),
      const SizedBox(height: 14),
      if (_loading)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
                child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        color: HomeColors.orange, strokeWidth: 2))))
      else if (_error)
        HomeEmptyState(
            title: 'No pudimos cargar los destacados.',
            message:
                'Puedes seguir usando tus servicios o volver a intentarlo.',
            onRetry: _loadProducts)
      else if (_products.isEmpty)
        const HomeEmptyState(
            title: 'No hay productos destacados por ahora.',
            message: 'Encuentra más opciones en Servicios.')
      else
        HomeProductCarousel(
            items: _products,
            spacing: widget.spacing,
            padding: widget.padding,
            preferredWidth: widget.cardSize,
            showTitles: widget.showTitles),
    ]);
  }
}

class HomeProductCarousel extends StatelessWidget {
  final List<AdItem> items;
  final double spacing;
  final EdgeInsetsGeometry padding;
  final double? preferredWidth;
  final bool showTitles;
  const HomeProductCarousel(
      {Key? key,
      required this.items,
      this.spacing = 12,
      this.padding = EdgeInsets.zero,
      this.preferredWidth,
      this.showTitles = true})
      : super(key: key);
  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    final style = homeText(c, size: 13, weight: FontWeight.w600);
    return LayoutBuilder(builder: (context, box) {
      final resolvedPadding = padding.resolve(Directionality.of(context));
      final available = box.maxWidth - resolvedPadding.horizontal;
      final minWidth =
          MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 200.0 : 148.0;
      final width = (preferredWidth ?? (available - spacing) / 2)
          .clamp(minWidth, 240.0)
          .toDouble();
      final imageHeight = width * 0.78;
      double captionHeight = 0;
      if (showTitles) {
        for (final item in items) {
          final text = TextPainter(
              text: TextSpan(text: item.title, style: style),
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context))
            ..layout(maxWidth: math.max(1, width - 30 - 23));
          captionHeight =
              math.max(captionHeight, math.max(18, text.height) + 24);
          text.dispose();
        }
      }
      return SizedBox(
          height: imageHeight + captionHeight + 2 + resolvedPadding.vertical,
          child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: padding,
              itemCount: items.length,
              separatorBuilder: (_, __) => SizedBox(width: spacing),
              itemBuilder: (context, index) {
                final item = items[index];
                return SizedBox(
                    width: width,
                    child: Material(
                      color: c.surface,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                          side: BorderSide.none),
                      child: InkWell(
                          onTap: item.onTap,
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(
                                    height: imageHeight,
                                    child: item.imageUrl.isEmpty
                                        ? _placeholder(c)
                                        : Image.network(item.imageUrl,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                _placeholder(c),
                                            loadingBuilder:
                                                (_, child, progress) =>
                                                    progress == null
                                                        ? child
                                                        : _placeholder(c))),
                                if (showTitles)
                                  Expanded(
                                      child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 12),
                                          child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                    child: Text(item.title,
                                                        style: style)),
                                                const SizedBox(width: 8),
                                                HomeIcon(Icons.north_east,
                                                    size: 15, color: c.link)
                                              ]))),
                              ])),
                    ));
              }));
    });
  }

  Widget _placeholder(HomeColors c) => ColoredBox(
      color: c.background,
      child: Center(
          child: HomeIcon(Icons.devices_other_outlined,
              size: 44, color: c.muted)));
}
