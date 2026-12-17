import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';

import '../service/speed_test_controller.dart';

/// Colors of the speed test design (dark theme only).
class _C {
  static const bgTop = Color(0xFF0B0B0E);
  static const bgMid = Color(0xFF141418);
  static const bgBottom = Color(0xFF1E1E24);
  static const muted = Color(0xFF8E8E98);
  static const unit = Color(0xFF9A9AA4);
  static const ink = Color(0xFF17171C);
  static const amber = Color(0xFFFFB52E);
  static const orange = Color(0xFFFF8A1F);
  static const orangeLight = Color(0xFFFFD36B);
  static const buttonStart = Color(0xFFFFC24A);
  static const buttonEnd = Color(0xFFFF7A18);
  static const green = Color(0xFF6FD69A);
  static const red = Color(0xFFE5544A);
  static const grey = Color(0xFF6E6E78);
}

TextStyle _inter(
  double size,
  FontWeight weight, {
  Color color = Colors.white,
  double spacing = 0,
}) => GoogleFonts.inter(
  fontSize: size,
  fontWeight: weight,
  color: color,
  letterSpacing: spacing,
);

TextStyle _manrope(
  double size, {
  Color color = Colors.white,
  double spacing = 0,
}) => GoogleFonts.manrope(
  fontSize: size,
  fontWeight: FontWeight.w800,
  color: color,
  letterSpacing: spacing,
);

enum _ChipState { pending, active, done, error }

class SpeedTestScreen extends StatefulWidget {
  final SpeedTestController? controller;
  const SpeedTestScreen({Key? key, this.controller}) : super(key: key);
  @override
  State<SpeedTestScreen> createState() => _SpeedTestScreenState();
}

