import '../home/home_reference_icons.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../home/home_components.dart';

class PagosPage extends StatefulWidget {
  const PagosPage({Key? key}) : super(key: key);
  @override
  State<PagosPage> createState() => _PagosPageState();
}

class _PagosPageState extends State<PagosPage> {
  List<Map<String, dynamic>> _payments = [];
  String _period = 'all';
  int _page = 0;
  bool _loading = true;
  bool _error = false;
  static const _pageSize = 5;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = homeList(prefs.getString('datalogin[4]') ?? '[]');
      if (mounted) {
        setState(() {
          _payments = data;
          _page = 0;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _filtered {
    if (_period == 'all') return _payments;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1)
        .subtract(Duration(days: _period == '3' ? 90 : 180));
    return _payments.where((p) {
      final d = homeDate(p['fdFechaTransaccion']);
      return d != null && !d.isBefore(start);
    }).toList();
  }

  Future<void> _invoice(Map<String, dynamic> payment) async {
    final id = payment['fiIDTransaccion']?.toString() ?? '';
    if (id.isEmpty) {
      _message('La factura no está disponible.');
      return;
    }
    try {
      if (!await launchUrl(Uri.parse('https://ptdto.com/dt/fac.aspx?$id')) &&
          mounted) {
        _message('No se pudo abrir la factura.');
      }
    } catch (_) {
      if (mounted) _message('No se pudo abrir la factura.');
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    final data = _filtered;
    final pages = (data.length / _pageSize).ceil();
    final page = pages == 0 ? 0 : _page.clamp(0, pages - 1);
    final visible = data.skip(page * _pageSize).take(_pageSize).toList();
    final filter = Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(color: c.border),
            borderRadius: BorderRadius.circular(99)),
        child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
                value: _period,
                dropdownColor: c.surface,
                icon: HomeIcon(Icons.expand_more, color: c.link, size: 17),
                style: homeText(c, size: 12, weight: FontWeight.w700),
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _period = v;
                      _page = 0;
                    });
                  }
                },
                items: const [
              DropdownMenuItem(value: 'all', child: Text('Todos')),
              DropdownMenuItem(value: '3', child: Text('Últimos 3 meses')),
              DropdownMenuItem(value: '6', child: Text('Últimos 6 meses'))
            ])));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (context, box) {
        final title = Text('Historial de pagos', style: homeTitle(c, size: 22));
        if (box.maxWidth < 330 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [title, const SizedBox(height: 12), filter]);
        }
        return Row(children: [
          Expanded(child: title),
          const SizedBox(width: 8),
          filter
        ]);
      }),
      const SizedBox(height: 16),
      if (_loading)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
                child: CircularProgressIndicator(color: HomeColors.orange)))
      else if (_error)
        HomeEmptyState(
            title: 'No pudimos cargar los pagos.',
            message: 'Vuelve a intentarlo para consultar tu historial.',
            onRetry: _load)
      else if (visible.isEmpty)
        const HomeEmptyState(
            title: 'Sin pagos en este período.',
            message: 'Aquí aparecerán tus pagos y sus facturas.')
      else ...[
        HomePanel(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Column(children: [
              for (var i = 0; i < visible.length; i++) ...[
                HomePaymentRow(
                    payment: visible[i],
                    onInvoice: () => _invoice(visible[i]),
                    grouped: true),
                if (i < visible.length - 1) Divider(color: c.border, height: 1),
              ],
            ])),
        if (pages > 1)
          Padding(
              padding: const EdgeInsets.only(top: 16),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton(
                    tooltip: 'Página anterior',
                    onPressed: page > 0
                        ? () => setState(() => _page = page - 1)
                        : null,
                    style: IconButton.styleFrom(
                        backgroundColor: c.surface,
                        foregroundColor: c.text,
                        shape: const CircleBorder(),
                        minimumSize: const Size(40, 40)),
                    icon: const HomeIcon(Icons.chevron_left)),
                const SizedBox(width: 12),
                Flexible(
                    child: Text('Página ${page + 1} de $pages',
                        textAlign: TextAlign.center,
                        style: homeText(c, size: 13, color: c.muted))),
                const SizedBox(width: 12),
                IconButton(
                    tooltip: 'Página siguiente',
                    onPressed: page + 1 < pages
                        ? () => setState(() => _page = page + 1)
                        : null,
                    style: IconButton.styleFrom(
                        backgroundColor: HomeColors.orange,
                        foregroundColor: HomeColors.ink,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        minimumSize: const Size(40, 40)),
                    icon: const HomeIcon(Icons.chevron_right)),
              ])),
      ],
    ]);
  }
}
