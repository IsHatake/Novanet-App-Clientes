import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/tuya_point.dart';
import '../service/tuya_service.dart';
import '../service/tuya_navigation.dart';

class TuyaCameraPlayer extends StatefulWidget {
  const TuyaCameraPlayer(
      {Key? key,
      required this.deviceId,
      required this.online,
      required this.points})
      : super(key: key);
  final String deviceId;
  final bool online;
  final List<TuyaPoint> points;
  @override
  State<TuyaCameraPlayer> createState() => _TuyaCameraPlayerState();
}

class _TuyaCameraPlayerState extends State<TuyaCameraPlayer>
    with WidgetsBindingObserver, RouteAware {
  PageRoute<dynamic>? _route;
  MethodChannel? _native;
  bool _wantPlay = false;
  bool _foreground = true;
  bool _opened = false,
      _muted = true,
      _talking = false,
      _busy = false;
  String? _activeDirection;
  bool _holding = false;
  Timer? _holdTimer;
  Timer? _moveHeartbeat;
  Timer? _tapStopTimer;
  int _moveGeneration = 0;
  int _quality = 2, _epoch = 0;
  String _state = 'stopped';
  String? _error;
  bool _videoCallSupported = false, _sharingVideo = false;
  String _callState = 'idle';
  bool _recording = false;
  bool get _calling => _callState != 'idle';
  bool get _playing => _state == 'playing';
  bool get _running => ['connecting', 'buffering', 'playing'].contains(_state);
  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final _videoKey = GlobalKey();
  OverlayEntry? _fullScreenEntry;
  LocalHistoryEntry? _fullScreenHistory;
  bool _fullScreenControlsVisible = true;
  Timer? _controlsTimer;

  void _showFullScreenControls() {
    if (_fullScreenEntry == null) return;
    _fullScreenControlsVisible = true;
    _fullScreenEntry!.markNeedsBuild();
    _controlsTimer?.cancel();
    _controlsTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted || _fullScreenEntry == null) return;
      if (_busy || _error != null) {
        _showFullScreenControls();
        return;
      }
      _fullScreenControlsVisible = false;
      _fullScreenEntry!.markNeedsBuild();
    });
  }

  void _update(VoidCallback change) {
    setState(change);
    _fullScreenEntry?.markNeedsBuild();
  }

  void _expandVideo() {
    if (_fullScreenEntry != null) return;
    final themes =
        InheritedTheme.capture(from: context, to: Overlay.of(context).context);
    final theme = Theme.of(context);
    _fullScreenEntry = OverlayEntry(
        builder: (context) => themes.wrap(Theme(
            data: theme,
            child: Material(
                color: const Color(0xFF151A23),
                child: SafeArea(
                    child: Stack(fit: StackFit.expand, children: [
                  Listener(
                      onPointerDown: (_) => _showFullScreenControls(),
                      child: Center(
                          child: AspectRatio(
                              aspectRatio: 16 / 9, child: _videoSurface()))),
                  if (_fullScreenControlsVisible)
                    Positioned(
                        top: 8,
                        left: 12,
                        right: 12,
                        child: Row(children: [
                          Container(
                              decoration: const BoxDecoration(
                                  color: Color(0x99151A23),
                                  shape: BoxShape.circle),
                              child: IconButton(
                                  tooltip: 'Salir de pantalla completa',
                                  color: Colors.white,
                                  onPressed: _collapseVideo,
                                  icon: const Icon(Icons.fullscreen_exit))),
                          const Spacer(),
                          if (_recording) ...[
                            Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 6),
                                decoration: BoxDecoration(
                                    color: const Color(0xDD151A23),
                                    borderRadius: BorderRadius.circular(10)),
                                child: const Text('● REC',
                                    style: TextStyle(
                                        color: Colors.redAccent,
                                        fontSize: 12))),
                            const SizedBox(width: 8),
                          ],
                          if (_calling)
                            Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                    color: const Color(0xFF29313D),
                                    borderRadius: BorderRadius.circular(12)),
                                child: Text(
                                    _callState == 'active'
                                        ? 'En llamada'
                                        : 'Conectando…',
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 13))),
                        ])),
                  if (_recording && !_fullScreenControlsVisible)
                    const Positioned(
                        top: 12,
                        right: 12,
                        child: Text('● REC',
                            style: TextStyle(
                                color: Colors.redAccent, fontSize: 12))),
                  if (!_fullScreenControlsVisible)
                    Positioned(
                        top: 8,
                        left: 12,
                        child: Container(
                            decoration: const BoxDecoration(
                                color: Color(0x99151A23),
                                shape: BoxShape.circle),
                            child: IconButton(
                                tooltip: 'Mostrar controles',
                                color: Colors.white70,
                                onPressed: _showFullScreenControls,
                                icon: const Icon(Icons.tune, size: 22)))),
                  if (_fullScreenControlsVisible && _error != null)
                    Positioned(
                        bottom: 86,
                        left: 24,
                        right: 24,
                        child: Center(
                            heightFactor: 1,
                            child: Tooltip(
                                message: _error!,
                                child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                        color: const Color(0xDD151A23),
                                        borderRadius:
                                            BorderRadius.circular(12)),
                                    child: Text(_error!,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            color: Colors.orangeAccent,
                                            fontSize: 13)))))),
                  if (_fullScreenControlsVisible)
                    Positioned(
                        bottom: 12,
                        left: 12,
                        right: 12,
                        child: Center(
                            heightFactor: 1,
                            child: Container(
                                key:
                                    const ValueKey('camera-fullscreen-toolbar'),
                                constraints:
                                    const BoxConstraints(maxWidth: 360),
                                height: 60,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                    color: const Color(0xCC151A23),
                                    borderRadius: BorderRadius.circular(30)),
                                child: LayoutBuilder(
                                    builder: (_, constraints) =>
                                        SingleChildScrollView(
                                            scrollDirection: Axis.horizontal,
                                            child: ConstrainedBox(
                                                constraints: BoxConstraints(
                                                    minWidth:
                                                        constraints.maxWidth),
                                                child: _compactControls())))))),
                ]))))));
    _fullScreenHistory = LocalHistoryEntry(onRemove: _collapseVideo);
    ModalRoute.of(context)?.addLocalHistoryEntry(_fullScreenHistory!);
    _update(() {});
    Overlay.of(context).insert(_fullScreenEntry!);
    _showFullScreenControls();
    SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  }

  void _collapseVideo({bool rebuild = true}) {
    _controlsTimer?.cancel();
    _controlsTimer = null;
    final entry = _fullScreenEntry;
    if (entry == null) return;
    _fullScreenEntry = null;
    entry.remove();
    entry.dispose();
    final history = _fullScreenHistory;
    _fullScreenHistory = null;
    history?.remove();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    if (mounted && rebuild) _update(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic> && route != _route) {
      tuyaRouteObserver.unsubscribe(this);
      _route = route;
      tuyaRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    _collapseVideo();
    if (_wantPlay || _running) _stop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _foreground = true;
    if ([
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.detached
    ].contains(state)) {
      _foreground = false;
      _collapseVideo();
      _stop();
    }
  }

  @override
  void didUpdateWidget(covariant TuyaCameraPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.online && !widget.online) _stop();
  }

  void _created(int id) {
    if (!mounted) return;
    _native = MethodChannel('novanet/tuya_camera_$id');
    _native!.setMethodCallHandler((call) async {
      if (!mounted || call.method != 'status') return;
      final status = Map<String, dynamic>.from(call.arguments as Map);
      if (status['requestId'] != _epoch) return;
      if (!_wantPlay && status['state'] != 'stopped') return;
      _update(() {
        _state = '${status['state']}';
        _muted = status['muted'] == true;
        _talking = status['talking'] == true;
        _error = status['message'] as String?;
        _callState = status['callState'] as String? ?? 'idle';
        _sharingVideo = status['sharingVideo'] == true;
        _recording = _state == 'playing' && status['recording'] == true;
        if (_state == 'error' || _state == 'stopped') _wantPlay = false;
      });
    });
    final channel = _native!;
    channel.invokeMethod<bool>('videoCallSupport').then((supported) {
      if (mounted && _native == channel) {
        _update(() => _videoCallSupported = supported == true);
      }
    }).catchError((Object _) {/* Video viewing remains available. */});
    if (_wantPlay && _foreground) _play();
  }

  Future<void> _action(Future<void> Function(MethodChannel) action) async {
    final native = _native;
    if (_busy || native == null) return;
    _showFullScreenControls();
    final epoch = _epoch;
    _update(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(native);
    } on PlatformException catch (error) {
      if (mounted && epoch == _epoch) {
        _update(
            () => _error = error.message ?? 'No se pudo controlar la cámara.');
      }
    } catch (_) {
      if (mounted && epoch == _epoch) {
        _update(() =>
            _error = 'No se pudo comunicar con la cámara. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted && epoch == _epoch) _update(() => _busy = false);
    }
  }

  Future<void> _play() async {
    if (!widget.online || !_supported || !_foreground) return;
    _epoch++;
    _wantPlay = true;
    _update(() {
      _state = 'connecting';
      _muted = true;
      _talking = false;
    });
    await _action((native) => native.invokeMethod<void>(
        'play', {'quality': _quality, 'requestId': _epoch}));
    if (mounted && _error != null && _state == 'connecting') {
      _update(() {
        _state = 'error';
        _wantPlay = false;
      });
    }
  }

  Future<void> _stop() async {
    _epoch++;
    _wantPlay = false;
    if (mounted) {
      _update(() {
        _busy = false;
        _state = 'stopped';
        _talking = false;
        _muted = true;
        _callState = 'idle';
        _sharingVideo = false;
        _recording = false;
      });
    }
    try {
      await _native?.invokeMethod<void>('stop');
    } catch (_) {
      /* Platform view disposal also tears down the native session. */
    }
    await _stopMoveImmediately();
  }

  Future<void> _saveMedia(bool record) => _action((native) async {
        final epoch = _epoch;
        if (await native.invokeMethod<bool>('mediaStoragePermission') == true) {
          if (!await Permission.storage.request().isGranted) {
            throw PlatformException(
                code: 'MEDIA_PERMISSION',
                message: 'Permite guardar capturas y videos en el teléfono.');
          }
        }
        if (!mounted || epoch != _epoch || !_foreground || !_playing) return;
        final message =
            await native.invokeMethod<String>(record ? 'record' : 'capture');
        if (mounted && message != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
        }
      });

  Future<void> _toggleTalk() => _action((native) async {
        final epoch = _epoch;
        final enable = !_talking;
        if (enable) {
          final permission = await Permission.microphone.request();
          if (!permission.isGranted) {
            if (mounted) {
              _update(() => _error =
                  'Permite el acceso al micrófono para hablar por la cámara.');
            }
            return;
          }
        }
        if (mounted && epoch == _epoch && _foreground && _playing) {
          await native.invokeMethod<void>('talk', {'enabled': enable});
        }
      });

  Future<void> _toggleVideoCall() => _action((native) async {
        final enable = !_calling;
        final epoch = _epoch;
        if (enable) {
          final permissions =
              await [Permission.camera, Permission.microphone].request();
          if (!permissions.values.every((permission) => permission.isGranted)) {
            if (mounted && epoch == _epoch) {
              _update(() =>
                  _error = 'Permite cámara y micrófono para videollamar.');
            }
            return;
          }
        }
        if (mounted && epoch == _epoch && _foreground && _playing) {
          await native.invokeMethod<void>('videoCall', {'enabled': enable});
        }
      });

  Future<void> _toggleCallCamera() => _action((native) async {
        final enabled = !_sharingVideo;
        final epoch = _epoch;
        if (enabled && !(await Permission.camera.request()).isGranted) {
          if (mounted && epoch == _epoch) {
            _update(() => _error = 'Permite usar la cámara del teléfono.');
          }
          return;
        }
        if (mounted &&
            epoch == _epoch &&
            _foreground &&
            _callState == 'active') {
          await native.invokeMethod<void>('callCamera', {'enabled': enabled});
        }
      });

  void _cancelMoveTimers() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _moveHeartbeat?.cancel();
    _moveHeartbeat = null;
    _tapStopTimer?.cancel();
    _tapStopTimer = null;
  }

  Future<void> _startMove(String direction) async {
    if (!widget.online) return;
    if (_activeDirection == direction) return;
    _cancelMoveTimers();
    final generation = ++_moveGeneration;
    _holding = false;
    _holdTimer = Timer(const Duration(milliseconds: 250), () {
      if (generation == _moveGeneration) _holding = true;
    });
    _update(() {
      _activeDirection = direction;
      _error = null;
    });
    await _sendMove(direction, generation);
    if (!mounted || generation != _moveGeneration) return;
    _moveHeartbeat = Timer.periodic(const Duration(milliseconds: 700), (_) {
      if (!mounted || generation != _moveGeneration) return;
      _sendMove(direction, generation);
    });
  }

  Future<void> _sendMove(String direction, int generation) async {
    try {
      await TuyaService.moveCamera(widget.deviceId, direction);
    } on PlatformException catch (error) {
      if (mounted && generation == _moveGeneration) {
        _cancelMoveTimers();
        _holding = false;
        _update(() {
          _activeDirection = null;
          _error = error.message;
        });
      }
    } catch (_) {
      if (mounted && generation == _moveGeneration) {
        _cancelMoveTimers();
        _holding = false;
        _update(() {
          _activeDirection = null;
          _error = 'No se pudo mover la cámara.';
        });
      }
    }
  }

  Future<void> _endMove(String direction) async {
    if (_activeDirection != direction) return;
    final wasHolding = _holding;
    _cancelMoveTimers();
    _holding = false;
    final generation = ++_moveGeneration;
    if (mounted) {
      _update(() => _activeDirection = null);
    }
    if (!wasHolding) {
      // Short tap: let the camera complete a brief nudge before stopping.
      _tapStopTimer = Timer(const Duration(milliseconds: 350), () {
        if (generation == _moveGeneration) {
          TuyaService.stopCameraMovement().catchError((Object _) {});
        }
      });
      return;
    }
    try {
      await TuyaService.stopCameraMovement();
    } catch (_) {
      if (mounted) {
        _update(() => _error = 'No se pudo enviar la parada de movimiento.');
      }
    }
  }

  Future<void> _stopMoveImmediately() async {
    _cancelMoveTimers();
    _holding = false;
    _moveGeneration++;
    if (mounted && _activeDirection != null) {
      _update(() => _activeDirection = null);
    }
    try {
      await TuyaService.stopCameraMovement();
    } catch (_) {}
  }

  @override
  void dispose() {
    _cancelMoveTimers();
    _moveGeneration++;
    tuyaRouteObserver.unsubscribe(this);
    _collapseVideo(rebuild: false);
    WidgetsBinding.instance.removeObserver(this);
    _native?.setMethodCallHandler(null);
    _native?.invokeMethod<void>('stop').catchError((Object _) {});
    TuyaService.stopCameraMovement().catchError((Object _) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    TuyaPoint? movement, stop;
    for (final point in widget.points) {
      if (point.code == 'ptz_control' && ['rw', 'wo'].contains(point.mode)) {
        movement = point;
      }
      if (point.code == 'ptz_stop' && ['rw', 'wo'].contains(point.mode)) {
        stop = point;
      }
    }
    final directions = movement?.range ?? <String>[];
    final canMove = movement != null && stop != null;
    final movementPad = Container(
        margin: const EdgeInsets.only(top: 20),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(24)),
        child: Column(children: [
          if (!_calling)
            const Text('Mover cámara',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Gilroy Heavy')),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _directionButton('0', Icons.keyboard_arrow_up, 'Arriba', directions)
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _directionButton(
                '6', Icons.keyboard_arrow_left, 'Izquierda', directions),
            IconButton(
                tooltip: 'Detener movimiento',
                padding: const EdgeInsets.all(16),
                onPressed: widget.online
                    ? () async {
                        _cancelMoveTimers();
                        _holding = false;
                        _moveGeneration++;
                        if (mounted && _activeDirection != null) {
                          _update(() => _activeDirection = null);
                        }
                        try {
                          await TuyaService.stopCameraMovement();
                        } catch (_) {
                          if (mounted) {
                            _update(() => _error =
                                'No se pudo enviar la parada de movimiento.');
                          }
                        }
                      }
                    : null,
                icon: const Icon(Icons.stop_circle_outlined)),
            _directionButton(
                '2', Icons.keyboard_arrow_right, 'Derecha', directions),
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _directionButton(
                '4', Icons.keyboard_arrow_down, 'Abajo', directions)
          ]),
          const SizedBox(height: 8),
          const Text('Mantén presionada una flecha para girar',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 13)),
        ]));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_fullScreenEntry == null)
        _videoSurface()
      else
        const AspectRatio(
            aspectRatio: 16 / 9, child: ColoredBox(color: Colors.black)),
      if (_opened && _fullScreenEntry == null) _playbackControls(),
      if (_opened && !_calling)
        Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
                onPressed: _running
                    ? _stop
                    : widget.online && !_busy
                        ? _play
                        : null,
                icon: Icon(
                    _running
                        ? Icons.stop_circle_outlined
                        : Icons.play_circle_outline,
                    size: 18),
                label: Text(_running ? 'Detener video' : 'Reintentar video'))),
      if (canMove)
        if (_calling)
          ExpansionTile(
              tilePadding: EdgeInsets.zero,
              leading: const Icon(Icons.open_with),
              title: const Text('Mover cámara'),
              children: [movementPad])
        else
          movementPad,
      if (_error != null)
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Semantics(
                liveRegion: true,
                child: Text(_error!,
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.error)))),
      const SizedBox(height: 16),
    ]);
  }

  Widget _videoSurface() => ClipRRect(
      key: _videoKey,
      borderRadius: BorderRadius.circular(24),
      child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(fit: StackFit.expand, children: [
            const ColoredBox(color: Color(0xFF151A23)),
            if (_opened && _supported)
              PlatformViewLink(
                key: ValueKey(widget.deviceId),
                viewType: 'novanet/tuya_camera',
                surfaceFactory: (context, controller) => AndroidViewSurface(
                  controller: controller as AndroidViewController,
                  gestureRecognizers: const <Factory<
                      OneSequenceGestureRecognizer>>{},
                  hitTestBehavior: PlatformViewHitTestBehavior.opaque,
                ),
                onCreatePlatformView: (params) =>
                    PlatformViewsService.initExpensiveAndroidView(
                  id: params.id,
                  viewType: 'novanet/tuya_camera',
                  layoutDirection: TextDirection.ltr,
                  creationParams: {'deviceId': widget.deviceId},
                  creationParamsCodec: const StandardMessageCodec(),
                  onFocus: () => params.onFocusChanged(true),
                )
                      ..addOnPlatformViewCreatedListener((id) {
                        params.onPlatformViewCreated(id);
                        _created(id);
                      })
                      ..create(),
              ),
            if (_recording && _fullScreenEntry == null)
              Positioned(
                  top: _fullScreenEntry == null ? 48 : 12,
                  right: 12,
                  child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(8)),
                      child:
                          const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.fiber_manual_record,
                            size: 12, color: Colors.redAccent),
                        SizedBox(width: 4),
                        Text('REC',
                            style:
                                TextStyle(color: Colors.white, fontSize: 11)),
                      ]))),
            if (_playing && _fullScreenEntry == null)
              Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                          color: const Color(0xFF29313D),
                          borderRadius: BorderRadius.circular(8)),
                      child:
                          const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.circle, size: 6, color: Color(0xFFF37373)),
                        SizedBox(width: 6),
                        Text('EN VIVO',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontFamily: 'Gilroy Heavy')),
                      ]))),
            if (_playing && _fullScreenEntry == null)
              Positioned(
                  top: 4,
                  right: 4,
                  child: PopupMenuButton<int>(
                    tooltip: 'Calidad de imagen',
                    enabled: !_busy && !_calling,
                    onSelected: (quality) {
                      final restart = _playing;
                      _update(() => _quality = quality);
                      if (restart) _play();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 2, child: Text('Normal')),
                      PopupMenuItem(value: 4, child: Text('Alta (HD)'))
                    ],
                    child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(_quality == 4 ? 'HD' : 'Normal',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 12))),
                  )),
            if (_callState == 'active' && !_sharingVideo)
              Positioned(
                  right: 12,
                  bottom: 12,
                  child: Container(
                      width: 90,
                      height: 80,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                          color: const Color(0xFF29313D),
                          borderRadius: BorderRadius.circular(14)),
                      child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.videocam_off_outlined,
                                color: Colors.white70, size: 24),
                            SizedBox(height: 6),
                            Flexible(
                                child: Text('Tu cámara apagada',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color: Colors.white70, fontSize: 11))),
                          ]))),
            if (!_opened || !_playing)
              ColoredBox(
                  color: Colors.black54,
                  child: Center(
                      child: Padding(
                          padding: const EdgeInsets.all(12),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            if (_opened &&
                                ['connecting', 'buffering'].contains(_state))
                              const CircularProgressIndicator(
                                  color: Colors.white),
                            if (!_opened)
                              ElevatedButton.icon(
                                onPressed: widget.online && _supported
                                    ? () => _update(() {
                                          _opened = true;
                                          _wantPlay = true;
                                          _error = null;
                                        })
                                    : null,
                                icon: const Icon(Icons.play_arrow),
                                label: const Text('Ver en vivo'),
                              ),
                            const SizedBox(height: 8),
                            Text(
                                !widget.online
                                    ? 'La cámara está sin conexión.'
                                    : !_supported
                                        ? 'El video está disponible en Android.'
                                        : _state == 'connecting'
                                            ? 'Conectando con la cámara…'
                                            : _state == 'buffering'
                                                ? 'Esperando imagen…'
                                                : _state == 'error'
                                                    ? 'No se pudo reproducir el video.'
                                                    : _opened
                                                        ? 'Video detenido'
                                                        : 'Vista de la cámara',
                                style: const TextStyle(color: Colors.white),
                                textAlign: TextAlign.center),
                          ])))),
          ])));

  Widget _compactControls() {
    Widget button(String label, IconData icon, VoidCallback? action) =>
        Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                color: label == 'Colgar'
                    ? const Color(0xFFCB3B3B)
                    : Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(22)),
            child:
                IconButton(
                    tooltip: label,
                    color: Colors.white,
                    disabledColor: Colors.white38,
                    constraints:
                        const BoxConstraints.tightFor(width: 44, height: 44),
                    padding: const EdgeInsets.all(10),
                    onPressed: action,
                    icon: Icon(icon),
                    iconSize: 22));
    final buttons = <Widget>[
      button(
          _muted ? 'Escuchar' : 'Silenciar',
          _muted ? Icons.volume_off : Icons.volume_up,
          _playing && !_busy
              ? () => _action((native) =>
                  native.invokeMethod<void>('mute', {'muted': !_muted}))
              : null),
      button(
          _talking ? 'Silenciar micrófono' : 'Activar micrófono',
          _talking ? Icons.mic : Icons.mic_off,
          _playing && !_busy && (!_calling || _callState == 'active')
              ? _toggleTalk
              : null),
      if (_callState == 'active')
        button(
            _sharingVideo ? 'Apagar mi cámara' : 'Encender mi cámara',
            _sharingVideo ? Icons.videocam : Icons.videocam_off,
            _busy ? null : _toggleCallCamera),
      if (_callState == 'active')
        button(
            'Cambiar cámara',
            Icons.cameraswitch,
            _busy || !_sharingVideo
                ? null
                : () => _action(
                    (native) => native.invokeMethod<void>('switchCamera'))),
      if (_playing)
        SizedBox(
            width: 44,
            height: 44,
            child: PopupMenuButton<String>(
              tooltip: 'Capturas y grabación',
              enabled: !_busy,
              icon: const Icon(Icons.more_horiz, color: Colors.white),
              onSelected: (value) => _saveMedia(value == 'record'),
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'capture', child: Text('Capturar')),
                PopupMenuItem(
                    value: 'record',
                    child: Text(_recording ? 'Detener grabación' : 'Grabar')),
              ],
            )),
      if (_videoCallSupported)
        button(
            _calling ? 'Colgar' : 'Videollamar',
            _calling ? Icons.call_end : Icons.video_call,
            _playing && !_busy ? _toggleVideoCall : null),
    ];
    return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < buttons.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            buttons[i],
          ]
        ]);
  }

  Widget _roundAction(
          String label, String actionLabel, IconData icon, VoidCallback? action,
          {bool active = false}) =>
      Tooltip(
          message: actionLabel,
          child: Semantics(
              button: true,
              enabled: action != null,
              label: actionLabel,
              child: InkWell(
                  onTap: action,
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                                color: active
                                    ? Theme.of(context)
                                        .colorScheme
                                        .primary
                                        .withOpacity(0.15)
                                    : Theme.of(context).colorScheme.surface,
                                borderRadius: BorderRadius.circular(18)),
                            child: Icon(icon,
                                size: 24,
                                color: action == null
                                    ? Theme.of(context).disabledColor
                                    : Theme.of(context).colorScheme.onSurface)),
                        const SizedBox(height: 8),
                        Text(label,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 13,
                                color: action == null
                                    ? Theme.of(context).disabledColor
                                    : null)),
                      ])))));

  Widget _playbackControls() {
    final onlineColor = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF65D9A9)
        : const Color(0xFF238A63);
    final soundAction = _playing && !_busy
        ? () => _action(
            (native) => native.invokeMethod<void>('mute', {'muted': !_muted}))
        : null;
    final talkAction =
        _playing && !_busy && (!_calling || _callState == 'active')
            ? _toggleTalk
            : null;
    final items = _calling
        ? <Widget>[
            _roundAction(
                'Micrófono',
                _talking ? 'Silenciar micrófono' : 'Activar micrófono',
                _talking ? Icons.mic : Icons.mic_off_outlined,
                talkAction,
                active: _talking),
            _roundAction(
                'Mi cámara',
                _sharingVideo ? 'Apagar mi cámara' : 'Encender mi cámara',
                _sharingVideo
                    ? Icons.videocam_outlined
                    : Icons.videocam_off_outlined,
                _busy || _callState != 'active' ? null : _toggleCallCamera,
                active: _sharingVideo),
            _roundAction(
                'Sonido',
                _muted ? 'Escuchar' : 'Silenciar sonido',
                _muted ? Icons.volume_off_outlined : Icons.volume_up_outlined,
                soundAction,
                active: !_muted),
            _roundAction(
                'Cambiar',
                'Cambiar cámara',
                Icons.cameraswitch_outlined,
                !_busy && _sharingVideo
                    ? () => _action(
                        (native) => native.invokeMethod<void>('switchCamera'))
                    : null),
          ]
        : <Widget>[
            _roundAction(
                _muted ? 'Escuchar' : 'Silenciar',
                _muted ? 'Escuchar' : 'Silenciar',
                _muted ? Icons.volume_off_outlined : Icons.volume_up_outlined,
                soundAction,
                active: !_muted),
            _roundAction(
                _talking ? 'Dejar de hablar' : 'Hablar',
                _talking ? 'Dejar de hablar' : 'Hablar',
                _talking ? Icons.mic : Icons.mic_off_outlined,
                talkAction,
                active: _talking),
            _roundAction('Ampliar', 'Pantalla completa', Icons.fullscreen,
                _playing ? _expandVideo : null),
          ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 16),
      if (_calling) ...[
        Row(children: [
          Icon(Icons.circle, size: 7, color: onlineColor),
          const SizedBox(width: 7),
          Text(_callState == 'active' ? 'En llamada' : 'Conectando…',
              style: TextStyle(color: onlineColor, fontSize: 14))
        ]),
        const SizedBox(height: 12),
      ],
      Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final item in items) Expanded(child: item)]),
      if (_calling)
        Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(
                liveRegion: true,
                child: Text(
                    _callState == 'active'
                        ? 'Llamada en curso · Cámara ${_sharingVideo ? 'encendida' : 'apagada'} · Micrófono ${_talking ? 'activo' : 'silenciado'}'
                        : _callState == 'connecting'
                            ? 'Conectando la videollamada…'
                            : 'Llamando… Espera que contesten en la cámara.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withOpacity(0.7))))),
      if (_playing) ...[
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
          TextButton.icon(
              onPressed: _busy ? null : () => _saveMedia(false),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Capturar')),
          TextButton.icon(
              onPressed: _busy ? null : () => _saveMedia(true),
              icon: Icon(
                  _recording ? Icons.stop_circle : Icons.fiber_manual_record,
                  color: _recording ? Colors.red : null),
              label: Text(_recording ? 'Detener grabación' : 'Grabar')),
        ]),
        if (_recording)
          const Text('Grabando en este teléfono',
              style: TextStyle(color: Colors.red, fontSize: 12)),
      ],
      if (_videoCallSupported) ...[
        const SizedBox(height: 16),
        ElevatedButton.icon(
            onPressed: _playing && !_busy ? _toggleVideoCall : null,
            style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: _calling
                    ? const Color(0xFFCB3B3B)
                    : Theme.of(context).colorScheme.primary,
                foregroundColor: _calling ? Colors.white : Colors.black,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18))),
            icon: Icon(_calling ? Icons.call_end : Icons.video_call_outlined),
            label: Text(_calling ? 'Colgar' : 'Videollamar')),
      ],
      if (_calling && _playing)
        Align(
            alignment: Alignment.center,
            child: TextButton.icon(
                onPressed: _expandVideo,
                icon: const Icon(Icons.fullscreen),
                label: const Text('Pantalla completa'))),
    ]);
  }

  Widget _directionButton(String direction, IconData icon, String label,
      List<String> supported) {
    final enabled = widget.online && supported.contains(direction);
    final active = _activeDirection == direction;
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: enabled ? (_) => _startMove(direction) : null,
          onPointerUp: enabled ? (_) => _endMove(direction) : null,
          onPointerCancel: enabled ? (_) => _endMove(direction) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 100),
            margin: const EdgeInsets.all(4),
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: !enabled
                  ? Theme.of(context).disabledColor.withOpacity(0.08)
                  : active
                      ? scheme.primary
                      : scheme.primary.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 28,
              color: !enabled
                  ? Theme.of(context).disabledColor
                  : active
                      ? scheme.onPrimary
                      : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
