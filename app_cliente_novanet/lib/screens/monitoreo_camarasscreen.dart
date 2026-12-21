// ignore_for_file: camel_case_types

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:http/http.dart' as http;
import '../utils/colornotifire.dart';
import 'camara_icons.dart';

enum _View { fetching, empty, listError, connecting, ready, offline }

class CamarasWebView_screen extends StatefulWidget {
  const CamarasWebView_screen({Key? key, this.client, this.previewBuilder})
      : super(key: key);
  final http.Client? client;
  final Widget Function(Uri, VoidCallback, VoidCallback)? previewBuilder;

  @override
  State<CamarasWebView_screen> createState() => _CamarasWebViewScreenState();
}

class _CamarasWebViewScreenState extends State<CamarasWebView_screen> {
  static const _ink = Color(0xff1c1c1c);
  final _viewerKey = GlobalKey();
  late final http.Client _client = widget.client ?? http.Client();
  late ColorNotifire colors;
  List<Map<String, dynamic>> _cameras = [];
  int _selected = 0;
  int _attempt = 0;
  Timer? _timeout;
  Widget? _preview;
  bool _expanded = false;
  _View _view = _View.fetching;

  String _name(int index) {
    final name = _cameras[index]['fcNombreCamara']?.toString().trim() ?? '';
    return name.isEmpty ? 'Cámara ${index + 1}' : name;
  }

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _timeout?.cancel();
    if (widget.client == null) _client.close();
    super.dispose();
  }

  Future<void> _refresh() async {
    final previous =
        _cameras.isEmpty ? null : _cameras[_selected]['fcURLCamara'];
    _timeout?.cancel();
    _attempt++;
    setState(() {
      _view = _View.fetching;
      _preview = null;
      _cameras = [];
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.getString('fiIDUnico');
      if (!mounted) return;
      if (id == null || id.isEmpty) throw const FormatException();
      final uri = Uri.https(
          'api.novanetgroup.com',
          '/api/Novanet/Usuario/ListadoCamarasAccesoCliente',
          {'piIDUsuarioApp': id});
      final response =
          await _client.get(uri).timeout(const Duration(seconds: 20));
      if (!mounted) return;
      if (response.statusCode != 200) throw const FormatException();
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body['success'] != true || body['data'] is! List) {
        throw const FormatException();
      }
      _cameras = List<Map<String, dynamic>>.from(body['data']);
      if (_cameras.isEmpty) {
        setState(() => _view = _View.empty);
        return;
      }
      final index =
          _cameras.indexWhere((camera) => camera['fcURLCamara'] == previous);
      _open(index < 0 ? 0 : index);
    } catch (_) {
      if (mounted) setState(() => _view = _View.listError);
    }
  }

  Future<void> _open(int index) async {
    final attempt = ++_attempt;
    _timeout?.cancel();
    setState(() {
      _selected = index;
      _view = _View.connecting;
      _preview = null;
    });
    // Una carga anterior puede terminar después de cambiar de cámara.
    bool current() => mounted && _attempt == attempt && _view != _View.offline;
    void fail() {
      if (!current()) return;
      _timeout?.cancel();
      setState(() {
        _view = _View.offline;
        _preview = null;
        _expanded = false;
      });
    }

    void ready() {
      if (!current()) return;
      _timeout?.cancel();
      setState(() => _view = _View.ready);
    }

    _timeout = Timer(const Duration(seconds: 30), fail);
    try {
      final uri = Uri.parse(_cameras[index]['fcURLCamara'].toString().trim());
      if (!uri.hasAuthority || !['http', 'https'].contains(uri.scheme)) {
        fail();
        return;
      }
      if (widget.previewBuilder != null) {
        _preview = widget.previewBuilder!(uri, ready, fail);
        return;
      }
      final controller = WebViewController();
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.setNavigationDelegate(NavigationDelegate(
        onPageFinished: (url) {
          if (url != 'about:blank') ready();
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame != false) fail();
        },
        onHttpError: (error) {
          if (error.request?.uri == uri) fail();
        },
      ));
      if (!current()) return;
      setState(() => _preview =
          WebViewWidget(key: ValueKey(attempt), controller: controller));
      await controller.loadRequest(uri);
    } catch (_) {
      fail();
    }
  }

  TextStyle _text(double size,
          {FontWeight weight = FontWeight.w400,
          Color? color,
          double height = 1.45}) =>
      GoogleFonts.inter(
          fontSize: size,
          fontWeight: weight,
          color: color ?? colors.textColor,
          height: height);

  @override
  Widget build(BuildContext context) {
    colors = context.watch<ColorNotifire>();
    return PopScope(
        canPop: !_expanded,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && _expanded) setState(() => _expanded = false);
        },
        child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: colors.isDark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: Scaffold(
                backgroundColor: colors.backgroundColor,
                body: SafeArea(
                    child: _expanded
                        ? Stack(children: [
                            Positioned.fill(child: _viewer()),
                            Positioned(
                                right: 12,
                                top: 12,
                                child: IconButton.filled(
                                    tooltip: 'Reducir',
                                    style: IconButton.styleFrom(
                                        backgroundColor: Colors.black54,
                                        foregroundColor: Colors.white),
                                    onPressed: () =>
                                        setState(() => _expanded = false),
                                    icon: const Icon(Icons.fullscreen_exit)))
                          ])
                        : Column(children: [
                            Padding(
                                padding:
                                    const EdgeInsets.only(left: 7, right: 6),
                                child: Row(children: [
                                  IconButton(
                                      tooltip: 'Volver',
                                      onPressed: () =>
                                          Navigator.maybePop(context),
                                      icon: CameraIcon(
                                          'arrow-left', 22, colors.textColor)),
                                  Expanded(
                                      child: Text('Mis cámaras',
                                          style: _text(17,
                                              weight: FontWeight.w700))),
                                  IconButton(
                                      tooltip: 'Actualizar lista',
                                      onPressed: _view == _View.fetching
                                          ? null
                                          : _refresh,
                                      icon: CameraIcon('refresh-cw', 20,
                                          colors.secondaryTextColor))
                                ])),
                            Expanded(
                                child: SingleChildScrollView(
                                    key: const PageStorageKey("camera-scroll"),
                                    child: Center(
                                        child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 680),
                                            child: Padding(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                        20, 18, 20, 28),
                                                child: _content())))))
                          ])))));
  }

  Widget _content() {
    const gap = SizedBox(height: 22);
    final count = _cameras.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Tu hogar, a la vista.',
          style: GoogleFonts.manrope(
              fontSize: 27,
              height: 1.35,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: colors.textColor)),
      const SizedBox(height: 8),
      Text('Elige una cámara para abrir su transmisión.',
          style: _text(13, color: colors.secondaryTextColor)),
      gap,
      Row(children: [
        Expanded(
            child:
                Text('Tus cámaras', style: _text(14, weight: FontWeight.w600))),
        if (_view != _View.fetching && _view != _View.listError)
          Text(count == 1 ? '1 asignada' : '$count asignadas',
              style: _text(11, color: colors.secondaryTextColor))
      ]),
      gap,
      if (count > 0) ...[_selector(), gap],
      _panel(),
      if (count > 0 || _view == _View.empty) ...[
        gap,
        Row(children: [
          CameraIcon('info', 17, colors.secondaryTextColor),
          const SizedBox(width: 10),
          Expanded(
              child: Text(
                  count == 0
                      ? 'Actualiza la lista cuando tengas una cámara asignada.'
                      : 'Puedes cambiar de cámara sin salir de esta pantalla.',
                  style: _text(12, color: colors.secondaryTextColor)))
        ])
      ]
    ]);
  }

  Widget _selector() => LayoutBuilder(builder: (context, box) {
        final width = ((box.maxWidth - 16) / 3).clamp(98.0, 180.0);
        return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (int i = 0; i < _cameras.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Semantics(
                    button: true,
                    selected: i == _selected,
                    child: Material(
                        color: i == _selected
                            ? colors.accentColor
                            : colors.surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                            onTap: () {
                              if (i != _selected || _view == _View.offline) {
                                _open(i);
                              }
                            },
                            child: Container(
                                width: width,
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      CameraIcon(
                                          'cctv',
                                          22,
                                          i == _selected
                                              ? _ink
                                              : colors.secondaryTextColor),
                                      const SizedBox(height: 8),
                                      Text(_name(i),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: _text(12,
                                              color: i == _selected
                                                  ? _ink
                                                  : colors.textColor,
                                              weight: i == _selected
                                                  ? FontWeight.w700
                                                  : FontWeight.w400))
                                    ])))))
              ]
            ]));
      });
  Widget _viewer() => KeyedSubtree(key: _viewerKey, child: _preview!);

  Widget _panel() {
    final ready = _view == _View.ready;
    final status = const {
      _View.ready: 'VISTA PREVIA',
      _View.fetching: 'CARGANDO',
      _View.connecting: 'CARGANDO',
      _View.empty: 'SIN CÁMARAS',
      _View.listError: 'SIN CONEXIÓN',
      _View.offline: 'SIN CONEXIÓN'
    }[_view]!;
    return Material(
        color: colors.surfaceColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: colors.borderColor)),
        child: Column(children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(children: [
                CameraIcon('video', 17, colors.linkColor),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                        _cameras.isEmpty ? 'Tus cámaras' : _name(_selected),
                        style: _text(13, weight: FontWeight.w600),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 8),
                ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 115),
                    child: Text(status,
                        textAlign: TextAlign.end,
                        style: _text(9,
                            color: colors.secondaryTextColor,
                            weight: FontWeight.w600)))
              ])),
          ColoredBox(
              color: colors.backgroundColor,
              child: Stack(alignment: Alignment.center, children: [
                if (_preview != null) Positioned.fill(child: _viewer()),
                if (!ready)
                  _message()
                else
                  const SizedBox(width: double.infinity, height: 320)
              ])),
          if (ready)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(children: [
                  _action('refresh-cw', 'Recargar', () => _open(_selected)),
                  _action('maximize', 'Ampliar',
                      () => setState(() => _expanded = true))
                ]))
        ]));
  }

  Widget _action(String icon, String label, VoidCallback onTap) => Expanded(
      child: TextButton.icon(
          onPressed: onTap,
          icon: CameraIcon(icon, 16, colors.linkColor),
          label: Text(label, style: _text(12, weight: FontWeight.w600))));

  Widget _message() {
    final empty = _view == _View.empty;
    final loading = _view == _View.fetching || _view == _View.connecting;
    final title = const {
      _View.fetching: 'Buscando tus cámaras…',
      _View.connecting: 'Conectando con tu cámara…',
      _View.empty: 'Aún no tienes cámaras',
      _View.listError: 'No pudimos cargar tus cámaras',
      _View.offline: 'No pudimos abrir la cámara',
    }[_view]!;
    final description = const {
      _View.connecting: 'La imagen aparecerá cuando termine de cargar.',
      _View.empty: 'Aquí aparecerán las cámaras asignadas a tu cuenta.',
      _View.listError: 'Revisa tu conexión e intenta nuevamente.',
      _View.offline:
          'Revisa tu conexión e intenta nuevamente. También puedes elegir otra cámara.',
    }[_view];
    return Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 320),
        color: colors.backgroundColor,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        alignment: Alignment.center,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (loading)
            SizedBox.square(
                dimension: 36,
                child: CircularProgressIndicator(
                    color: colors.linkColor, strokeCap: StrokeCap.round))
          else
            CameraIcon(empty ? 'cctv' : 'wifi-off', 44, colors.linkColor),
          const SizedBox(height: 14),
          Semantics(
              liveRegion: true,
              child: Text(title,
                  textAlign: TextAlign.center,
                  style: _text(19, weight: FontWeight.w600))),
          if (description != null) ...[
            const SizedBox(height: 14),
            Text(description,
                textAlign: TextAlign.center,
                style: _text(13, color: colors.secondaryTextColor))
          ],
          if (!loading) ...[
            const SizedBox(height: 14),
            SizedBox(
                width: 240,
                child: FilledButton(
                    onPressed: _view == _View.offline
                        ? () => _open(_selected)
                        : _refresh,
                    style: FilledButton.styleFrom(
                        backgroundColor: colors.accentColor,
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                    child: Text(empty ? 'Actualizar cámaras' : 'Reintentar',
                        style:
                            _text(13, color: _ink, weight: FontWeight.w600))))
          ]
        ]));
  }
}
