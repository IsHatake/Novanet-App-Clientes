import 'dart:convert';
import 'package:app_cliente_novanet/api.dart';
import 'package:cherry_toast/cherry_toast.dart';
import 'package:cherry_toast/resources/arrays.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

import '../utils/color.dart';
import 'referidos_icons.dart';

// Diseño "Novanet · Referidos / Referir amigo". Todos los colores salen de
// ColorNotifire para que funcione en modo claro y oscuro. El texto sobre el
// botón naranja es siempre oscuro (#1C1C1C en el diseño = darkColor).
Color get _onAccent => darkColor;

class ReferirScreen extends StatefulWidget {
  const ReferirScreen({Key? key}) : super(key: key);

  @override
  // ignore: library_private_types_in_public_api
  _ReferirScreenState createState() => _ReferirScreenState();
}

class _ReferirScreenState extends State<ReferirScreen> {
  late ColorNotifire notifire;
  final TextEditingController name = TextEditingController();
  final TextEditingController numberphone = TextEditingController();
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _phoneFocus = FocusNode();
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(() => setState(() {}));
    _phoneFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    name.dispose();
    numberphone.dispose();
    _nameFocus.dispose();
    _phoneFocus.dispose();
    super.dispose();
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
    notifire = Provider.of<ColorNotifire>(context);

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
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => FocusScope.of(context).unfocus(),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 64,
                          width: 64,
                          decoration: BoxDecoration(
                            color: notifire.getpurplcolor,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Center(
                            child: ReferidosIcon(RfIcons.userPlus,
                                size: 30, color: _accent),
                          ),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          'Una buena conexión empieza contigo.',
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
                          'Comparte Novanet con alguien que conoces. Ingresa sus datos para registrar el referido.',
                          style: _inter(_muted, 13, lineHeight: 19),
                        ),
                        const SizedBox(height: 28),
                        _buildField(
                          label: 'Nombre del referido',
                          hint: 'Escribe su nombre completo',
                          icon: RfIcons.user,
                          controller: name,
                          focusNode: _nameFocus,
                          keyboardType: TextInputType.name,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          onSubmitted: (_) => _phoneFocus.requestFocus(),
                        ),
                        const SizedBox(height: 22),
                        _buildField(
                          label: 'Número de teléfono',
                          hint: 'Ej. 98765432',
                          icon: RfIcons.phone,
                          controller: numberphone,
                          focusNode: _phoneFocus,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.done,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(8),
                          ],
                          onSubmitted: (_) => _validarYEnviar(),
                        ),
                        const SizedBox(height: 8),
                        Text('8 dígitos, sin código de país.',
                            style: _inter(_muted, 11, lineHeight: 16)),
                        const SizedBox(height: 28),
                        _buildSubmitButton(),
                        const SizedBox(height: 28),
                        Text('Podrás consultar su estado desde Mis referidos.',
                            style: _inter(_muted, 12, lineHeight: 17)),
                      ],
                    ),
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
              icon: ReferidosIcon(RfIcons.arrowLeft, size: 22, color: _text),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Text('Referir a un amigo',
                  style: _inter(_text, 17,
                      weight: FontWeight.w700, lineHeight: 25)),
            ),
          ],
        ),
      );

  Widget _buildField({
    required String label,
    required String hint,
    required String icon,
    required TextEditingController controller,
    required FocusNode focusNode,
    required TextInputType keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    TextInputAction? textInputAction,
    List<TextInputFormatter>? inputFormatters,
    ValueChanged<String>? onSubmitted,
  }) {
    final focused = focusNode.hasFocus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: _inter(_text, 12, weight: FontWeight.w600, lineHeight: 17)),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: focusNode.requestFocus,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: notifire.getbackcolor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: focused ? _accent : notifire.borderColor,
                width: focused ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                ReferidosIcon(icon, size: 18, color: _accent),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    keyboardType: keyboardType,
                    textCapitalization: textCapitalization,
                    textInputAction: textInputAction,
                    inputFormatters: inputFormatters,
                    onSubmitted: onSubmitted,
                    cursorColor: _accent,
                    style: _inter(_text, 13, lineHeight: 19),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      hintText: hint,
                      hintStyle: _inter(_muted, 13, lineHeight: 19),
                      contentPadding: const EdgeInsets.symmetric(vertical: 18),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubmitButton() => SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed: _enviando ? null : _validarYEnviar,
          style: ElevatedButton.styleFrom(
            backgroundColor: notifire.getorangeprimerycolor,
            disabledBackgroundColor:
                (notifire.getorangeprimerycolor as Color).withOpacity(0.6),
            foregroundColor: _onAccent,
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: _enviando
              ? SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.2, color: _onAccent),
                )
              : Text('Registrar referido',
                  style: _inter(_onAccent, 14, weight: FontWeight.w700)),
        ),
      );

  Future<void> _validarYEnviar() async {
    if (_enviando) return;
    FocusScope.of(context).unfocus();

    if (name.text.trim().isEmpty || numberphone.text.trim().isEmpty) {
      _showToast('Por favor, llene todos los campos', isError: true);
      return;
    }

    if (numberphone.text.length != 8 ||
        !RegExp(r'^[0-9]{8}$').hasMatch(numberphone.text)) {
      _showToast('El número debe ser exactamente 8 dígitos numéricos',
          isError: true);
      return;
    }

    setState(() => _enviando = true);

    final prefs = await SharedPreferences.getInstance();
    var fiIDCliente = prefs.getString("fiIDCliente") ?? '0';

    var referido = {
      'fiIdequifaxClienteReferente': int.parse(fiIDCliente),
      'fcNombreReferido': name.text.trim(),
      'fcNumeroTelefono': numberphone.text, // No prefix added here
    };

    String jsonCreate = jsonEncode(referido);

    try {
      final response = await http.post(
        Uri.parse('${apiUrl}Usuario/ReferirCliente'),
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
          'Accept': 'application/json',
        },
        body: jsonCreate,
      );

      final decodedJson = jsonDecode(response.body);
      final codeStatus = decodedJson["code"];
      final messageStatus = decodedJson["message"].toString();

      if (!mounted) return;
      if (response.statusCode == 200 && codeStatus.toString() == '200') {
        _showToast(messageStatus, isSuccess: true);
        setState(() {
          name.clear();
          numberphone.clear();
        });
      } else {
        _showToast(messageStatus,
            isError: codeStatus.toString() != '409',
            isWarning: codeStatus.toString() == '409');
      }
    } catch (e) {
      if (mounted) {
        _showToast('Error inesperado al enviar la solicitud', isError: true);
      }
      debugPrint('Error: $e');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  void _showToast(String message,
      {bool isError = false, bool isWarning = false, bool isSuccess = false}) {
    CherryToast(
      themeColor: notifire.getbackcolor,
      backgroundColor: notifire.getbackcolor,
      title: Text(
        message,
        style: _inter(_text, 13),
        textAlign: TextAlign.start,
      ),
      borderRadius: 8,
      animationType: AnimationType.fromTop,
      toastDuration: const Duration(seconds: 3),
      icon: isSuccess
          ? Icons.check_circle
          : isWarning
              ? Icons.warning
              : Icons.error,
      iconColor: isSuccess
          ? Colors.green
          : isWarning
              ? Colors.orange
              : Colors.red,
    ).show(context);
  }
}
