// ignore_for_file: non_constant_identifier_names, deprecated_member_use

import 'dart:io';
import 'dart:ui' as ui;

import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/color.dart';
import 'qrgenerator_icons.dart';

// Diseño "Novanet · Compartir con familiar". Todos los colores salen de
// ColorNotifire para que funcione en modo claro y oscuro. El área del QR es
// siempre blanca y el texto sobre el botón naranja siempre oscuro (#1C1C1C).
Color get _onAccent => darkColor;
const Color _qrBackground = Colors.white;

class QrCodeGenerator extends StatefulWidget {
  const QrCodeGenerator({Key? key}) : super(key: key);

  @override
  // ignore: library_private_types_in_public_api
  _QrCodeGeneratorState createState() => _QrCodeGeneratorState();
}

class _QrCodeGeneratorState extends State<QrCodeGenerator> {
  late ColorNotifire notifire;
  final GlobalKey _globalKey = GlobalKey();
  late String fcIdentidad = '';
  bool _cargando = true;
  bool _compartiendo = false;

  static const _pasos = [
    ['Descargar Novanet', 'Instala y abre la app en su teléfono.'],
    [
      'Abrir el lector QR',
      'En la pantalla de inicio de sesión, toca “QR Usuario Familiar”.'
    ],
    [
      'Escanear y llenar sus datos',
      'Escanea este QR desde tu pantalla y completa el formulario.'
    ],
    [
      'Confirmar su correo',
      'Busca el código en el correo que registró e ingrésalo en la app.'
    ],
  ];

  @override
  void initState() {
    super.initState();
    getDarkModePreviousState();
  }

  Future<void> getDarkModePreviousState() async {
    final prefs = await SharedPreferences.getInstance();
    final previousState = prefs.getBool("setIsDark") ?? false;
    notifire.setIsDark = previousState;

    String Identidad = prefs.getString("fcIdentidad") ?? '';
    if (!mounted) return;
    setState(() {
      fcIdentidad = Identidad;
      _cargando = false;
    });
  }

  Future<void> _captureAndSharePng() async {
    if (_compartiendo || _cargando) return;
    setState(() => _compartiendo = true);
    try {
      RenderRepaintBoundary boundary = _globalKey.currentContext!
          .findRenderObject() as RenderRepaintBoundary;
      ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      Uint8List pngBytes = byteData!.buffer.asUint8List();

      final tempDir = await getTemporaryDirectory();
      final file = await File('${tempDir.path}/qr_code.png').create();
      await file.writeAsBytes(pngBytes);

      const String shareText = 'Descarga la Aplicación de Novanet\n'
          'Play Store : https://play.google.com/store/apps/details?id=com.prestaditonovanet.novanet\n\n'
          'App Store : https://apps.apple.com/hn/app/novanet/id6736670238\n\n'
          'O escanea este QR para registrarte como usuario familiar.';
      await Share.shareXFiles(
        [XFile(file.path)],
        text: shareText,
      );
    } catch (e) {
      debugPrint('Error al compartir QR: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo compartir el QR')),
        );
      }
    } finally {
      if (mounted) setState(() => _compartiendo = false);
    }
  }

  TextStyle _inter(Color color, double size,
          {FontWeight weight = FontWeight.w400, double? lineHeight}) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: lineHeight == null ? null : lineHeight / size,
      );

  Color get _text => notifire.getdarkscolor;
  Color get _muted => notifire.getdarkgreycolor;
  Color get _accent => notifire.getbluecolor;

  @override
  Widget build(BuildContext context) {
    notifire = Provider.of<ColorNotifire>(context, listen: true);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: notifire.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: notifire.getprimerycolor,
        body: SafeArea(
          child: Column(
            children: [
              _buildNavBar(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tu familia,\nmás conectada.',
                        style: GoogleFonts.manrope(
                          fontWeight: FontWeight.w800,
                          color: _text,
                          fontSize: 28,
                          letterSpacing: -0.8,
                          height: 34 / 28,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Muestra este QR a tu familiar o envíaselo para que cree su propio usuario.',
                        style: _inter(_muted, 13, lineHeight: 19),
                      ),
                      const SizedBox(height: 24),
                      _buildQrCard(),
                      const SizedBox(height: 24),
                      _buildShareButton(),
                      const SizedBox(height: 24),
                      Text('Tu familiar solo debe:',
                          style: _inter(_text, 17,
                              weight: FontWeight.w700, lineHeight: 25)),
                      for (var i = 0; i < _pasos.length; i++) ...[
                        const SizedBox(height: 20),
                        _buildPaso(i + 1, _pasos[i][0], _pasos[i][1]),
                      ],
                      const SizedBox(height: 24),
                      Text(
                        '¿Le enviaste el QR? Debe abrirlo en otra pantalla para escanearlo con su teléfono.',
                        style: _inter(_muted, 11, lineHeight: 16),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavBar() => Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 20, 4),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Regresar',
              onPressed: () => Navigator.maybePop(context),
              icon: QrGenIcon(QrGenIcons.arrowLeft, size: 22, color: _text),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Text('Compartir con familiar',
                  style: _inter(_text, 17,
                      weight: FontWeight.w700, lineHeight: 25)),
            ),
          ],
        ),
      );

  Widget _buildQrCard() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: notifire.getbackcolor,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            Text('QR de tu cuenta familiar',
                textAlign: TextAlign.center,
                style:
                    _inter(_text, 14, weight: FontWeight.w600, lineHeight: 20)),
            const SizedBox(height: 14),
            // Lo que queda dentro del RepaintBoundary es la imagen que se
            // comparte: fondo blanco con el QR, legible en cualquier tema.
            RepaintBoundary(
              key: _globalKey,
              child: Container(
                height: 240,
                width: 240,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _qrBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _cargando
                    ? SizedBox(
                        height: 28,
                        width: 28,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.4, color: _accent),
                      )
                    : QrCode(fcIdentidad: fcIdentidad),
              ),
            ),
          ],
        ),
      );

  Widget _buildShareButton() => SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed:
              (_compartiendo || _cargando) ? null : _captureAndSharePng,
          style: ElevatedButton.styleFrom(
            backgroundColor: notifire.getorangeprimerycolor,
            disabledBackgroundColor:
                (notifire.getorangeprimerycolor as Color).withOpacity(0.6),
            foregroundColor: _onAccent,
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: _compartiendo
              ? SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.2, color: _onAccent),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    QrGenIcon(QrGenIcons.share, size: 20, color: _onAccent),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text('Compartir QR y enlaces',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              _inter(_onAccent, 14, weight: FontWeight.w700)),
                    ),
                  ],
                ),
        ),
      );

  Widget _buildPaso(int numero, String titulo, String detalle) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 30,
            width: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: notifire.getpurplcolor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text('$numero',
                style: _inter(_accent, 12, weight: FontWeight.w700)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo,
                    style: _inter(_text, 13,
                        weight: FontWeight.w600, lineHeight: 19)),
                const SizedBox(height: 4),
                Text(detalle, style: _inter(_muted, 12, lineHeight: 17)),
              ],
            ),
          ),
        ],
      );
}

class QrCode extends StatelessWidget {
  final String fcIdentidad;

  const QrCode({Key? key, required this.fcIdentidad}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return QrImageView(
      data:
          'https://novanetgroup.com/NovanetApp/formulario_usuario_secundario.html?id=$fcIdentidad',
      version: QrVersions.auto,
      size: 200.0,
      padding: EdgeInsets.zero,
      backgroundColor: _qrBackground,
      eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: darkColor),
      dataModuleStyle: QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square, color: darkColor),
    );
  }
}
