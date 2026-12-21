// ignore_for_file: library_private_types_in_public_api

import 'dart:convert';
import 'dart:math'; // Para mezclar las opciones

import 'package:app_cliente_novanet/models/PreguntasViewModel.dart';
import 'package:app_cliente_novanet/screens/adduserFamily.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:cherry_toast/cherry_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../utils/color.dart';
import 'preguntas_icons.dart';

// Diseño "Novanet · Validación / Preguntas". Todos los colores salen de
// ColorNotifire para que funcione en modo claro y oscuro. El texto sobre el
// botón naranja es siempre oscuro (#1C1C1C).
Color get _onAccent => darkColor;

class PreguntaFormScreen extends StatefulWidget {
  final String fcIdentidad;
  final int fiIDEquifax;
  final bool redireccion;
  final bool fbprincipal;

  const PreguntaFormScreen({
    Key? key,
    required this.fcIdentidad,
    required this.fiIDEquifax,
    required this.redireccion,
    required this.fbprincipal,
  }) : super(key: key);

  @override
  _PreguntaFormScreenState createState() => _PreguntaFormScreenState();
}

class _PreguntaFormScreenState extends State<PreguntaFormScreen> {
  late ColorNotifire notifire;
  late Future<List<Pregunta>> _preguntas;
  final Map<int, String> _selectedValues = {};

  /// Opciones ya mezcladas por pregunta. Se mezclan una sola vez al cargar
  /// para que no cambien de orden cada vez que la pantalla se redibuja.
  final Map<int, List<Resultado>> _opciones = {};

  bool _verificando = false;

  @override
  void initState() {
    super.initState();
    _preguntas = fetchPreguntas();
  }

  // ---------------------------------------------------------------- lógica

  Future<List<Pregunta>> fetchPreguntas() async {
    final response = await http.get(Uri.parse(
        'https://api.novanetgroup.com/api/Novanet/Usuario/Preguntas?fcIdentidad=${widget.fcIdentidad}'));

    if (response.statusCode == 200) {
      // Se decodifica como UTF-8 para que tildes y ¿ se vean bien aunque el
      // servidor no envíe charset.
      List jsonResponse = json.decode(utf8.decode(response.bodyBytes));
      final preguntas =
          jsonResponse.map((data) => Pregunta.fromJson(data)).toList();
      final random = Random();
      _opciones.clear();
      for (final p in preguntas) {
        _opciones[p.fiIDPregunta] = List<Resultado>.from(p.fcResultado)
          ..shuffle(random);
      }
      return preguntas;
    } else {
      throw Exception('Failed to load preguntas');
    }
  }

