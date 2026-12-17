import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/colornotifire.dart';
import 'notification_icons.dart';

class _Notice {
  final String id;
  final String message;
  final DateTime sent;
  _Notice(Map<String, dynamic> data)
      : id = data['fiIDNotificacion'].toString(),
        message = data['fcNotificacion'] as String,
        sent = DateTime.parse(data['fdFechaEnvio']).toLocal();

  String time({bool seconds = false}) {
    final hour = DateFormat(seconds ? 'h:mm:ss' : 'h:mm', 'en_US').format(sent);
    return '$hour ${sent.hour < 12 ? 'a. m.' : 'p. m.'}';
  }

  String get timestamp =>
      "${DateFormat('dd/MM/yyyy', 'en_US').format(sent)} · ${time(seconds: true)}";
}

class Notificationindex extends StatefulWidget {
  final String title;
  final http.Client? client;
  const Notificationindex(this.title, {Key? key, this.client})
      : super(key: key);
  @override
  State<Notificationindex> createState() => _NotificationindexState();
}

class _NotificationindexState extends State<Notificationindex> {
  late final http.Client _client = widget.client ?? http.Client();
  late ColorNotifire colors;
  final _items = <_Notice>[];
  final _deleting = <String>{};
  bool _loading = false, _error = false;
  String? _revealed;
  double _drag = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (widget.client == null) _client.close();
    super.dispose();
  }

  Future<dynamic> _request(
      String action, Map<String, String> parameters) async {
    final uri = Uri.https(
        'api.novanetgroup.com', '/api/Novanet/Usuario/$action', parameters);
    final response =
        await _client.get(uri).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw const FormatException();
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    if (body['success'] == false) throw const FormatException();
    return body['data'];
  }

  Future<void> _load() async {
    if (_loading || _deleting.isNotEmpty) return;
    setState(() {
      _loading = true;
      _error = false;
      _revealed = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final account = prefs.getString('fiIDCuentaFamiliar');
      if (account == null || account.isEmpty) throw const FormatException();
      final data =
          await _request('Notificaciones', {'fiIDEquifax': account}) as List;
      final notices = data
          .where((n) => n['fbVisibilidad'] != false)
          .map((n) => _Notice(n))
          .toList()
        ..sort((a, b) => b.sent.compareTo(a.sent));
      if (!mounted) return;
      _items
        ..clear()
        ..addAll(notices);
    } catch (_) {
      _error = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _delete(_Notice notice) async {
    if (_loading || _deleting.contains(notice.id)) return;
    setState(() {
      _revealed = null;
      _deleting.add(notice.id);
    });
    try {
      final result = await _request('Notificaciones_By_Cliente_Eliminar',
          {'piIDNotificacion': notice.id});
      if (result is Map && result['codeStatus'] is int) {
        final code = result['codeStatus'] as int;
        if (code < 0 || code >= 400) throw const FormatException();
      }
      if (mounted) _items.remove(notice);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'No pudimos eliminar la notificación. Inténtalo de nuevo.')));
      }
    } finally {
      if (mounted) setState(() => _deleting.remove(notice.id));
    }
  }

  TextStyle _text(double size,
          {FontWeight weight = FontWeight.w400,
          Color? color,
          double height = 1.45}) =>
      GoogleFonts.inter(
          fontSize: size,
          fontWeight: weight,
          height: height,
          color: color ?? colors.textColor);

  TextStyle _title({double size = 25}) => GoogleFonts.manrope(
      fontSize: size,
      height: 1.36,
      letterSpacing: size == 28 ? -0.8 : 0,
      fontWeight: FontWeight.w800,
      color: colors.textColor);

  Widget _button(String label, VoidCallback onPressed) => FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
          backgroundColor: colors.accentColor,
          minimumSize: const Size(0, 48),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      child: Text(label,
          style: _text(14,
              weight: FontWeight.w600, color: const Color(0xff1c1c1c))));

  @override
  Widget build(BuildContext context) {
    colors = context.watch<ColorNotifire>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
        value: colors.isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
            backgroundColor: colors.backgroundColor,
            body: SafeArea(
                child: Column(children: [
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: Row(children: [
                    IconButton(
                        tooltip: 'Volver',
                        onPressed: () => Navigator.maybePop(context),
                        icon: NoticeIcon('arrow-left', 22, colors.textColor)),
                    Expanded(
                        child: Text(widget.title,
                            style: _text(17, weight: FontWeight.w700))),
                    IconButton(
                        tooltip: 'Actualizar notificaciones',
                        onPressed:
                            _loading || _deleting.isNotEmpty ? null : _load,
                        icon: NoticeIcon(
                            'refresh-cw', 20, colors.secondaryTextColor))
                  ])),
              Expanded(
                  child: Center(
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 620),
                          child: _loading || _error || _items.isEmpty
                              ? _status()
                              : _inbox())))
            ]))));
  }

  Widget _status() {
    final title = _loading
        ? 'Cargando tus mensajes…'
        : _error
            ? 'No pudimos cargar tus avisos'
            : 'Sin notificaciones por ahora';
    final description = _loading
        ? 'Estamos consultando las notificaciones de tu cuenta.'
        : _error
            ? 'Revisa tu conexión e intenta nuevamente.'
            : 'Los avisos de tu cuenta aparecerán aquí.';
    const gap = SizedBox(height: 20);
    return SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                      child: Container(
                          width: 76,
                          height: 76,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: colors.getpurplcolor,
                              borderRadius: BorderRadius.circular(24)),
                          child: _loading
                              ? SizedBox.square(
                                  dimension: 25,
                                  child: CircularProgressIndicator(
                                      strokeCap: StrokeCap.round,
                                      strokeWidth: 3,
                                      color: colors.linkColor))
                              : NoticeIcon(_error ? 'wifi-off' : 'bell', 32,
                                  colors.linkColor))),
                  gap,
                  Semantics(
                      liveRegion: true,
                      child: Text(title,
                          textAlign: TextAlign.center, style: _title())),
                  gap,
                  Text(description,
                      textAlign: TextAlign.center,
                      style: _text(14, color: colors.secondaryTextColor)),
                  if (!_loading) ...[
                    gap,
                    _button(_error ? 'Reintentar' : 'Actualizar', _load)
                  ]
                ])));
  }

  Widget _inbox() {
    final groups = <DateTime, List<_Notice>>{};
    for (final item in _items) {
      (groups[DateUtils.dateOnly(item.sent)] ??= []).add(item);
    }
    final days = groups.entries.toList();
    const gap = SizedBox(height: 24);
    return RefreshIndicator(
        onRefresh: _load,
        color: colors.linkColor,
        backgroundColor: colors.surfaceColor,
        child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            itemCount: days.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Todo al día.', style: _title(size: 28)),
                      const SizedBox(height: 8),
                      Text('Los avisos de tu cuenta, en un solo lugar.',
                          style: _text(13, color: colors.secondaryTextColor)),
                      gap,
                      Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          children: [
                            Text('Tus mensajes',
                                style: _text(14, weight: FontWeight.w600)),
                            Text(
                                _items.length == 1
                                    ? '1 notificación'
                                    : '${_items.length} notificaciones',
                                style:
                                    _text(11, color: colors.secondaryTextColor))
                          ])
                    ]);
              }
              if (index > days.length) {
                return Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: Row(children: [
                      NoticeIcon(
                          'move-horizontal', 18, colors.secondaryTextColor),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(
                              'Toca para ver el detalle. Desliza a la derecha para mostrar Eliminar.',
                              style:
                                  _text(11, color: colors.secondaryTextColor)))
                    ]));
              }
              final day = days[index - 1];
              const months = [
                'ENE',
                'FEB',
                'MAR',
                'ABR',
                'MAY',
                'JUN',
                'JUL',
                'AGO',
                'SEP',
                'OCT',
                'NOV',
                'DIC'
              ];
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    gap,
                    Text(
                        '${day.key.day} ${months[day.key.month - 1]} ${day.key.year}',
                        style: _text(10,
                            weight: FontWeight.w600,
                            color: colors.secondaryTextColor)),
                    const SizedBox(height: 10),
                    Material(
                        color: colors.surfaceColor,
                        borderRadius: BorderRadius.circular(18),
                        clipBehavior: Clip.antiAlias,
                        child: Column(children: [
                          for (final item in day.value) ...[
                            if (item != day.value.first)
                              Divider(
                                  height: 1,
                                  thickness: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: colors.borderColor),
                            _row(item)
                          ]
                        ]))
                  ]);
            }));
  }

  Widget _row(_Notice item) {
    final open = _revealed == item.id;
    final busy = _deleting.contains(item.id);
    final muted = colors.secondaryTextColor;
    return GestureDetector(
        key: ValueKey(item.id),
        onHorizontalDragStart: (_) => _drag = 0,
        onHorizontalDragEnd: (details) {
          if (busy) return;
          final velocity = details.primaryVelocity ?? 0;
          if (velocity.abs() > 100) {
            setState(() => _revealed = velocity > 0 ? item.id : null);
          }
        },
        onHorizontalDragUpdate: (details) {
          _drag += details.delta.dx;
          if (!busy && _drag > 32 && !open) setState(() => _revealed = item.id);
          if (_drag < -32 && open) setState(() => _revealed = null);
        },
        child: ClipRect(
            child: Stack(children: [
          if (open)
            Positioned.fill(
                right: null,
                child: SizedBox(
                    width: 100,
                    child: TextButton(
                        onPressed: () => _delete(item),
                        style: TextButton.styleFrom(
                            backgroundColor: colors.getpurplcolor,
                            shape: const RoundedRectangleBorder()),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          NoticeIcon('trash-2', 20, colors.linkColor),
                          const SizedBox(height: 4),
                          Text('Eliminar',
                              style: _text(12, weight: FontWeight.w600))
                        ])))),
          AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(open ? 100 : 0, 0, 0),
              child: Material(
                  color: colors.surfaceColor,
                  child: InkWell(
                      onTap: busy
                          ? null
                          : () {
                              if (_revealed != null) {
                                setState(() => _revealed = null);
                              } else {
                                _detail(item);
                              }
                            },
                      child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 18, 6, 18),
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                        color: colors.getpurplcolor,
                                        borderRadius:
                                            BorderRadius.circular(11)),
                                    child: NoticeIcon(
                                        'bell', 17, colors.linkColor)),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(item.message,
                                          style: _text(13, height: 19 / 13)),
                                      const SizedBox(height: 8),
                                      Text(item.time(),
                                          style: _text(11, color: muted))
                                    ])),
                                const SizedBox(width: 6),
                                SizedBox(
                                    width: 48,
                                    height: 38,
                                    child: busy
                                        ? Center(
                                            child: SizedBox.square(
                                                dimension: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                        color: colors.linkColor,
                                                        strokeWidth: 2)))
                                        : IconButton(
                                            tooltip: 'Eliminar notificación',
                                            onPressed: () => _delete(item),
                                            icon: NoticeIcon(
                                                'trash-2', 17, muted)))
                              ])))))
        ])));
  }

  Future<void> _detail(_Notice item) async {
    final remove = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          void close() => Navigator.pop(dialogContext);
          const gap = SizedBox(height: 22);
          return AnimatedBuilder(
              animation: colors,
              builder: (_, __) => Dialog(
                  backgroundColor: colors.surfaceColor,
                  surfaceTintColor: Colors.transparent,
                  insetPadding: const EdgeInsets.all(20),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                      side: BorderSide(color: colors.borderColor)),
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(children: [
                                  NoticeIcon('bell-ring', 28, colors.linkColor),
                                  const Spacer(),
                                  SizedBox.square(
                                      dimension: 32,
                                      child: IconButton(
                                          tooltip: 'Cerrar detalle',
                                          padding: EdgeInsets.zero,
                                          onPressed: close,
                                          icon: NoticeIcon('x', 20,
                                              colors.secondaryTextColor)))
                                ]),
                                gap,
                                Text('Notificación', style: _title()),
                                gap,
                                Text(item.timestamp,
                                    style: _text(12,
                                        color: colors.secondaryTextColor)),
                                gap,
                                Text(item.message,
                                    style: _text(16, height: 23 / 16)),
                                gap,
                                _button('Cerrar', close),
                                gap,
                                TextButton.icon(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext, true),
                                    icon: NoticeIcon('trash-2', 18,
                                        colors.secondaryTextColor),
                                    label: Text('Eliminar notificación',
                                        style: _text(12,
                                            color: colors.secondaryTextColor)))
                              ])))));
        });
    if (mounted && remove == true) await _delete(item);
  }
}
