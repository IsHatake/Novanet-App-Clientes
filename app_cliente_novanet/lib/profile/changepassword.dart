import 'dart:convert';

import 'package:cherry_toast/cherry_toast.dart';
import 'package:flutter/material.dart';
import 'package:app_cliente_novanet/models/UsuariosViewModel.dart';
import 'package:app_cliente_novanet/utils/string.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/color.dart';
import '../utils/colornotifire.dart';
import 'package:http/http.dart' as http;
import 'package:app_cliente_novanet/api.dart';

// Diseño "Novanet · Usuarios" aplicado a Cambiar contraseña. Los colores salen
// de ColorNotifire para que funcione en modo claro y oscuro. El texto del botón
// naranja es siempre oscuro (#1C1C1C en el diseño = darkColor de color.dart).
Color get _onAccent => darkColor;

const Color _successColor = Color(0xff00BF71);

class ChangePassword extends StatefulWidget {
  final int fiIDUnico;

  const ChangePassword({
    Key? key,
    required this.fiIDUnico,
  }) : super(key: key);

  @override
  State<ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends State<ChangePassword> {
  late ColorNotifire notifire;
  bool _obscureText2 = true;
  bool _obscureText3 = true;
  TextEditingController pcPassword = TextEditingController();
  TextEditingController pcPasswordConfirm = TextEditingController();
  bool show = false;
  String errorMessage = '';
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    // Solo para refrescar los indicadores visuales mientras se escribe.
    pcPassword.addListener(_onFieldsChanged);
    pcPasswordConfirm.addListener(_onFieldsChanged);
  }

