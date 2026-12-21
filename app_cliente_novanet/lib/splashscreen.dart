import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:app_cliente_novanet/screens/landingpage.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:app_cliente_novanet/utils/media.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Pantalla de carga con la misma estética del login: fondo y colores de
// ColorNotifire, logo según el modo claro u oscuro, tipografía Manrope/Inter
// y el acento ámbar de Novanet. Al terminar la carga hace zoom al logo para
// entrar suavemente a LandingPage. Respeta la opción del sistema de reducir
// animaciones.
class Splashscreen extends StatefulWidget {
  const Splashscreen({Key? key}) : super(key: key);

  @override
  State<Splashscreen> createState() => _SplashscreenState();
}

class _SplashscreenState extends State<Splashscreen>
    with TickerProviderStateMixin {
  late ColorNotifire notifire;
<<<<<<< Updated upstream
=======
  Timer? _navigationTimer;
  bool _animacionesIniciadas = false;
  bool _sinAnimaciones = false;
  bool _navegando = false;

  // Entrada del logo y del indicador de carga.
  late final AnimationController _entrada = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  // Salida con zoom del logo como entrando a la app.
  late final AnimationController _salida = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
>>>>>>> Stashed changes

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
    getdarkmodepreviousstate();
<<<<<<< Updated upstream
    Timer(
      const Duration(seconds: 3),
      () => Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const LandingPage(),
=======
    // Inicia el zoom un poco antes de cumplir los 3 segundos para que
    // la transición hacia LandingPage termine justo al completar la carga.
    _navigationTimer = Timer(
      const Duration(milliseconds: 2350),
      _iniciarSalidaYNavegar,
    );
  }

  Future<void> _iniciarSalidaYNavegar() async {
    if (!mounted || _navegando) return;
    _navegando = true;

    if (!_sinAnimaciones) {
      try {
        await _salida.forward();
      } catch (_) {
        return;
      }
    }

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: _sinAnimaciones
            ? Duration.zero
            : const Duration(milliseconds: 280),
        pageBuilder: (_, __, ___) => const LandingPage(),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(
          opacity: animation,
          child: child,
>>>>>>> Stashed changes
        ),
      ),
    );
  }

  @override
<<<<<<< Updated upstream
=======
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sinAnimaciones = MediaQuery.of(context).disableAnimations;
    if (_animacionesIniciadas) return;
    _animacionesIniciadas = true;
    if (_sinAnimaciones) {
      _entrada.value = 1.0;
    } else {
      _entrada.forward();
    }
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _entrada.dispose();
    _salida.dispose();
    super.dispose();
  }

  // Mismo logo que el login: claro u oscuro según notifire.
  String get _logo => notifire.isDark
      ? 'images/logo_novanet_oscuro.png'
      : 'images/logo_novanet_claro.png';

  // El logo entra con un pequeño rebote y, al terminar la carga, hace zoom
  // hacia adelante mientras se desvanece suavemente.
  Widget _aparecerLogo(Widget child) {
    final escalaEntrada = CurvedAnimation(
      parent: _entrada,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOutBack),
    );
    final opacidadEntrada = CurvedAnimation(
      parent: _entrada,
      curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
    );
    final zoomSalida = CurvedAnimation(
      parent: _salida,
      curve: Curves.easeInCubic,
    );
    final desvanecerSalida = CurvedAnimation(
      parent: _salida,
      curve: const Interval(0.45, 1.0, curve: Curves.easeIn),
    );

    return AnimatedBuilder(
      animation: Listenable.merge([_entrada, _salida]),
      builder: (context, child) {
        final double inOpacity =
            opacidadEntrada.value.clamp(0.0, 1.0).toDouble();
        final double outOpacity =
            (1.0 - desvanecerSalida.value).clamp(0.0, 1.0).toDouble();
        final double opacity =
            (inOpacity * outOpacity).clamp(0.0, 1.0).toDouble();
        final double scaleIn = 0.82 + 0.18 * escalaEntrada.value;
        final double scaleOut = 1.0 + 3.2 * zoomSalida.value;
        final double offsetY = -14.0 * (1.0 - escalaEntrada.value);

        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(0.0, offsetY),
            child: Transform.scale(
              scale: scaleIn * scaleOut,
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }

  // El indicador aparece después del logo y se oculta al empezar el zoom.
  Widget _aparecerTarde(Widget child) {
    final animEntrada = CurvedAnimation(
      parent: _entrada,
      curve: const Interval(0.45, 1.0, curve: Curves.easeOutCubic),
    );
    final animSalida = CurvedAnimation(
      parent: _salida,
      curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
    );

    return AnimatedBuilder(
      animation: Listenable.merge([_entrada, _salida]),
      builder: (context, child) {
        final double inVal = animEntrada.value.clamp(0.0, 1.0).toDouble();
        final double outVal =
            (1.0 - animSalida.value).clamp(0.0, 1.0).toDouble();
        final double opacity = (inVal * outVal).clamp(0.0, 1.0).toDouble();
        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(0.0, 12.0 * (1.0 - inVal)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  @override
>>>>>>> Stashed changes
  Widget build(BuildContext context) {
    notifire = Provider.of<ColorNotifire>(context, listen: true);
    height = MediaQuery.of(context).size.height;
    width = MediaQuery.of(context).size.width;
    final accent = notifire.getorangeprimerycolor;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (notifire.isDark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          .copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: notifire.getprimerycolor,
        systemNavigationBarIconBrightness:
            notifire.isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: notifire.getprimerycolor,
        body: Stack(
          children: [
            // Halo ámbar muy sutil detrás del logo.
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _salida,
                  builder: (context, _) {
                    final double fade =
                        (1.0 - _salida.value).clamp(0.0, 1.0).toDouble();
                    final double glowOpacity =
                        ((notifire.isDark ? 0.10 : 0.12) * fade)
                            .clamp(0.0, 1.0)
                            .toDouble();
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0.0, -0.06),
                          radius: 0.75 + 0.55 * _salida.value,
                          colors: [
                            accent.withOpacity(glowOpacity),
                            accent.withOpacity(0.0),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _aparecerLogo(Semantics(
                        image: true,
                        label: 'Novanet. Más velocidad a tu alcance',
                        child: Image.asset(
                          _logo,
                          width: (width * 0.56).clamp(170.0, 230.0).toDouble(),
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                          gaplessPlayback: true,
                        ),
                      )),
                      SizedBox(height: height * 0.06),
                      _aparecerTarde(
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 26.0,
                              height: 26.0,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: accent,
                                backgroundColor: notifire.borderColor,
                              ),
                            ),
                            const SizedBox(height: 16.0),
                            Text(
                              'CARGANDO',
                              style: GoogleFonts.inter(
                                fontSize: 10.0,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.3,
                                color: notifire.getdarkgreycolor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
