// ignore_for_file: file_names

import 'package:cherry_toast/cherry_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app_cliente_novanet/profile/changepassword.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../utils/color.dart';
import '../login/confirmpin_icons.dart';

// Diseño "Novanet · Registro / Confirmar PIN", aplicado al cambio de contraseña. Todos los colores salen de
// ColorNotifire para que funcione en modo claro y oscuro. El texto sobre el
// botón naranja es siempre oscuro (#1C1C1C).
Color get _onAccent => darkColor;

const int _pinLength = 4;

class ConfirmPinPass extends StatefulWidget {
  final int fiIDUnico;
  // backColor y darkColor se mantienen por compatibilidad con forgotpassword.dart;
  // la pantalla toma sus colores de ColorNotifire.
  final Color backColor;
  final Color darkColor;
  final String token;

  const ConfirmPinPass({
    Key? key,
    required this.fiIDUnico,
    required this.backColor,
    required this.darkColor,
    required this.token,
  }) : super(key: key);

  @override
  State<ConfirmPinPass> createState() => _ConfirmPinPassState();
}

class _ConfirmPinPassState extends State<ConfirmPinPass> {
  late ColorNotifire notifire;

  final TextEditingController _pinController = TextEditingController();
  final FocusNode _pinFocus = FocusNode();

  String get tokenApp => _pinController.text;

  @override
  void initState() {
    super.initState();
    _pinController.addListener(_onPinChanged);
    _pinFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _pinController.removeListener(_onPinChanged);
    _pinController.dispose();
    _pinFocus.dispose();
    super.dispose();
  }

  void _onPinChanged() {
    setState(() {});
    if (_pinController.text.length == _pinLength) {
      _pinFocus.unfocus();
    }
  }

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

  void compareTokens() {
    final pin = tokenApp.trim();

    if (pin.length < _pinLength) {
      _toastWarning('Llene el Campo Requerido');
      _pinFocus.requestFocus();
      return;
    }

    if (widget.token.trim() == pin) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => ChangePassword(fiIDUnico: widget.fiIDUnico),
        ),
      );
    } else {
      _toastWarning('Token no válido');
      _pinController.clear();
      _pinFocus.requestFocus();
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
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildIconoCorreo(),
                      const SizedBox(height: 28),
                      Text(
                        'Revisa tu correo.\nConfirma tu PIN.',
                        style: GoogleFonts.manrope(
                          fontWeight: FontWeight.w800,
                          color: _text,
                          fontSize: 28,
                          letterSpacing: -0.8,
                          height: 34 / 28,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Ingresa el código de 4 dígitos que recibiste por correo para continuar con el cambio de contraseña.',
                        style: _inter(_muted, 13, lineHeight: 19),
                      ),
                      const SizedBox(height: 28),
                      Text('PIN de 4 dígitos',
                          style: _inter(_text, 12,
                              weight: FontWeight.w600, lineHeight: 17)),
                      const SizedBox(height: 10),
                      _buildCampoPin(),
                      const SizedBox(height: 10),
                      Text(
                        'Puedes escribir o pegar el código completo.',
                        style: _inter(_muted, 11, lineHeight: 16),
                      ),
                      const SizedBox(height: 28),
                      _buildBotonConfirmar(),
                      const SizedBox(height: 28),
                      _buildAyudaCorreo(),
                      const SizedBox(height: 28),
                      Text(
                        'Después de confirmar, podrás crear tu nueva contraseña.',
                        style: _inter(_muted, 12, lineHeight: 17),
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
              icon: ConfirmPinIcon(CpIcons.arrowLeft, size: 22, color: _text),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Text('Confirmar PIN',
                  style: _inter(_text, 17,
                      weight: FontWeight.w700, lineHeight: 25)),
            ),
          ],
        ),
      );

  Widget _buildIconoCorreo() => Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: notifire.getpurplcolor,
          borderRadius: BorderRadius.circular(20),
        ),
        alignment: Alignment.center,
        child: ConfirmPinIcon(CpIcons.mailCheck,
            size: 30, color: notifire.getbluecolor),
      );

  // Cuatro casillas visibles sobre un único TextField invisible: así se puede
  // escribir dígito a dígito o pegar el código completo de una vez.
  Widget _buildCampoPin() {
    final pin = tokenApp;
    final activo = pin.length >= _pinLength ? _pinLength - 1 : pin.length;
    final mostrarFoco = _pinFocus.hasFocus || pin.isEmpty;

    final casillas = Row(
      children: [
        for (var i = 0; i < _pinLength; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: _buildCasilla(
              digito: i < pin.length ? pin[i] : null,
              resaltada: mostrarFoco && i == activo,
            ),
          ),
        ],
      ],
    );

    return SizedBox(
      height: 64,
      child: Stack(
        children: [
          Positioned.fill(child: IgnorePointer(child: casillas)),
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: TextField(
                controller: _pinController,
                focusNode: _pinFocus,
                autofocus: true,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(_pinLength),
                ],
                onSubmitted: (_) => compareTokens(),
                showCursor: false,
                enableInteractiveSelection: true,
                style: const TextStyle(color: Colors.transparent, height: 3),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  counterText: '',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCasilla({String? digito, required bool resaltada}) => Container(
        height: 64,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: notifire.getbackcolor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: resaltada
                ? notifire.getorangeprimerycolor
                : notifire.borderColor,
            width: 1,
          ),
        ),
        child: digito == null
            ? Text('—', style: _inter(_muted, 22))
            : Text(digito,
                style: GoogleFonts.manrope(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: _text,
                )),
      );

  Widget _buildBotonConfirmar() => SizedBox(
        width: double.infinity,
        height: 52,
        child: Material(
          color: notifire.getorangeprimerycolor,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              FocusScope.of(context).unfocus();
              compareTokens();
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Confirmar PIN',
                    style: _inter(_onAccent, 14, weight: FontWeight.w700)),
                const SizedBox(width: 12),
                ConfirmPinIcon(CpIcons.arrowRight, size: 18, color: _onAccent),
              ],
            ),
          ),
        ),
      );

  Widget _buildAyudaCorreo() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: notifire.getbackcolor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('¿No encuentras el código?',
                style: _inter(_text, 13,
                    weight: FontWeight.w600, lineHeight: 19)),
            const SizedBox(height: 8),
            Text(
              'Revisa la carpeta de spam o correo no deseado.',
              style: _inter(_muted, 12, lineHeight: 17),
            ),
          ],
        ),
      );
}
