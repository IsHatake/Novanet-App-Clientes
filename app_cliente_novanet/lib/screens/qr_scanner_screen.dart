// ignore_for_file: non_constant_identifier_names, library_private_types_in_public_api, deprecated_member_use

import 'dart:convert';
import 'dart:io';

import 'package:app_cliente_novanet/api.dart';
import 'package:app_cliente_novanet/screens/adduserFamily.dart';
import 'package:app_cliente_novanet/screens/preguntas_register.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:cherry_toast/cherry_toast.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';
import 'package:provider/provider.dart';
import 'package:qr_code_scanner_plus/qr_code_scanner_plus.dart';

import '../utils/color.dart';
import 'qr_scanner_icons.dart';

// Diseño "Novanet · Usuario familiar" (Escanear QR / Ingresar DNI). Todos los
// colores salen de ColorNotifire para que funcione en modo claro y oscuro. El
// texto sobre el botón naranja es siempre oscuro (#1C1C1C).
Color get _onAccent => darkColor;

class QrCodeScanner extends StatefulWidget {
  const QrCodeScanner({Key? key}) : super(key: key);

  @override
  _QrCodeScannerState createState() => _QrCodeScannerState();
}

class _QrCodeScannerState extends State<QrCodeScanner> {
  late ColorNotifire notifire;
  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');
  QRViewController? controller;
  String? qrText;
  final TextEditingController _identidadController = TextEditingController();
  final MaskTextInputFormatter _mascaraDni = MaskTextInputFormatter(
    mask: '####-####-#####',
    filter: {"#": RegExp(r'[0-9]')},
    type: MaskAutoCompletionType.lazy,
  );

  /// 0 = Escanear QR, 1 = Ingresar DNI.
  int _metodo = 0;
  bool _camaraActiva = false;
  bool _verificando = false;

  @override
  void reassemble() {
    super.reassemble();
    if (Platform.isAndroid) {
      controller?.pauseCamera();
    } else if (Platform.isIOS) {
      controller?.resumeCamera();
    }
  }

