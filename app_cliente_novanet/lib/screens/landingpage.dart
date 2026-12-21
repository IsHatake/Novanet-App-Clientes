import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app_cliente_novanet/login/login.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:provider/provider.dart';

import '../utils/color.dart';
import 'landingpage_icons.dart';

// Diseño "Novanet · Bienvenida". Todos los colores salen de ColorNotifire
// para que funcione en modo claro y oscuro. El naranja de marca y el texto
// sobre él (#1C1C1C) son iguales en ambos modos.
Color get _onAccent => darkColor;

class LandingPage extends StatefulWidget {
  const LandingPage({Key? key}) : super(key: key);

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage>
    with TickerProviderStateMixin {
  late ColorNotifire notifire;

  // Entrada escalonada de los bloques al abrir la pantalla.
  late final AnimationController _entrada = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400));
  // Ciclo continuo: ondas tipo radar, respiración del centro y señal Wi-Fi.
  late final AnimationController _pulso = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2800));

  bool _animacionesIniciadas = false;
  bool _presionado = false;

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animacionesIniciadas) return;
    _animacionesIniciadas = true;
    // Respeta la opción del sistema de reducir animaciones.
    if (MediaQuery.of(context).disableAnimations) {
      _entrada.value = 1;
    } else {
      _entrada.forward();
      _pulso.repeat();
    }
  }

  @override
  void dispose() {
    _entrada.dispose();
    _pulso.dispose();
    super.dispose();
  }

  // Aparece desde abajo con desvanecido; cada bloque empieza un poco después.
  Widget _aparecer(int orden, Widget child) {
    final inicio = (orden * 0.11).clamp(0.0, 0.6);
    final anim = CurvedAnimation(
      parent: _entrada,
      curve: Interval(inicio, (inicio + 0.45).clamp(0.0, 1.0),
          curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.18), end: Offset.zero)
            .animate(anim),
        child: child,
      ),
    );
  }

  Future<void> _checkForUpdate() async {
    try {
      final AppUpdateInfo updateInfo = await InAppUpdate.checkForUpdate();
      if (updateInfo.updateAvailability == UpdateAvailability.updateAvailable) {
        await InAppUpdate.performImmediateUpdate();
      }
    } catch (_) {
      // Sin Play Store o sin conexión: se continúa sin actualizar.
    }
  }

  void _irALogin() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const Login()),
    );
  }

  TextStyle _inter(Color color, double size,
          {FontWeight weight = FontWeight.w400,
          double? lineHeight,
          double letterSpacing = 0}) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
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
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 32),
              child: ConstrainedBox(
                // Ocupa toda la pantalla para que el botón quede abajo; en
                // pantallas pequeñas se puede desplazar.
                constraints: BoxConstraints(
                  minHeight: math.max(0.0, constraints.maxHeight - 50),
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _aparecer(0, Text(
                        'novanet',
                        style: GoogleFonts.manrope(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: _text,
                          letterSpacing: -1,
                          height: 34 / 28,
                        ),
                      )),
                      const SizedBox(height: 24),
                      _buildConexion(),
                      const SizedBox(height: 24),
                      _buildMensaje(),
                      const Spacer(),
                      const SizedBox(height: 24),
                      _aparecer(5, _buildBotonIniciarSesion()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Ondas concéntricas con el centro naranja y el ícono de Wi-Fi. Al entrar,
  // el centro crece con un leve rebote; luego salen ondas tipo radar y el
  // centro "respira".
  Widget _buildConexion() {
    Widget onda(double size) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: notifire.borderColor, width: 1),
          ),
        );

    final crecer = CurvedAnimation(
      parent: _entrada,
      curve: const Interval(0.08, 0.6, curve: Curves.easeOutBack),
    );
    final ondasEntrada = CurvedAnimation(
      parent: _entrada,
      curve: const Interval(0.2, 0.75, curve: Curves.easeOutCubic),
    );

    return SizedBox(
      width: double.infinity,
      height: 258,
      child: Center(
        child: SizedBox(
          width: 258,
          height: 258,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _OndasRadarPainter(
                    animation: _pulso,
                    color: notifire.getorangeprimerycolor,
                  ),
                ),
              ),
              FadeTransition(
                opacity: ondasEntrada,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.7, end: 1).animate(ondasEntrada),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [onda(236), onda(184)],
                  ),
                ),
              ),
              ScaleTransition(
                scale: crecer,
                child: AnimatedBuilder(
                  animation: _pulso,
                  builder: (context, child) {
                    final v = math.sin(_pulso.value * 2 * math.pi);
                    return Transform.scale(scale: 1 + 0.035 * v, child: child);
                  },
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: notifire.getorangeprimerycolor,
                      boxShadow: [
                        BoxShadow(
                          color: notifire.getorangeprimerycolor
                              .withOpacity(notifire.isDark ? 0.28 : 0.22),
                          blurRadius: 36,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: LandingWifiAnimado(
                        animation: _pulso, size: 62, color: _onAccent),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMensaje() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _aparecer(2, Text(
            'BIENVENIDO A NOVANET',
            style: _inter(notifire.getbluecolor, 10,
                weight: FontWeight.w600, letterSpacing: 1.4),
          )),
          const SizedBox(height: 16),
          _aparecer(3, Text(
            'Más velocidad.\nMás cerca\nde los tuyos.',
            style: GoogleFonts.manrope(
              fontSize: 40,
              fontWeight: FontWeight.w800,
              color: _text,
              letterSpacing: -1.3,
              height: 44 / 40,
            ),
          )),
          const SizedBox(height: 16),
          _aparecer(4, Text(
            'Tu internet, tus pagos y tus servicios.\nTodo en un mismo lugar.',
            style: _inter(_muted, 14, lineHeight: 21),
          )),
        ],
      );

  // Botón con leve hundimiento al tocarlo y la flecha que invita a avanzar.
  Widget _buildBotonIniciarSesion() => AnimatedScale(
        scale: _presionado ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: Material(
            color: notifire.getorangeprimerycolor,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _irALogin,
              onHighlightChanged: (v) => setState(() => _presionado = v),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Iniciar sesión',
                      style: _inter(_onAccent, 15, weight: FontWeight.w700)),
                  const SizedBox(width: 12),
                  AnimatedBuilder(
                    animation: _pulso,
                    builder: (context, child) {
                      // Dos empujoncitos de la flecha al inicio de cada ciclo.
                      final t = _pulso.value;
                      final dx = t < 0.3 ? 4 * math.sin(t / 0.3 * 2 * math.pi).abs() : 0.0;
                      return Transform.translate(
                          offset: Offset(dx, 0), child: child);
                    },
                    child: LandingIcon(LpIcons.arrowRight,
                        size: 20, color: _onAccent),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

// Ondas que salen del centro naranja y se desvanecen al llegar al borde,
// como una señal que se emite.
class _OndasRadarPainter extends CustomPainter {
  final Animation<double> animation;
  final Color color;
  _OndasRadarPainter({required this.animation, required this.color})
      : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    const radioInicial = 60.0;
    final radioFinal = size.shortestSide / 2;
    for (var k = 0; k < 2; k++) {
      final t = (animation.value + k * 0.5) % 1.0;
      final avance = Curves.easeOut.transform(t);
      final radio = radioInicial + (radioFinal - radioInicial) * avance;
      final opacidad = (1 - t) * 0.45;
      canvas.drawCircle(
        centro,
        radio,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = color.withOpacity(opacidad),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OndasRadarPainter old) =>
      color != old.color || animation != old.animation;
}
