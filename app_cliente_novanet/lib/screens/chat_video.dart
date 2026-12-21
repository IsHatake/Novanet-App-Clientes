import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class VideoEnChat extends StatefulWidget {
  final Future<Uint8List> Function() cargar;
  final String tamano;
  const VideoEnChat({Key? key, required this.cargar, required this.tamano})
      : super(key: key);

  @override
  State<VideoEnChat> createState() => _VideoEnChatState();
}

class _VideoEnChatState extends State<VideoEnChat> with WidgetsBindingObserver {
  static const _channel = MethodChannel('novanet/chat_video');
  static _VideoEnChatState? _active;
  static int _next = 0;
  int? _id, _texture;
  int _duration = 1, _position = 0;
  double _aspect = 16 / 9;
  bool _loading = false, _playing = false, _error = false, _dragging = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _release() {
    _timer?.cancel();
    final id = _id;
    if (id != null) {
      _channel.invokeMethod<void>('release', {'id': id}).catchError((_) {});
    }
    if (_active == this) _active = null;
    _texture = _id = null;
    _loading = _playing = _dragging = false;
    _position = 0;
  }

  void _stop({bool failed = false}) {
    _release();
    if (mounted) setState(() => _error = failed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _release();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (_loading) _stop();
      if (_playing) _command('pause');
    }
  }

  Future<void> _start() async {
    if (_loading) return;
    _active?._stop();
    _active = this;
    final id = ++_next;
    _id = id;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final bytes = await widget.cargar();
      if (_id != id) return;
      final info = await _channel.invokeMapMethod<String, dynamic>('prepare',
          {'id': id, 'bytes': bytes}).timeout(const Duration(seconds: 15));
      if (_id != id) return;
      setState(() {
        _texture = info!['texture'];
        _duration = (info['duration'] as int).clamp(1, 2147483647).toInt();
        _aspect = info['width'] / info['height'];
        _loading = false;
      });
      await _command('play');
    } catch (_) {
      if (_id == id) _stop(failed: true);
    }
  }

  Future<void> _command(String action, [int? ms]) async {
    final id = _id;
    if (id == null) return;
    try {
      final data = await _channel.invokeMethod<dynamic>(
          action, {'id': id, if (ms != null) 'position': ms});
      if (_id != id) return;
      if (action == 'position' && (_dragging || !_playing)) return;
      setState(() {
        if (action == 'position') {
          _position = data['ms'];
          _playing = data['playing'];
          if (!_playing) _position = 0;
        } else if (action == 'seek') {
          _dragging = false;
        } else {
          _playing = action == 'play';
        }
      });
      if (!_playing) _timer?.cancel();
      if (action == 'play') {
        _timer?.cancel();
        _timer = Timer.periodic(const Duration(milliseconds: 400), (_) {
          if (!_dragging) _command('position');
        });
      }
    } catch (_) {
      if (_id == id) _stop(failed: true);
    }
  }

  String _time(int ms) =>
      '${ms ~/ 60000}:${((ms ~/ 1000) % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final texture = _texture;
    void toggle() => _command(_playing ? 'pause' : 'play');
    return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
            color: const Color(0xff101721),
            child: texture == null
                ? AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Center(
                        child: _loading
                            ? const CircularProgressIndicator(
                                color: Colors.white)
                            : TextButton.icon(
                                style: TextButton.styleFrom(
                                    foregroundColor: Colors.white),
                                onPressed: _start,
                                icon: const Icon(Icons.play_circle_fill_rounded,
                                    size: 40),
                                label: Text(_error
                                    ? 'Reintentar video'
                                    : 'Reproducir · ${widget.tamano}'))))
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    GestureDetector(
                        onTap: toggle,
                        child: AspectRatio(
                            aspectRatio: _aspect.clamp(.85, 2.4).toDouble(),
                            child: Center(
                                child: AspectRatio(
                                    aspectRatio: _aspect,
                                    child: Texture(textureId: texture))))),
                    Row(children: [
                      IconButton(
                          color: Colors.white,
                          tooltip: _playing ? 'Pausar' : 'Reproducir',
                          icon: Icon(_playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded),
                          onPressed: toggle),
                      Expanded(
                          child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                  thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 5),
                                  overlayShape: const RoundSliderOverlayShape(
                                      overlayRadius: 10)),
                              child: Slider(
                                  activeColor: const Color(0xFFFFBB30),
                                  inactiveColor: Colors.white38,
                                  value:
                                      _position.clamp(0, _duration).toDouble(),
                                  max: _duration.toDouble(),
                                  onChanged: (value) => setState(() {
                                        _dragging = true;
                                        _position = value.round();
                                      }),
                                  onChangeEnd: (value) =>
                                      _command('seek', value.round())))),
                      Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Text(
                              '${_time(_position)} / ${_time(_duration)}',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 11)))
                    ])
                  ])));
  }
}