  void _onFieldsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    pcPassword.removeListener(_onFieldsChanged);
    pcPasswordConfirm.removeListener(_onFieldsChanged);
    pcPassword.dispose();
    pcPasswordConfirm.dispose();
    super.dispose();
  }

  void _toggle2() {
    setState(() {
      _obscureText2 = !_obscureText2;
    });
  }

  void _toggle3() {
    setState(() {
      _obscureText3 = !_obscureText3;
    });
  }

  getdarkmodepreviousstate() async {
    final prefs = await SharedPreferences.getInstance();
    bool? previusstate = prefs.getBool("setIsDark");
    if (previusstate == null) {
      notifire.setIsDark = false;
    } else {
      notifire.setIsDark = previusstate;
    }
  }

  void _validate(BuildContext context, String pcPassword,
      String pcPasswordConfirm, Color backColor, Color darksColor) {
    if (_isSubmitting) return;
    if (!mounted) return;
    setState(() {
      show = true;
    });

    if (pcPassword.isEmpty || pcPasswordConfirm.isEmpty) {
      setState(() {
        errorMessage = 'Llene los Campos Vacios';
      });
      CherryToast.warning(
        backgroundColor: backColor,
        title: Text(
          errorMessage,
          style: TextStyle(color: darksColor),
          textAlign: TextAlign.start,
        ),
        borderRadius: 5,
      ).show(context);
      return;
    }

    if (pcPassword != pcPasswordConfirm) {
      setState(() {
        errorMessage = 'Las contraseñas no coinciden';
      });
      CherryToast.warning(
        backgroundColor: backColor,
        title: Text(
          errorMessage,
          style: TextStyle(color: darksColor),
          textAlign: TextAlign.start,
        ),
        borderRadius: 5,
      ).show(context);
      return;
    }

    if (pcPassword.length < 8) {
      setState(() {
        errorMessage = 'La contraseña debe tener al menos 8 caracteres';
      });
      CherryToast.warning(
        backgroundColor: backColor,
        title: Text(
          errorMessage,
          style: TextStyle(color: darksColor),
          textAlign: TextAlign.start,
        ),
        borderRadius: 5,
      ).show(context);
      return;
    }

    sendPass(context, pcPassword, pcPasswordConfirm, backColor, darksColor);
  }

  void _showUnexpectedError(Color backColor, Color darksColor) {
    if (!mounted) return;
    setState(() {
      show = true;
      errorMessage = 'Ha ocurrido un error Inesperado';
    });
    CherryToast.warning(
      backgroundColor: backColor,
      title: Text(
        'Ha ocurrido un error Inesperado',
        style: TextStyle(color: darksColor),
        textAlign: TextAlign.start,
      ),
      borderRadius: 5,
    ).show(context);
  }

  Future<void> sendPass(BuildContext context, String pcPassword,
      String pcPasswordConfirm, Color backColor, Color darksColor) async {
    setState(() {
      _isSubmitting = true;
      errorMessage = '';
    });
    try {
      UsuarioChangePass usuarioData = UsuarioChangePass(
          fcPassword: pcPassword,
          fiIdunico: widget.fiIDUnico);

      String usuarioJson = jsonEncode(usuarioData);

      final response = await http.post(
        Uri.parse('${apiUrl}Usuario/CambioContrasenia'),
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
          'Accept': 'application/json',
        },
        body: usuarioJson,
      );
      if (!mounted) return;
      if (response.statusCode == 200) {
        final decodedJson = jsonDecode(response.body);
        final codeStatus = decodedJson["code"];
        final messageStatus = decodedJson["message"];

        if (codeStatus.toString() == '200') {
          setState(() {
            show = true;
            errorMessage = 'Validación exitosa';
          });
          CherryToast.success(
            backgroundColor: backColor,
            title: Text(
              '$messageStatus',
              style: TextStyle(color: darksColor),
              textAlign: TextAlign.start,
            ),
            borderRadius: 5,
          ).show(context);

          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) Navigator.pop(context);
          });
        } else if (codeStatus.toString() == '409') {
          setState(() {
            show = true;
            errorMessage = '$messageStatus';
          });
          CherryToast.warning(
            backgroundColor: backColor,
            title: Text('$messageStatus',
                style: TextStyle(color: darksColor),
                textAlign: TextAlign.start),
            borderRadius: 5,
          ).show(context);

          return;
        } else {
          setState(() {
            show = true;
            errorMessage = '$messageStatus';
          });
          CherryToast.error(
            backgroundColor: backColor,
            title: Text('$messageStatus',
                style: TextStyle(color: darksColor),
                textAlign: TextAlign.start),
            borderRadius: 5,
          ).show(context);
        }
      } else {
        _showUnexpectedError(backColor, darksColor);
      }
    } catch (e) {
      _showUnexpectedError(backColor, darksColor);
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    notifire = Provider.of<ColorNotifire>(context, listen: true);

    return Scaffold(
      backgroundColor: notifire.getprimerycolor,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 10,
        backgroundColor: notifire.getprimerycolor,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: notifire.getdarkscolor),
        title: Text(
          CustomStrings.createnewpassword,
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            color: notifire.getdarkscolor,
            fontSize: 17,
            height: 25 / 17,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: notifire.getdarkscolor, size: 22),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.lock_outline_rounded,
                      color: notifire.getbluecolor, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    'Seguridad de la cuenta',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600,
                      color: notifire.getbluecolor,
                      fontSize: 11,
                      height: 16 / 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'Protege tu acceso\ncon una nueva clave.',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w800,
                  color: notifire.getdarkscolor,
                  fontSize: 28,
                  height: 41 / 28,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                CustomStrings.accessaccount,
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w400,
                  color: notifire.getdarkgreycolor,
                  fontSize: 13,
                  height: 19 / 13,
                ),
              ),
              const SizedBox(height: 24),
              _buildPasswordField(
                label: 'Nueva Contraseña',
                hint: 'Escribe tu nueva contraseña',
                controller: pcPassword,
                obscure: _obscureText3,
                onToggleVisibility: _toggle3,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 20),
              _buildPasswordField(
                label: CustomStrings.confirmnewpassword,
                hint: 'Repite tu nueva contraseña',
                controller: pcPasswordConfirm,
                obscure: _obscureText2,
                onToggleVisibility: _toggle2,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 16),
              _buildRequirementsCard(),
              if (show && errorMessage.isNotEmpty) ...[
                const SizedBox(height: 16),
                _buildMessagePill(),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: notifire.getorangeprimerycolor,
                    foregroundColor: _onAccent,
                    disabledBackgroundColor:
                        notifire.getorangeprimerycolor.withOpacity(0.6),
                    disabledForegroundColor: _onAccent,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _isSubmitting
                      ? SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: _onAccent,
                          ),
                        )
                      : Text(
                          CustomStrings.createpasswords,
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w600,
                            color: _onAccent,
                            fontSize: 14,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.shield_outlined,
                      color: notifire.getbluecolor, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Usa una contraseña que solo tú conozcas para mantener segura tu cuenta Novanet.',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w400,
                        color: notifire.getdarkgreycolor,
                        fontSize: 12,
                        height: 17 / 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submit() {
    _validate(context, pcPassword.text, pcPasswordConfirm.text,
        notifire.getbackcolor, notifire.getdarkscolor);
  }

  Widget _buildPasswordField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required bool obscure,
    required VoidCallback onToggleVisibility,
    TextInputAction? textInputAction,
    ValueChanged<String>? onSubmitted,
  }) {
    final OutlineInputBorder baseBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: notifire.borderColor, width: 1),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            color: notifire.getdarkscolor,
            fontSize: 12,
            height: 17 / 12,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          autofocus: false,
          obscureText: obscure,
          readOnly: _isSubmitting,
          textInputAction: textInputAction,
          onSubmitted: onSubmitted,
          cursorColor: notifire.getorangeprimerycolor,
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w400,
            fontSize: 13,
            height: 19 / 13,
            color: notifire.getdarkscolor,
          ),
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: notifire.getbackcolor,
            isDense: true,
            contentPadding: const EdgeInsets.all(16),
            hintStyle: GoogleFonts.inter(
              fontWeight: FontWeight.w400,
              color: notifire.getdarkgreycolor,
              fontSize: 13,
              height: 19 / 13,
            ),
            prefixIcon: Padding(
              padding: const EdgeInsets.only(left: 16, right: 10),
              child: Icon(Icons.lock_outline_rounded,
                  color: notifire.getdarkgreycolor, size: 18),
            ),
            prefixIconConstraints:
                const BoxConstraints(minWidth: 0, minHeight: 0),
            suffixIcon: IconButton(
              onPressed: onToggleVisibility,
              tooltip: obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
              icon: Icon(
                obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: notifire.getdarkgreycolor,
                size: 18,
              ),
            ),
            suffixIconConstraints:
                const BoxConstraints(minWidth: 0, minHeight: 0),
            border: baseBorder,
            enabledBorder: baseBorder,
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide:
                  BorderSide(color: notifire.getorangeprimerycolor, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRequirementsCard() {
    final bool hasLength = pcPassword.text.length >= 8;
    final bool matches = pcPasswordConfirm.text.isNotEmpty &&
        pcPassword.text == pcPasswordConfirm.text;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: notifire.getbackcolor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: notifire.borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildRequirementRow('Al menos 8 caracteres', hasLength),
          const SizedBox(height: 10),
          _buildRequirementRow('Las contraseñas coinciden', matches),
        ],
      ),
    );
  }

  Widget _buildRequirementRow(String text, bool ok) {
    final Color color = ok ? _successColor : notifire.getdarkgreycolor;
    return Row(
      children: [
        Icon(
          ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
          color: color,
          size: 18,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.inter(
              fontWeight: ok ? FontWeight.w600 : FontWeight.w400,
              color: ok ? notifire.getdarkscolor : notifire.getdarkgreycolor,
              fontSize: 12,
              height: 17 / 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMessagePill() {
    final bool success = errorMessage == 'Validación exitosa';
    final Color color = success ? _successColor : Colors.red;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.35), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            success
                ? Icons.check_circle_outline_rounded
                : Icons.error_outline_rounded,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              success ? CustomStrings.passwordmatch : errorMessage,
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w500,
                color: color,
                fontSize: 12,
                height: 17 / 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