  void _reintentar() {
    setState(() {
      _selectedValues.clear();
      _preguntas = fetchPreguntas();
    });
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

  Future<void> _verifyAnswers() async {
    if (_verificando) return;

    if (_selectedValues.length < 3) {
      _toastWarning('Por favor, conteste todas las preguntas');
      return;
    }

    int aciertos = 0;
    _selectedValues.forEach((key, value) {
      if (json.decode(value)['value'] == true) {
        aciertos++;
      }
    });

    if (aciertos > 2) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => AdduserFamily(
            fiIDEquifax: widget.fiIDEquifax,
            redireccion: widget.redireccion,
            fbprincipal: widget.fbprincipal,
          ),
        ),
      );
    } else {
      setState(() => _verificando = true);
      _toastWarning('No hay suficientes respuestas correctas');

      await Future.delayed(const Duration(seconds: 3));

      if (mounted) Navigator.pop(context);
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
                child: FutureBuilder<List<Pregunta>>(
                  future: _preguntas,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return _buildCargando();
                    } else if (snapshot.hasError) {
                      return _buildMensaje(
                        'No pudimos cargar las preguntas.',
                        'Revisa tu conexión e inténtalo de nuevo.',
                        reintentar: true,
                      );
                    } else if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                      return _buildFormulario(snapshot.data!);
                    } else {
                      return _buildMensaje(
                        'No hay preguntas disponibles.',
                        'No encontramos preguntas de verificación para esta cuenta.',
                      );
                    }
                  },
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
              icon: PreguntasIcon(PqIcons.arrowLeft, size: 22, color: _text),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Text('Verificar cuenta',
                  style: _inter(_text, 17,
                      weight: FontWeight.w700, lineHeight: 25)),
            ),
          ],
        ),
      );

  Widget _buildEncabezado() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: notifire.getpurplcolor,
              borderRadius: BorderRadius.circular(18),
            ),
            child:
                PreguntasIcon(PqIcons.shieldCheck, size: 28, color: _accentText),
          ),
          const SizedBox(height: 24),
          Text('Un paso antes\nde conectarte.', style: _titulo(28, 34)),
          const SizedBox(height: 8),
          Text(
            'Responde estas preguntas sobre la cuenta del usuario principal para continuar con tu registro.',
            style: _inter(_muted, 13, lineHeight: 19),
          ),
        ],
      );

  Widget _buildCargando() => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildEncabezado(),
            const SizedBox(height: 48),
            Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                    strokeWidth: 2.6, color: notifire.getorangeprimerycolor),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text('Cargando preguntas…',
                  style: _inter(_muted, 12, lineHeight: 17)),
            ),
          ],
        ),
      );

  Widget _buildMensaje(String titulo, String detalle,
          {bool reintentar = false}) =>
      SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildEncabezado(),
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
                  Text(titulo,
                      style: _inter(_text, 13,
                          weight: FontWeight.w600, lineHeight: 19)),
                  const SizedBox(height: 8),
                  Text(detalle, style: _inter(_muted, 12, lineHeight: 17)),
                ],
              ),
            ),
            if (reintentar) ...[
              const SizedBox(height: 24),
              _botonPrincipal('Reintentar', _reintentar),
            ],
          ],
        ),
      );

  Widget _buildFormulario(List<Pregunta> preguntas) {
    final total = preguntas.length;
    final respondidas =
        preguntas.where((p) => _selectedValues.containsKey(p.fiIDPregunta)).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildEncabezado(),
          const SizedBox(height: 24),
          _buildAvance(respondidas, total),
          const SizedBox(height: 24),
          for (var i = 0; i < preguntas.length; i++) ...[
            if (i > 0) const SizedBox(height: 24),
            _buildPregunta(preguntas[i], i + 1),
          ],
          const SizedBox(height: 24),
          _botonPrincipal('Verificar respuestas', _verifyAnswers),
          const SizedBox(height: 24),
          Text(
            respondidas < total
                ? 'Selecciona una respuesta para cada pregunta.'
                : 'Listo. Toca “Verificar respuestas” para continuar.',
            style: _inter(_muted, 11, lineHeight: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildAvance(int respondidas, int total) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$respondidas de $total respondidas',
              style: _inter(_accentText, 12,
                  weight: FontWeight.w600, lineHeight: 17)),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 4,
                    decoration: BoxDecoration(
                      color: i < respondidas
                          ? notifire.getorangeprimerycolor
                          : notifire.borderColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      );

  Widget _buildPregunta(Pregunta pregunta, int numero) {
    final seleccion = _selectedValues[pregunta.fiIDPregunta];
    final opciones = _opciones[pregunta.fiIDPregunta] ?? pregunta.fcResultado;
    String? textoSeleccion;
    for (final o in opciones) {
      if (o.uniqueValue == seleccion) textoSeleccion = o.text;
    }
    final respondida = textoSeleccion != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('PREGUNTA ${numero.toString().padLeft(2, '0')}',
            style: _inter(_muted, 10, weight: FontWeight.w600, lineHeight: 15)),
        const SizedBox(height: 10),
        Text(pregunta.fcPregunta,
            style: _inter(_text, 14, weight: FontWeight.w600, lineHeight: 20)),
        const SizedBox(height: 10),
        Semantics(
          button: true,
          label: pregunta.fcPregunta,
          value: textoSeleccion ?? 'Sin responder',
          child: Material(
            color: notifire.getbackcolor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: respondida
                    ? notifire.getorangeprimerycolor
                    : notifire.borderColor,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _verificando
                  ? null
                  : () => _elegirOpcion(pregunta, opciones, seleccion),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        textoSeleccion ?? 'Selecciona una opción',
                        style: _inter(respondida ? _text : _muted, 13,
                            lineHeight: 19),
                      ),
                    ),
                    const SizedBox(width: 12),
                    PreguntasIcon(PqIcons.chevronDown,
                        size: 16, color: _accentText),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _elegirOpcion(
      Pregunta pregunta, List<Resultado> opciones, String? actual) async {
    FocusScope.of(context).unfocus();
    final elegido = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: notifire.getprimerycolor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.75),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: notifire.borderColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(pregunta.fcPregunta,
                    style: _inter(_text, 15,
                        weight: FontWeight.w700, lineHeight: 21)),
                const SizedBox(height: 16),
                for (final o in opciones) ...[
                  _opcionHoja(o, o.uniqueValue == actual),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    if (elegido != null && mounted) {
      setState(() => _selectedValues[pregunta.fiIDPregunta] = elegido);
    }
  }

  Widget _opcionHoja(Resultado opcion, bool seleccionada) => Material(
        color: notifire.getbackcolor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: seleccionada
                ? notifire.getorangeprimerycolor
                : notifire.borderColor,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.pop(context, opcion.uniqueValue),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Text(opcion.text,
                      style: _inter(_text, 13,
                          weight:
                              seleccionada ? FontWeight.w600 : FontWeight.w400,
                          lineHeight: 19)),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: seleccionada
                          ? notifire.getorangeprimerycolor
                          : notifire.borderColor,
                      width: seleccionada ? 5 : 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  // ---------------------------------------------------------------- comunes

  Widget _botonPrincipal(String texto, VoidCallback onTap) => SizedBox(
        width: double.infinity,
        height: 52,
        child: Material(
          color: notifire.getorangeprimerycolor,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _verificando ? null : onTap,
            child: Center(
              child: _verificando
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.4, color: _onAccent),
                    )
                  : Text(texto,
                      style: _inter(_onAccent, 14, weight: FontWeight.w700)),
            ),
          ),
        ),
      );
}
