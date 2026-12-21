// ignore_for_file: unused_import

import 'dart:convert';

import 'package:cherry_toast/cherry_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app_cliente_novanet/api.dart';
import 'package:app_cliente_novanet/profile/confirmPinPass.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

import '../utils/color.dart';
import '../utils/colornotifire.dart';
import 'forgotpassword_icons.dart';

// Diseño "Novanet · Contraseña / Solicitar código". Todos los colores salen de
// ColorNotifire para que funcione en modo claro y oscuro. El texto sobre el
// botón naranja es siempre oscuro (#1C1C1C).
Color get _onAccent => darkColor;

class ForgotPassword extends StatefulWidget {
  const ForgotPassword({Key? key}) : super(key: key);

  @override
  State<ForgotPassword> createState() => _ForgotPasswordState();
}

class _ForgotPasswordState extends State<ForgotPassword> {
  late ColorNotifire notifire;
  TextEditingController emaiController = TextEditingController();
  bool _enviando = false;

  getdarkmodepreviousstate() async {
    final prefs = await SharedPreferences.getInstance();
    bool? previusstate = prefs.getBool("setIsDark");
    if (previusstate == null) {
      notifire.setIsDark = false;
    } else {
      notifire.setIsDark = previusstate;
    }
  }

  @override
  void dispose() {
    emaiController.dispose();
    super.dispose();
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

  Future<void> _validarCorreo(String email) async {
    if (_enviando) return;
    setState(() => _enviando = true);
    try {
      final response = await http.get(
          Uri.parse('${apiUrl}Usuario/EmailTokenPassword?email=$email'));
      if (!mounted) return;

      if (response.statusCode == 200) {
        String data = response.body;
        if (data.toString() == 'No encontrado') {
          _toastWarning('Correo no Encontrado');
        } else {
          var dataSplit = data.split(' ');
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => ConfirmPinPass(
                fiIDUnico: int.parse(dataSplit[1]),
                backColor: notifire.getbackcolor,
                darkColor: notifire.getdarkscolor,
                token: dataSplit[0],
              ),
            ),
          );
        }
      } else {
        _toastError('Ha Ocurrido un Error Inesperado');
      }
    } catch (e) {
      debugPrint('Error al solicitar código: $e');
      if (mounted) _toastError('Ha Ocurrido un Error Inesperado');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  void _onEnviar() {
    FocusScope.of(context).unfocus();
    final email = emaiController.text.trim();
    if (email.isNotEmpty) {
      _validarCorreo(email);
    } else {
      _toastWarning('Llene el campo vacio');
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
                      _buildIconoSeguridad(),
                      const SizedBox(height: 28),
                      Text(
                        'Una nueva contraseña.\nEl mismo acceso.',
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
                        'Escribe el correo de tu cuenta Novanet. Te enviaremos un código para verificar que eres tú.',
                        style: _inter(_muted, 13, lineHeight: 19),
                      ),
                      const SizedBox(height: 28),
                      Text('Correo electrónico',
                          style: _inter(_text, 12,
                              weight: FontWeight.w600, lineHeight: 17)),
                      const SizedBox(height: 8),
                      _buildCampoCorreo(),
                      const SizedBox(height: 28),
                      _buildBotonEnviar(),
                      const SizedBox(height: 28),
                      _buildSiguientePaso(),
                      const SizedBox(height: 28),
                      Text(
                        'Si no ves el correo, revisa la carpeta de spam o correo no deseado.',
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
              icon: ForgotPassIcon(FpIcons.arrowLeft, size: 22, color: _text),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Text('Cambiar contraseña',
                  style: _inter(_text, 17,
                      weight: FontWeight.w700, lineHeight: 25)),
            ),
          ],
        ),
      );

  Widget _buildIconoSeguridad() => Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: notifire.getpurplcolor,
          borderRadius: BorderRadius.circular(20),
        ),
        alignment: Alignment.center,
        child: ForgotPassIcon(FpIcons.key,
            size: 30, color: notifire.getbluecolor),
      );

  Widget _buildCampoCorreo() {
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: notifire.borderColor, width: 1),
    );
    return TextField(
      controller: emaiController,
      enabled: !_enviando,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.send,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: const [AutofillHints.email],
      onSubmitted: (_) => _onEnviar(),
      cursorColor: notifire.getbluecolor,
      style: _inter(_text, 14, lineHeight: 20),
      decoration: InputDecoration(
        filled: true,
        fillColor: notifire.getbackcolor,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintText: 'nombre@ejemplo.com',
        hintStyle: _inter(_muted, 14, lineHeight: 20),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 16, right: 12),
          child: ForgotPassIcon(FpIcons.mail, size: 18, color: _muted),
        ),
        prefixIconConstraints:
            const BoxConstraints(minWidth: 0, minHeight: 0),
        border: borde,
        enabledBorder: borde,
        disabledBorder: borde,
        focusedBorder: borde.copyWith(
          borderSide: BorderSide(color: notifire.getbluecolor, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildBotonEnviar() => SizedBox(
        width: double.infinity,
        height: 52,
        child: Material(
          color: notifire.getorangeprimerycolor,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _enviando ? null : _onEnviar,
            child: Center(
              child: _enviando
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.4, color: _onAccent),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Enviar código',
                            style: _inter(_onAccent, 14,
                                weight: FontWeight.w700)),
                        const SizedBox(width: 12),
                        ForgotPassIcon(FpIcons.arrowRight,
                            size: 18, color: _onAccent),
                      ],
                    ),
            ),
          ),
        ),
      );

  Widget _buildSiguientePaso() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: notifire.getbackcolor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('¿Qué sigue?',
                style: _inter(_text, 13,
                    weight: FontWeight.w600, lineHeight: 19)),
            const SizedBox(height: 8),
            Text(
              'Revisa tu correo e ingresa el código en la siguiente pantalla. Después podrás crear tu nueva contraseña.',
              style: _inter(_muted, 12, lineHeight: 17),
            ),
          ],
        ),
      );
}
