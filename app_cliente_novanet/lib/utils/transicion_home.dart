import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const _naranja = Color(0xFFFAA71B);
const _tinta = Color(0xFF1C1C1C);

/// Ruta para entrar al Home después de iniciar sesión.
///
/// 1. Un círculo naranja nace en [origen] (el botón "Iniciar sesión") y cubre
///    la pantalla.
/// 2. Aparece un saludo ("¡Hola, Ana!") con un check que se dibuja.
/// 3. El Home sube y se aclara sobre el naranja.
///
/// Con "reducir animaciones" activado del sistema solo hace un fundido corto.
Route<T> rutaEntradaHome<T>(Widget home, {Offset? origen, String nombre = ''}) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 1500),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, animation, secondaryAnimation) => home,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.of(context).disableAnimations) {
        return FadeTransition(opacity: animation, child: child);
      }
      return _EntradaHome(
        animation: animation,
        origen: origen,
        nombre: _primerNombre(nombre),
        child: child,
      );
    },
  );
}

String _primerNombre(String completo) {
  final partes = completo.trim().split(RegExp(r'\s+'));
  if (partes.isEmpty || partes.first.isEmpty) return '';
  final p = partes.first.toLowerCase();
  return p[0].toUpperCase() + p.substring(1);
}

class _EntradaHome extends StatelessWidget {
  final Animation<double> animation;
  final Offset? origen;
  final String nombre;
  final Widget child;

  const _EntradaHome({
    required this.animation,
    required this.origen,
    required this.nombre,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    // Fases sobre la duración total (0 a 1).
    final expandir = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.0, 0.38, curve: Curves.easeInOutCubic));
    final saludo = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.26, 0.5, curve: Curves.easeOutBack));
    final check = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.32, 0.55, curve: Curves.easeOutCubic));
    final salidaSaludo = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.62, 0.78, curve: Curves.easeIn));
    final home = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.66, 1.0, curve: Curves.easeOutCubic));

    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      final centro = origen ?? Offset(size.width / 2, size.height * 0.72);

      return AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          // Radio que cubre hasta la esquina más lejana.
          final maxRadio = [
            Offset.zero,
            Offset(size.width, 0),
            Offset(0, size.height),
            Offset(size.width, size.height),
          ].map((e) => (e - centro).distance).reduce(math.max);
          final radio = 26 + (maxRadio - 26) * expandir.value;
          final s = saludo.value.clamp(0.0, 1.2);
          final salida = salidaSaludo.value;
          final h = home.value;

          return Stack(
            fit: StackFit.expand,
            children: [
              // Capa naranja que crece desde el botón.
              ClipPath(
                clipper: _CirculoClipper(centro, radio),
                child: ColoredBox(
                  color: _naranja,
                  child: Center(
                    child: Opacity(
                      opacity: (s.clamp(0.0, 1.0) * (1 - salida)),
                      child: Transform.translate(
                        offset: Offset(0, 16 * (1 - s) - 24 * salida),
                        child: Transform.scale(
                          scale: 0.8 + 0.2 * s,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 64,
                                height: 64,
                                child: CustomPaint(
                                    painter: _CheckPainter(check.value)),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                nombre.isEmpty
                                    ? '¡Bienvenido!'
                                    : '¡Hola, $nombre!',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.manrope(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.8,
                                  color: _tinta,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Preparando tus servicios…',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: _tinta.withOpacity(0.72),
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // El Home sube y se aclara encima del naranja.
              if (h > 0)
                Opacity(
                  opacity: h,
                  child: Transform.translate(
                    offset: Offset(0, 40 * (1 - h)),
                    child: Transform.scale(scale: 0.96 + 0.04 * h, child: child),
                  ),
                ),
            ],
          );
        },
      );
    });
  }
}

class _CirculoClipper extends CustomClipper<Path> {
  final Offset centro;
  final double radio;
  _CirculoClipper(this.centro, this.radio);

  @override
  Path getClip(Size size) =>
      Path()..addOval(Rect.fromCircle(center: centro, radius: radio));

  @override
  bool shouldReclip(_CirculoClipper old) =>
      old.centro != centro || old.radio != radio;
}

// Círculo oscuro con un check naranja que se dibuja de izquierda a derecha.
class _CheckPainter extends CustomPainter {
  final double avance;
  _CheckPainter(this.avance);

  @override
  void paint(Canvas canvas, Size size) {
    if (avance <= 0) return;
    final c = size.center(Offset.zero);
    canvas.drawCircle(
        c, size.width / 2 * Curves.easeOutBack.transform(avance.clamp(0, 1)),
        Paint()..color = _tinta);
    final w = size.width;
    final path = Path()
      ..moveTo(w * 0.3, w * 0.52)
      ..lineTo(w * 0.45, w * 0.66)
      ..lineTo(w * 0.72, w * 0.38);
    final metric = path.computeMetrics().first;
    final trazo = metric.extractPath(
        0, metric.length * Curves.easeOut.transform(avance.clamp(0, 1)));
    canvas.drawPath(
        trazo,
        Paint()
          ..color = _naranja
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.085
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.avance != avance;
}