class _SpeedTestScreenState extends State<SpeedTestScreen>
    with WidgetsBindingObserver {
  late final SpeedTestController _test;
  DateTime? _completedAt;
  SpeedTestStage _seen = SpeedTestStage.idle;

  /// Decorative heights for bars that have no sample yet (from the design).
  static const _placeholder = <double>[
    34, 40, 35, 23, 13, 14, 26, 39, 43, 36, 23, 14, 11, 12, 14, 18, //
    21, 22, 19, 13, 12, 20, 36, 49, 51, 39, 22, 12, 13, 19, 24, 23,
  ];
  static const _barCount = 32;
  static const _barHeight = 58.0;

  @override
  void initState() {
    super.initState();
    _test = widget.controller ?? SpeedTestController();
    _test.addListener(_onChange);
    WidgetsBinding.instance.addObserver(this);
  }

  void _onChange() {
    if (_test.stage != _seen) {
      _seen = _test.stage;
      if (_seen == SpeedTestStage.completed) _completedAt = DateTime.now();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _test.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _test.removeListener(_onChange);
    _test.cancel();
    if (widget.controller == null) _test.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------- formatting

  static String _mbps(double? v) => v == null ? '—' : v.toStringAsFixed(1);
  static String _ms(double? v) =>
      v == null ? '—' : v.toStringAsFixed(v < 10 ? 1 : 0);
  String get _megabytes {
    final mb = _test.transferredBytes / 1e6;
    return mb.toStringAsFixed(mb < 10 ? 1 : 0);
  }

  String _phaseName(SpeedTestStage s) {
    switch (s) {
      case SpeedTestStage.latency:
        return 'la latencia';
      case SpeedTestStage.download:
        return 'la descarga';
      default:
        return 'la subida';
    }
  }

  // ------------------------------------------------------------------ state

  SpeedTestStage get _stage => _test.stage;
  bool get _measuring =>
      _stage == SpeedTestStage.latency ||
      _stage == SpeedTestStage.download ||
      _stage == SpeedTestStage.upload;

  Color get _glow {
    switch (_stage) {
      case SpeedTestStage.idle:
        return const Color(0x42FF9A1F);
      case SpeedTestStage.completed:
        return const Color(0x57FF9A1F);
      case SpeedTestStage.cancelled:
        return const Color(0x248E8E98);
      case SpeedTestStage.failed:
        return const Color(0x4DE5544A);
      default:
        return const Color(0x6BFF9A1F);
    }
  }

  _ChipState _chip(SpeedTestStage phase) {
    const order = [
      SpeedTestStage.latency,
      SpeedTestStage.download,
      SpeedTestStage.upload,
    ];
    final i = order.indexOf(phase);
    switch (_stage) {
      case SpeedTestStage.idle:
        return _ChipState.pending;
      case SpeedTestStage.completed:
        return _ChipState.done;
      case SpeedTestStage.cancelled:
      case SpeedTestStage.failed:
        final reached = order.indexOf(_test.lastPhase);
        if (i < reached) return _ChipState.done;
        if (i == reached && _stage == SpeedTestStage.failed) {
          return _ChipState.error;
        }
        return _ChipState.pending;
      default:
        final current = order.indexOf(_stage);
        if (i < current) return _ChipState.done;
        return i == current ? _ChipState.active : _ChipState.pending;
    }
  }

  /// Gauge scale that fits the fastest value seen, so the arc stays useful
  /// from slow mobile links to fiber.
  double get _scale {
    final top = math.max(_test.downloadMbps ?? 0, _test.uploadMbps ?? 0);
    for (final s in const [10.0, 25.0, 50.0, 100.0, 250.0, 500.0, 1000.0]) {
      if (top <= s * 0.92) return s;
    }
    return 2500;
  }

  double get _gaugeValue {
    double? v;
    switch (_stage) {
      case SpeedTestStage.download:
      case SpeedTestStage.completed:
        v = _test.downloadMbps;
        break;
      case SpeedTestStage.upload:
        v = _test.uploadMbps;
        break;
      case SpeedTestStage.cancelled:
        v = _test.lastPhase == SpeedTestStage.upload
            ? _test.uploadMbps
            : _test.downloadMbps;
        break;
      default:
        v = null;
    }
    return v == null ? 0 : (v / _scale).clamp(0.0, 1.0);
  }

  List<double> get _samples {
    switch (_stage) {
      case SpeedTestStage.upload:
        return _test.uploadSamples;
      case SpeedTestStage.cancelled:
        return _test.lastPhase == SpeedTestStage.upload
            ? _test.uploadSamples
            : _test.downloadSamples;
      case SpeedTestStage.download:
      case SpeedTestStage.completed:
        return _test.downloadSamples;
      default:
        return const [];
    }
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _C.bgTop,
        body: AnimatedBuilder(
          animation: _test,
          builder: (context, _) => DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_C.bgTop, _C.bgMid, _C.bgBottom],
                stops: [0.02, 0.6, 0.98],
              ),
            ),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.36),
                  radius: 0.95,
                  colors: [_glow, _glow.withAlpha(0)],
                ),
              ),
              child: SafeArea(
                child: CustomScrollView(
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 26),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _top(context),
                            const SizedBox(height: 16),
                            _measurement(),
                            const SizedBox(height: 16),
                            _bottom(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _top(BuildContext context) => Column(
    children: [
      Row(
        children: [
          _squareButton(
            Icons.chevron_left_rounded,
            22,
            'Volver',
            () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: Text(
              'Test de velocidad',
              textAlign: TextAlign.center,
              style: _manrope(16, spacing: -0.3),
            ),
          ),
          _squareButton(
            Icons.info_outline_rounded,
            18,
            'Cómo funciona',
            () => _showInfo(context),
          ),
        ],
      ),
      const SizedBox(height: 14),
      _card(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0x14FFFFFF),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(Icons.dns_outlined, size: 16, color: _C.orange),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SERVIDOR DE MEDICIÓN',
                    style: _inter(
                      9,
                      FontWeight.w700,
                      color: _C.muted,
                      spacing: 0.9,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _test.serverLocation == null
                        ? 'Cloudflare · red global'
                        : 'Cloudflare · ${_test.serverLocation}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _inter(12.5, FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(child: _stageChip('Latencia', SpeedTestStage.latency)),
          const SizedBox(width: 8),
          Expanded(child: _stageChip('Descarga', SpeedTestStage.download)),
          const SizedBox(width: 8),
          Expanded(child: _stageChip('Subida', SpeedTestStage.upload)),
        ],
      ),
    ],
  );

  Widget _stageChip(String label, SpeedTestStage phase) {
    final state = _chip(phase);
    final Color bg, border, bar;
    final Widget icon;
    final String status;
    switch (state) {
      case _ChipState.active:
        bg = const Color(0x1FFFB52E);
        border = const Color(0x66FFB52E);
        bar = _C.amber;
        status = 'en curso';
        icon = const SizedBox(
          width: 10,
          height: 10,
          child: CircularProgressIndicator(strokeWidth: 1.6, color: _C.amber),
        );
        break;
      case _ChipState.done:
        bg = const Color(0x0DFFFFFF);
        border = const Color(0x17FFFFFF);
        bar = _C.green;
        status = 'completada';
        icon = const Icon(Icons.check_rounded, size: 12, color: _C.green);
        break;
      case _ChipState.error:
        bg = const Color(0x1FE5544A);
        border = const Color(0x66E5544A);
        bar = _C.red;
        status = 'con error';
        icon = const Icon(Icons.close_rounded, size: 12, color: _C.red);
        break;
      case _ChipState.pending:
        bg = const Color(0x0DFFFFFF);
        border = const Color(0x17FFFFFF);
        bar = const Color(0x1FFFFFFF);
        status = 'pendiente';
        icon = const Icon(Icons.remove_rounded, size: 12, color: _C.muted);
        break;
    }
    final fill = state == _ChipState.active ? _test.progress : 1.0;
    return Semantics(
      label: '$label: $status',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(width: 12, height: 12, child: Center(child: icon)),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _inter(
                      11,
                      FontWeight.w700,
                      color: state == _ChipState.pending
                          ? _C.muted
                          : Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                height: 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: Color(0x1FFFFFFF)),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: fill.clamp(0.0, 1.0),
                      child: ColoredBox(color: bar),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _measurement() {
    return Column(
      children: [
        Semantics(
          liveRegion: true,
          child: SizedBox(
            width: 244,
            height: 244,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: _gaugeValue),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOut,
              builder: (context, value, child) => CustomPaint(
                painter: _GaugePainter(
                  value: value,
                  grey: _stage == SpeedTestStage.cancelled,
                  visible:
                      _stage != SpeedTestStage.idle &&
                      _stage != SpeedTestStage.failed &&
                      _stage != SpeedTestStage.latency,
                ),
                child: child,
              ),
              child: Center(child: _readout()),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _bars(),
        const SizedBox(height: 12),
        Text(
          _note,
          textAlign: TextAlign.center,
          style: _inter(11, FontWeight.w600, color: _C.muted),
        ),
      ],
    );
  }

  Widget _readout() {
    String label, value, unit;
    Color labelColor = _C.amber;
    double size = 54;
    Widget? icon;
    switch (_stage) {
      case SpeedTestStage.idle:
        label = 'LISTO PARA MEDIR';
        labelColor = _C.muted;
        value = '0.0';
        unit = 'Mbps';
        break;
      case SpeedTestStage.latency:
        label = 'MIDIENDO LATENCIA';
        value = _ms(_test.latencyMs);
        unit = 'ms';
        break;
      case SpeedTestStage.download:
        label = 'DESCARGANDO';
        value = _mbps(_test.downloadMbps ?? 0);
        unit = 'Mbps';
        break;
      case SpeedTestStage.upload:
        label = 'SUBIENDO';
        value = _mbps(_test.uploadMbps ?? 0);
        unit = 'Mbps';
        break;
      case SpeedTestStage.completed:
        label = 'DESCARGA MEDIDA';
        labelColor = _C.green;
        value = _mbps(_test.downloadMbps);
        unit = 'Mbps · prueba completada';
        break;
      case SpeedTestStage.cancelled:
        label = 'PRUEBA CANCELADA';
        labelColor = _C.unit;
        value = '—';
        size = 48;
        unit = 'Se detuvo durante ${_phaseName(_test.lastPhase)}';
        break;
      case SpeedTestStage.failed:
        label = 'NO SE PUDO COMPLETAR';
        labelColor = _C.red;
        icon = const Icon(Icons.warning_amber_rounded, size: 40, color: _C.red);
        final code = _test.errorCode;
        value = code == null ? 'Sin conexión' : 'Error $code';
        size = 28;
        unit = code == null
            ? 'No pudimos llegar al servidor'
            : 'El servidor no respondió';
        break;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: _inter(10, FontWeight.w700, color: labelColor, spacing: 1.4),
          ),
          const SizedBox(height: 4),
          if (icon != null) ...[icon, const SizedBox(height: 4)],
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: _manrope(size, spacing: -2)),
          ),
          const SizedBox(height: 4),
          Text(
            unit,
            textAlign: TextAlign.center,
            style: _inter(11.5, FontWeight.w700, color: _C.unit, spacing: 0.4),
          ),
        ],
      ),
    );
  }

  Widget _bars() {
    final samples = _samples;
    // Group the phase's samples into 32 bars.
    const perBar = SpeedTestController.samplesPerPhase / _barCount;
    final filled = math.min(_barCount, (samples.length / perBar).ceil());
    final values = List<double>.generate(filled, (i) {
      final from = math.min((i * perBar).floor(), samples.length - 1);
      final to = math.min(samples.length, ((i + 1) * perBar).ceil());
      final slice = samples.sublist(from, math.max(from + 1, to));
      return slice.reduce((a, b) => a + b) / slice.length;
    });
    final top = values.isEmpty ? 1.0 : values.reduce(math.max);
    final grey = _stage == SpeedTestStage.cancelled;
    final highlightLast = _measuring || _stage == SpeedTestStage.completed;
    return ExcludeSemantics(
      child: SizedBox(
        height: _barHeight,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(_barCount, (i) {
            final has = i < values.length;
            final height = has
                ? 6 + (_barHeight - 6) * (values[i] / math.max(top, 0.001))
                : _placeholder[i];
            final latest = has && i == values.length - 1;
            final Color color;
            if (!has) {
              color = const Color(0x12FFFFFF);
            } else if (grey) {
              color = const Color(0x8A6E6E78);
            } else if (latest && highlightLast) {
              color = _C.orange;
            } else {
              color = const Color(0x8AFF8A1F);
            }
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 3),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  height: height.clamp(4.0, _barHeight),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  String get _note {
    switch (_stage) {
      case SpeedTestStage.idle:
        return 'La prueba dura unos 30 segundos. Mantén la app abierta.';
      case SpeedTestStage.latency:
        return 'Midiendo el tiempo de respuesta del servidor';
      case SpeedTestStage.download:
        return '8 conexiones simultáneas · muestreo cada 250 ms';
      case SpeedTestStage.upload:
        return 'Esperando confirmación del servidor en cada envío';
      case SpeedTestStage.completed:
        final at = _completedAt ?? DateTime.now();
        final hh = at.hour.toString().padLeft(2, '0');
        final mm = at.minute.toString().padLeft(2, '0');
        return '$_megabytes MB transferidos · hoy a las $hh:$mm';
      case SpeedTestStage.cancelled:
        return 'Puedes volver a medir cuando quieras';
      case SpeedTestStage.failed:
        return 'Revisa tu conexión y vuelve a intentarlo';
    }
  }

  Widget _bottom() {
    final latency = _stat(
      Icons.timer_outlined,
      'Latencia',
      _ms(_test.latencyMs),
      'ms',
    );
    final jitter = _stat(
      Icons.waves_rounded,
      'Jitter',
      _ms(_test.jitterMs),
      'ms',
    );
    final data = _stat(Icons.storage_rounded, 'Datos', _megabytes, 'MB');
    final down = _stat(
      Icons.download_rounded,
      'Descarga',
      _mbps(_test.downloadMbps),
      'Mbps',
    );
    final up = _stat(
      Icons.upload_rounded,
      'Subida',
      _mbps(_test.uploadMbps),
      'Mbps',
    );
    final List<Widget> stats;
    switch (_stage) {
      case SpeedTestStage.upload:
        stats = [down, latency, data];
        break;
      case SpeedTestStage.completed:
        stats = [up, latency, jitter];
        break;
      case SpeedTestStage.cancelled:
        stats = [down, latency, jitter];
        break;
      default:
        stats = [latency, jitter, data];
    }

    final List<Widget> actions;
    if (_test.running) {
      actions = [
        _secondaryButton(Icons.stop_rounded, 'Cancelar prueba', _test.cancel),
      ];
    } else if (_stage == SpeedTestStage.completed) {
      actions = [
        _primaryButton(Icons.refresh_rounded, 'Repetir', _test.start),
        const SizedBox(width: 10),
        _secondaryButton(Icons.share_outlined, 'Compartir', _share),
      ];
    } else if (_stage == SpeedTestStage.cancelled) {
      actions = [
        _primaryButton(Icons.refresh_rounded, 'Medir de nuevo', _test.start),
      ];
    } else if (_stage == SpeedTestStage.failed) {
      actions = [
        _primaryButton(Icons.refresh_rounded, 'Reintentar', _test.start),
      ];
    } else {
      actions = [
        _primaryButton(Icons.play_arrow_rounded, 'Iniciar prueba', _test.start),
      ];
    }

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: stats[0]),
            const SizedBox(width: 8),
            Expanded(child: stats[1]),
            const SizedBox(width: 8),
            Expanded(child: stats[2]),
          ],
        ),
        const SizedBox(height: 12),
        Row(children: actions),
      ],
    );
  }

  Widget _stat(IconData icon, String label, String value, String unit) =>
      Semantics(
        label: '$label: $value $unit',
        excludeSemantics: true,
        child: _card(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 12, color: _C.muted),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _inter(10, FontWeight.w700, color: _C.muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(value, style: _manrope(18, spacing: -0.6)),
                    const SizedBox(width: 3),
                    Text(
                      unit,
                      style: _inter(10, FontWeight.w600, color: _C.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  // ---------------------------------------------------------------- pieces

  Widget _card({required Widget child, required EdgeInsets padding}) =>
      Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: const Color(0x0FFFFFFF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x1CFFFFFF)),
        ),
        child: child,
      );

  Widget _squareButton(
    IconData icon,
    double size,
    String tooltip,
    VoidCallback onTap,
  ) => Tooltip(
    message: tooltip,
    child: Material(
      color: const Color(0x14FFFFFF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: const BorderSide(color: Color(0x21FFFFFF)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, size: size, color: Colors.white),
        ),
      ),
    ),
  );

  Widget _primaryButton(IconData icon, String label, VoidCallback onTap) =>
      Expanded(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [_C.buttonEnd, _C.buttonStart],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x4DFF8A1F),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: SizedBox(
                height: 52,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 19, color: _C.ink),
                    const SizedBox(width: 8),
                    Text(
                      label,
                      style: _manrope(14.5, color: _C.ink, spacing: -0.2),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _secondaryButton(IconData icon, String label, VoidCallback onTap) =>
      Expanded(
        child: Material(
          color: const Color(0x12FFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0x24FFFFFF)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: SizedBox(
              height: 52,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 19, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(label, style: _manrope(14.5, spacing: -0.2)),
                ],
              ),
            ),
          ),
        ),
      );

  void _share() {
    Share.share(
      'Mi conexión Novanet: '
      '↓ ${_mbps(_test.downloadMbps)} Mbps · '
      '↑ ${_mbps(_test.uploadMbps)} Mbps · '
      'latencia ${_ms(_test.latencyMs)} ms · '
      'jitter ${_ms(_test.jitterMs)} ms',
      subject: 'Test de velocidad Novanet',
    );
  }

  void _showInfo(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _C.bgBottom,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Cómo funciona la prueba', style: _manrope(18)),
              const SizedBox(height: 12),
              for (final line in const [
                'Mide la latencia, la descarga y la subida contra la red global de Cloudflare, usando varias conexiones a la vez, como Speedtest.',
                'Los primeros segundos de cada fase se descartan para no contar el arranque de la conexión.',
                'En conexiones rápidas puede consumir varios cientos de MB. Para medir tu servicio Novanet, conéctate a su wifi y pausa otras descargas.',
                'El resultado puede variar según tu dispositivo, la señal wifi y la actividad de la red.',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    line,
                    style: _inter(
                      13,
                      FontWeight.w500,
                      color: const Color(0xFFCFCFD6),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Open ring gauge: 250° arc with a gradient progress stroke and soft glow.
class _GaugePainter extends CustomPainter {
  final double value;
  final bool grey;
  final bool visible;
  const _GaugePainter({
    required this.value,
    required this.grey,
    required this.visible,
  });

  static const _start = 145 * math.pi / 180;
  static const _sweep = 250 * math.pi / 180;
  static const _stroke = 15.86;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final track = Rect.fromCircle(center: center, radius: radius - _stroke / 2);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - 11),
      _start,
      _sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = const Color(0x12FFFFFF),
    );
    canvas.drawArc(
      track,
      _start,
      _sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..color = const Color(0x14FFFFFF),
    );

    if (!visible || value <= 0.002) return;
    final colors = grey
        ? const [_C.grey, Color(0xFF9A9AA4)]
        : const [_C.orange, _C.orangeLight];
    final sweep = _sweep * value;
    canvas.drawArc(
      track,
      _start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeCap = StrokeCap.round
        ..color = colors.first.withAlpha(0x59)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawArc(
      track,
      _start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: colors,
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      value != old.value || grey != old.grey || visible != old.visible;
}