  @override
  void dispose() {
    _identidadController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- lógica

  void _toastWarning(String mensaje) {
    CherryToast.warning(
      backgroundColor: notifire.getbackcolor,
      title: Text(
        mensaje,
        style: TextStyle(color: notifire.getdarkscolor),
        textAlign: TextAlign.start,
      ),
      borderRadius: 5,
    ).show(context);
  }

  void _toastError(String mensaje) {
    CherryToast.error(
      backgroundColor: notifire.getbackcolor,
      title: Text(
        mensaje,
        style: TextStyle(color: notifire.getdarkscolor),
        textAlign: TextAlign.start,
      ),
      borderRadius: 5,
    ).show(context);
  }

  void _cambiarMetodo(int metodo) {
    if (metodo == _metodo) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _metodo = metodo;
      // Al salir de "Escanear QR" se apaga la cámara.
      if (metodo != 0) _apagarCamara();
    });
  }

  void _apagarCamara() {
    // El QRViewController se libera solo cuando QRView sale del árbol.
    controller = null;
    _camaraActiva = false;
  }

  void _activarCamara() {
    setState(() {
      qrText = null;
      _camaraActiva = true;
    });
  }

  void _escanearOtraVez() {
    setState(() => qrText = null);
    controller?.resumeCamera();
  }

  /// Saca la identidad del QR que genera "Compartir con familiar"
  /// (…formulario_usuario_secundario.html?id=<identidad>).
  String? _identidadDelQr(String? codigo) {
    if (codigo == null) return null;
    final partes = codigo.split('=');
    if (partes.length < 2 || partes[1].trim().isEmpty) return null;
    return partes[1].trim();
  }

  void _continuarConQr() {
    final identidad = _identidadDelQr(qrText);
    if (identidad == null) {
      _toastWarning('Este QR no es de Novanet. Intenta con otro.');
      _escanearOtraVez();
      return;
    }
    IdentidadRegistro(identidad, 'AdduserFamily');
  }

  Future<void> handleTap() async {
    FocusScope.of(context).unfocus();
    if (_identidadController.text.isEmpty) {
      _toastWarning('Llene el campo vacio');
      return;
    }
    if (_identidadController.text.length < 15) {
      _toastWarning(
          'Se requieren 13 dígitos como minimo para el campo de identidad');
      return;
    }
    var pcIdentidadCliente = _identidadController.text.replaceAll("-", "");
    IdentidadRegistro(pcIdentidadCliente, 'Preguntas_Screen');
  }

  Future<void> IdentidadRegistro(pcIdentidadCliente, redirige) async {
    if (_verificando) return;
    setState(() => _verificando = true);
    try {
      final response = await http.get(Uri.parse(
          '${apiUrl}Login/IdentidadRegistro?pcIdentidadCliente=$pcIdentidadCliente'));
      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data != null && data is List && data.isNotEmpty) {
          final fiIDEquifax = data[0]?['fiIDEquifax'];

          if (redirige == 'AdduserFamily') {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => AdduserFamily(
                  fiIDEquifax: fiIDEquifax,
                  redireccion: true,
                  fbprincipal: false,
                ),
              ),
            );
          } else {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => PreguntaFormScreen(
                  fcIdentidad: pcIdentidadCliente,
                  fiIDEquifax: fiIDEquifax,
                  redireccion: true,
                  fbprincipal: false,
                ),
              ),
            );
          }
          return;
        } else {
          _toastWarning('No valido');
        }
      } else {
        _toastError('Ha Ocurrido un Error Inesperado');
      }
    } catch (e) {
      if (kDebugMode) {
        print(e);
      }
      if (mounted) _toastError('Ha Ocurrido un Error Inesperado');
    } finally {
      if (mounted) setState(() => _verificando = false);
    }
  }

  void _onQRViewCreated(QRViewController controller) {
    this.controller = controller;
    controller.scannedDataStream.listen((scanData) {
      if (!mounted || qrText != null || scanData.code == null) return;
      controller.pauseCamera();
      setState(() {
        qrText = scanData.code;
      });
    });
  }

  void _onPermisoCamara(QRViewController ctrl, bool concedido) {
    if (!concedido && mounted) {
      _toastWarning(
          'Necesitamos permiso de cámara para escanear el QR. También puedes usar Ingresar DNI.');
      setState(_apagarCamara);
    }
  }

  // ------------------------------------------------------------------ estilo

  TextStyle _inter(Color color, double size,
          {FontWeight weight = FontWeight.w400, double? lineHeight}) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: lineHeight == null ? null : lineHeight / size,
      );

  TextStyle _titulo(double size, double lineHeight) => GoogleFonts.manrope(
        fontWeight: FontWeight.w800,
        color: _text,
        fontSize: size,
        letterSpacing: -0.8,
        height: lineHeight / size,
      );

  Color get _text => notifire.getdarkscolor;
  Color get _muted => notifire.getdarkgreycolor;
  Color get _accentText => notifire.getbluecolor;

  // ------------------------------------------------------------------- build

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
                      _buildSelectorMetodo(),
                      const SizedBox(height: 24),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        switchInCurve: Curves.decelerate,
                        switchOutCurve: Curves.decelerate,
                        layoutBuilder: (actual, anteriores) => Stack(
                          alignment: Alignment.topCenter,
                          children: [...anteriores, if (actual != null) actual],
                        ),
                        child: _metodo == 0
                            ? KeyedSubtree(
                                key: const ValueKey('qr'),
                                child: _buildEscanearQr())
                            : KeyedSubtree(
                                key: const ValueKey('dni'),
                                child: _buildIngresarDni()),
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
              icon: QrScanIcon(QsIcons.arrowLeft, size: 22, color: _text),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Text('Usuario familiar',
                  style: _inter(_text, 17,
                      weight: FontWeight.w700, lineHeight: 25)),
            ),
          ],
        ),
      );

  Widget _buildSelectorMetodo() => Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: notifire.getbackcolor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(child: _opcionMetodo('Escanear QR', 0)),
            const SizedBox(width: 4),
            Expanded(child: _opcionMetodo('Ingresar DNI', 1)),
          ],
        ),
      );

  Widget _opcionMetodo(String texto, int metodo) {
    final seleccionado = _metodo == metodo;
    return Semantics(
      button: true,
      selected: seleccionado,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _cambiarMetodo(metodo),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: seleccionado
                ? notifire.getpurplcolor
                : notifire.getbackcolor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            texto,
            style: _inter(seleccionado ? _text : _muted, 12,
                weight: seleccionado ? FontWeight.w600 : FontWeight.w400),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ Escanear QR

  Widget _buildEscanearQr() {
    final detectado = qrText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Conéctate a tu familia.', style: _titulo(27, 32)),
        const SizedBox(height: 8),
        Text(
          'Pide al usuario principal que abra “Compartir con familiar” y te muestre su QR.',
          style: _inter(_muted, 13, lineHeight: 19),
        ),
        const SizedBox(height: 24),
        _buildVistaCamara(),
        const SizedBox(height: 24),
        if (!_camaraActiva)
          _botonPrincipal('Activar cámara', _activarCamara)
        else if (detectado)
          _botonPrincipal('Continuar al registro', _continuarConQr)
        else
          _botonPrincipal('Apagar cámara', () => setState(_apagarCamara),
              secundario: true),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            QrScanIcon(QsIcons.scanQr, size: 20, color: _accentText),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                detectado
                    ? 'QR detectado. Toca “Continuar al registro” para crear tu usuario.'
                    : 'Centra el QR dentro del recuadro. Cuando se detecte, podrás continuar al registro.',
                style: _inter(_muted, 12, lineHeight: 17),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        GestureDetector(
          onTap: () => _cambiarMetodo(1),
          child: Text(
            '¿No tienes el QR? Usa la opción Ingresar DNI.',
            style: _inter(_accentText, 12, lineHeight: 17),
          ),
        ),
      ],
    );
  }

  Widget _buildVistaCamara() {
    const double encuadre = 190;
    final detectado = qrText != null;

    if (!_camaraActiva) {
      return Container(
        width: double.infinity,
        height: 290,
        decoration: BoxDecoration(
          color: notifire.getbackcolor,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: encuadre,
              height: encuadre,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: notifire.getorangeprimerycolor, width: 2),
              ),
              child: QrScanIcon(QsIcons.scanLine, size: 56, color: _muted),
            ),
            const SizedBox(height: 16),
            Text('Vista previa · cámara sin activar',
                textAlign: TextAlign.center,
                style: _inter(_muted, 11, lineHeight: 16)),
          ],
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        width: double.infinity,
        height: 290,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(color: Colors.black),
            QRView(
              key: qrKey,
              onQRViewCreated: _onQRViewCreated,
              onPermissionSet: _onPermisoCamara,
              overlay: QrScannerOverlayShape(
                borderColor: notifire.getorangeprimerycolor,
                overlayColor: Colors.black.withOpacity(0.55),
                borderRadius: 20,
                borderLength: 36,
                borderWidth: 4,
                cutOutSize: encuadre,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 14,
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: detectado
                        ? notifire.getorangeprimerycolor
                        : Colors.black.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    detectado ? 'QR detectado' : 'Buscando QR…',
                    style: _inter(detectado ? _onAccent : Colors.white, 11,
                        weight: FontWeight.w600, lineHeight: 16),
                  ),
                ),
              ),
            ),
            if (detectado)
              Positioned(
                top: 10,
                right: 10,
                child: Material(
                  color: Colors.black.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: _verificando ? null : _escanearOtraVez,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      child: Text('Escanear otro',
                          style: _inter(Colors.white, 11,
                              weight: FontWeight.w600, lineHeight: 16)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------- Ingresar DNI

  Widget _buildIngresarDni() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: notifire.getpurplcolor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: QrScanIcon(QsIcons.contact, size: 30, color: _accentText),
          ),
          const SizedBox(height: 24),
          Text('Sin QR, también\npuedes registrarte.', style: _titulo(28, 34)),
          const SizedBox(height: 10),
          Text(
            'Ingresa el DNI de la persona titular de la cuenta Novanet, no el tuyo.',
            style: _inter(_muted, 13, lineHeight: 19),
          ),
          const SizedBox(height: 24),
          Text('DNI del usuario principal',
              style:
                  _inter(_text, 12, weight: FontWeight.w600, lineHeight: 17)),
          const SizedBox(height: 8),
          _buildCampoDni(),
          const SizedBox(height: 8),
          Text('13 dígitos. Puedes escribirlos con o sin guiones.',
              style: _inter(_muted, 11, lineHeight: 16)),
          const SizedBox(height: 24),
          _botonPrincipal('Verificar DNI', handleTap),
          const SizedBox(height: 24),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: notifire.getbackcolor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Antes de crear tu usuario',
                    style: _inter(_text, 13,
                        weight: FontWeight.w600, lineHeight: 19)),
                const SizedBox(height: 8),
                Text(
                  'Responderás unas preguntas de verificación sobre la cuenta del usuario principal.',
                  style: _inter(_muted, 12, lineHeight: 17),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _buildCampoDni() {
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: notifire.borderColor, width: 1),
    );
    return TextField(
      controller: _identidadController,
      enabled: !_verificando,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => handleTap(),
      cursorColor: _accentText,
      style: _inter(_text, 14, lineHeight: 20),
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(13),
        _mascaraDni,
      ],
      decoration: InputDecoration(
        filled: true,
        fillColor: notifire.getbackcolor,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintText: '0000-0000-00000',
        hintStyle: _inter(_muted, 14, lineHeight: 20),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 16, right: 12),
          child: QrScanIcon(QsIcons.contact, size: 18, color: _muted),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        border: borde,
        enabledBorder: borde,
        disabledBorder: borde,
        focusedBorder: borde.copyWith(
          borderSide: BorderSide(color: _accentText, width: 1.5),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- comunes

  Widget _botonPrincipal(String texto, VoidCallback onTap,
      {bool secundario = false}) {
    final fondo =
        secundario ? notifire.getbackcolor : notifire.getorangeprimerycolor;
    final colorTexto = secundario ? _text : _onAccent;
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: Material(
        color: fondo,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: secundario
              ? BorderSide(color: notifire.borderColor)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _verificando ? null : onTap,
          child: Center(
            child: _verificando && !secundario
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4, color: colorTexto),
                  )
                : Text(texto,
                    style: _inter(colorTexto, 14, weight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }
}
