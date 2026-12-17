// ignore_for_file: file_names

import 'package:cherry_toast/cherry_toast.dart';
import 'package:flutter/material.dart';
import 'package:app_cliente_novanet/screens/confirmPINFamily.dart';
import 'package:app_cliente_novanet/service/usuarioService.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/color.dart';
import '../utils/colornotifire.dart';

// Diseño "Novanet · Usuarios / Agregar familiar". Los colores salen de
// ColorNotifire para que funcione en modo claro y oscuro. El texto del botón
// naranja es siempre oscuro (#1C1C1C en el diseño = darkColor de color.dart).
Color get _onAccent => darkColor;

class AdduserFamily extends StatefulWidget {
  final int fiIDEquifax;
  final bool  redireccion;
  final bool fbprincipal;
  const AdduserFamily({Key? key, required this.fiIDEquifax, required this.redireccion, required this.fbprincipal}) : super(key: key);

  @override
  State<AdduserFamily> createState() => _AdduserFamilyState();
}

class _AdduserFamilyState extends State<AdduserFamily> {
  late ColorNotifire notifire;
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;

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
  void initState() {
    super.initState();
  }

  final TextEditingController _nombreCompletoController =
      TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _contraseniaController = TextEditingController();
  final TextEditingController _contraseniaconfirmarController =
      TextEditingController();

  Future<void> validacionCampos() async {
    String nombreCompleto = _nombreCompletoController.text;
    String contrasenia = _contraseniaController.text;
    String contraseniaConfirmar = _contraseniaconfirmarController.text;
    String email = _emailController.text;
    String errorMessage = '';

    if (contrasenia.isEmpty ||
        contraseniaConfirmar.isEmpty ||
        nombreCompleto.isEmpty ||
        email.isEmpty) {
      CherryToast.warning(
        backgroundColor: notifire.getbackcolor,
        title: Text('Complete los campos vacíos por favor',
            style: TextStyle(color: notifire.getdarkscolor),
            textAlign: TextAlign.start),
        borderRadius: 5,
      ).show(context);
      return;
    }

    if (contrasenia != contraseniaConfirmar) {
      setState(() {
        errorMessage = 'Las contraseñas no coinciden';
      });
      CherryToast.warning(
        backgroundColor: notifire.getbackcolor,
        title: Text(
          errorMessage,
          style: TextStyle(color: notifire.getdarkscolor),
          textAlign: TextAlign.start,
        ),
        borderRadius: 5,
      ).show(context);
      return;
    }

    if (contrasenia.length < 8) {
      setState(() {
        errorMessage = 'La contraseña debe tener al menos 8 caracteres';
      });
      CherryToast.warning(
        backgroundColor: notifire.getbackcolor,
        title: Text(
          errorMessage,
          style: TextStyle(color: notifire.getdarkscolor),
          textAlign: TextAlign.start,
        ),
        borderRadius: 5,
      ).show(context);
      return;
    }

    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email)) {
      setState(() {
        errorMessage = 'Ingrese un correo electrónico válido';
      });
      CherryToast.warning(
        backgroundColor: notifire.getbackcolor,
        title: Text(
          errorMessage,
          style: TextStyle(color: notifire.getdarkscolor),
          textAlign: TextAlign.start,
        ),
        borderRadius: 5,
      ).show(context);
      return;
    }

    String token = await fetchTokenAPI(
      context,
      notifire.getbackcolor,
      notifire.getdarkscolor,
      email,
    );

    if (token.isEmpty) {
      setState(() {
        errorMessage = 'No se ha podido Conectar al Servidor';
      });
      CherryToast.warning(
        backgroundColor: notifire.getbackcolor,
        title: Text(
          errorMessage,
          style: TextStyle(color: notifire.getdarkscolor),
          textAlign: TextAlign.start,
        ),
        borderRadius: 5,
      ).show(context);
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => confirmPINFamily(
          contrasenia: contrasenia,
          fcNombreUsuario: nombreCompleto,
          fcCorreo: email,
          fiIdcliente: widget.fiIDEquifax,
          backColor: notifire.getbackcolor,
          darkColor: notifire.getdarkscolor,

          tokenApi: token,
          redireccion: widget.redireccion,
          fbprincipal: widget.fbprincipal,

        ),
      ),
    );
  }

  bool inputsVisibles = false;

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
          'Agregar familiar',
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
              Text(
                '01 Datos personales / 02 Verificación',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  color: notifire.getbluecolor,
                  fontSize: 11,
                  height: 16 / 11,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Un acceso para\nlos tuyos.',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w800,
                  color: notifire.getdarkscolor,
                  fontSize: 28,
                  height: 41 / 28,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Crea un usuario familiar para compartir tu cuenta Novanet.',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w400,
                  color: notifire.getdarkgreycolor,
                  fontSize: 13,
                  height: 19 / 13,
                ),
              ),
              const SizedBox(height: 24),
              _buildField(
                label: 'Nombre completo',
                hint: 'Escribe su nombre',
                controller: _nombreCompletoController,
                icon: Icons.person_outline,
                keyboardType: TextInputType.name,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 20),
              _buildField(
                label: 'Correo electrónico',
                hint: 'nombre@ejemplo.com',
                controller: _emailController,
                icon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 20),
              _buildField(
                label: 'Contraseña',
                hint: 'Crea una contraseña',
                controller: _contraseniaController,
                isPassword: true,
                isVisible: _isPasswordVisible,
                onToggleVisibility: () {
                  setState(() {
                    _isPasswordVisible = !_isPasswordVisible;
                  });
                },
                helper: 'Usa al menos 8 caracteres.',
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 20),
              _buildField(
                label: 'Confirmar contraseña',
                hint: 'Repite la contraseña',
                controller: _contraseniaconfirmarController,
                isPassword: true,
                isVisible: _isConfirmPasswordVisible,
                onToggleVisibility: () {
                  setState(() {
                    _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
                  });
                },
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    validacionCampos();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: notifire.getorangeprimerycolor,
                    foregroundColor: _onAccent,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(
                    'Continuar a verificación',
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
                      'En el siguiente paso confirmarás el PIN para completar el registro.',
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

  Widget _buildField({
    required String label,
    required String hint,
    required TextEditingController controller,
    IconData? icon,
    bool isPassword = false,
    bool isVisible = false,
    VoidCallback? onToggleVisibility,
    String? helper,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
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
          obscureText: isPassword && !isVisible,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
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
            suffixIcon: isPassword
                ? IconButton(
                    onPressed: onToggleVisibility,
                    tooltip: isVisible
                        ? 'Ocultar contraseña'
                        : 'Mostrar contraseña',
                    icon: Icon(
                      isVisible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: notifire.getdarkgreycolor,
                      size: 18,
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.only(right: 16, left: 10),
                    child: Icon(icon,
                        color: notifire.getdarkgreycolor, size: 18),
                  ),
            suffixIconConstraints:
                const BoxConstraints(minWidth: 0, minHeight: 0),
            border: baseBorder,
            enabledBorder: baseBorder,
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                  color: notifire.getorangeprimerycolor, width: 1.5),
            ),
          ),
        ),
        if (helper != null) ...[
          const SizedBox(height: 8),
          Text(
            helper,
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w400,
              color: notifire.getdarkgreycolor,
              fontSize: 11,
              height: 16 / 11,
            ),
          ),
        ],
      ],
    );
  }
}
