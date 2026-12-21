import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum SpeedTestStage {
  idle,
  latency,
  download,
  upload,
  completed,
  cancelled,
  failed,
}

/// Speed test against Cloudflare's HTTPS measurement endpoints, using the
/// same ideas as Speedtest by Ookla:
///
/// * several parallel TCP connections per direction, so one connection's
///   congestion window does not cap the result;
/// * bytes are counted while they stream (not when a request finishes), so
///   per-request overhead does not lower the number;
/// * time-bounded phases with large, adaptive request sizes, so fast links are
///   not cut short by a small byte budget;
/// * the TCP ramp-up is discarded and the throughput samples are trimmed
///   (slowest 30% and fastest 10% dropped) before averaging;
/// * latency subtracts the server's own processing time (Server-Timing) and
///   reports jitter.
class SpeedTestEngine {
  final Uri server;
  final Duration phaseDuration;
  final Duration rampUp;
  final Duration sampleInterval;
  final Duration requestTimeout;
  final int downloadLimit;
  final int uploadLimit;
  final int downloadConnections;
  final int uploadConnections;
  final int latencySamples;

  HttpClient? _client;
  bool _cancelled = false;
  bool _disposed = false;
  bool _running = false;
  void Function()? onChange;
  Timer? _ticker;
  Uint8List? _uploadBlock;

  SpeedTestStage stage = SpeedTestStage.idle;
  double? downloadMbps, uploadMbps, latencyMs, jitterMs;

  /// Cloudflare location that served the test (e.g. "Bogotá (BOG)").
  String? serverLocation;
  double progress = 0;
  int transferredBytes = 0;
  String? error;

  /// Technical cause of the last failure, for logs and support.
  String? errorDetail;

  /// HTTP status of the failure, when the server answered with an error.
  int? errorCode;
  SpeedTestStage _lastPhase = SpeedTestStage.idle;
  bool get running => _running;

  SpeedTestEngine({
    Uri? server,
    this.phaseDuration = const Duration(seconds: 12),
    this.rampUp = const Duration(milliseconds: 2500),
    this.sampleInterval = const Duration(milliseconds: 250),
    this.requestTimeout = const Duration(seconds: 12),
    this.downloadLimit = 1000 * 1000 * 1000,
    this.uploadLimit = 500 * 1000 * 1000,
    this.downloadConnections = 8,
    this.uploadConnections = 6,
    this.latencySamples = 12,
  }) : server = server ?? Uri.parse('https://speed.cloudflare.com');

  HttpClient _newClient(int connections) => HttpClient()
    ..userAgent = 'Novanet-SpeedTest/2.0'
    ..maxConnectionsPerHost = connections
    ..connectionTimeout = requestTimeout
    ..idleTimeout = const Duration(seconds: 30)
    ..autoUncompress = false;

  void _emit() {
    if (!_disposed) onChange?.call();
  }

  Uri _endpoint(String path, int bytes) => server.replace(
    path: path,
    queryParameters: {
      'bytes': '$bytes',
      'novanet': '${DateTime.now().microsecondsSinceEpoch}',
    },
  );

  void _check() {
    if (_cancelled || _disposed) throw const _Cancelled();
  }

  void _status(SpeedTestStage value) {
    stage = value;
    _lastPhase = value;
    progress = 0;
    _emit();
  }

  Future<void> start() async {
    if (_running || _disposed) return;
    _running = true;
    _cancelled = false;
    downloadMbps = uploadMbps = latencyMs = jitterMs = null;
    serverLocation = null;
    transferredBytes = 0;
    error = errorDetail = null;
    errorCode = null;
    try {
      await _measureLatency();
      _check();
      downloadMbps = await _measure(upload: false);
      _check();
      uploadMbps = await _measure(upload: true);
      _check();
      _status(SpeedTestStage.completed);
      progress = 1;
    } catch (e, st) {
      if (_cancelled || _disposed || e is _Cancelled) {
        stage = SpeedTestStage.cancelled;
      } else {
        stage = SpeedTestStage.failed;
        errorDetail = '$stage: $e';
        errorCode = e is _HttpFailure ? e.code : null;
        debugPrint('SpeedTest failed during ${_lastPhase.name}: $e\n$st');
        error = e is _HttpFailure
            ? 'El servidor de prueba no está disponible (${e.code}). Inténtalo más tarde.'
            : 'No se pudo completar la medición. Revisa tu conexión y vuelve a intentarlo.';
      }
    } finally {
      _ticker?.cancel();
      _client?.close(force: true);
      _client = null;
      _running = false;
      _emit();
    }
  }

  // ---------------------------------------------------------------- latency

  Future<void> _measureLatency() async {
    _status(SpeedTestStage.latency);
    final client = _client = _newClient(1);
    final rtts = <double>[];
    // The first request opens DNS/TCP/TLS and is not counted.
    for (var i = 0; i <= latencySamples; i++) {
      _check();
      final watch = Stopwatch()..start();
      final request = await client
          .getUrl(_endpoint('/__down', 0))
          .timeout(requestTimeout);
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache, no-store');
      final response = await request.close().timeout(requestTimeout);
      // Time to response headers = network round trip + server work.
      final elapsed = watch.elapsedMicroseconds / 1000;
      _validate(response);
      if (i == 0) serverLocation = _location(response.headers);
      await response.drain<void>().timeout(requestTimeout);
      if (i > 0) {
        // Prefer the TCP round trip Cloudflare measured on this connection
        // (like Speedtest's ping); otherwise HTTP time minus server time.
        final tcpRtt = _tcpRtt(response.headers);
        final serverMs = _serverTime(response.headers) ?? 0;
        rtts.add(tcpRtt ?? math.max(elapsed - serverMs, 0.1));
        progress = i / latencySamples;
        _emit();
      }
    }
    final sorted = [...rtts]..sort();
    latencyMs = sorted[sorted.length ~/ 2];
    var diff = 0.0;
    for (var i = 1; i < rtts.length; i++) {
      diff += (rtts[i] - rtts[i - 1]).abs();
    }
    jitterMs = rtts.length > 1 ? diff / (rtts.length - 1) : 0;
    client.close(force: true);
    _client = null;
    _emit();
  }

  static final _cfDuration = RegExp(
    r'(?:^|,\s*)cfReq(?:uest)?Dur(?:ation)?;\s*dur=([0-9.]+)',
    caseSensitive: false,
  );
  static final _cfSpeed = RegExp(
    r'(?:^|,\s*)cfSpeed[a-zA-Z]*;\s*dur=([0-9.]+)',
    caseSensitive: false,
  );

  /// Server processing time in ms from the Server-Timing header(s), if any.
  /// Cloudflare sends this header more than once, so read every value
  /// (HttpHeaders.value throws when a header repeats).
  double? _serverTime(HttpHeaders headers) {
    final values = headers['server-timing'];
    if (values == null || values.isEmpty) return null;
    final all = values.join(', ');
    final match = _cfDuration.firstMatch(all);
    if (match != null) {
      final dur = double.tryParse(match.group(1)!);
      if (dur != null && dur > 0) return dur;
    }
    // Current format: cfSpeedEdge;dur=3, cfSpeedWorker;dur=19 — the sum is
    // the time spent on Cloudflare's side (same rule as Cloudflare's own test).
    var sum = 0.0;
    for (final m in _cfSpeed.allMatches(all)) {
      sum += double.tryParse(m.group(1)!) ?? 0;
    }
    return sum > 0 ? sum : null;
  }

  static final _cfL4Rtt = RegExp(r'cfL4;[^,]*?[?&"]rtt=([0-9]+)');

  /// TCP round trip in ms from Cloudflare's `cfL4` Server-Timing entry
  /// (reported in microseconds), if present.
  double? _tcpRtt(HttpHeaders headers) {
    final values = headers['server-timing'];
    if (values == null) return null;
    final match = _cfL4Rtt.firstMatch(values.join(', '));
    final us = match == null ? null : int.tryParse(match.group(1)!);
    return us == null || us <= 0 ? null : us / 1000;
  }

  String? _header(HttpHeaders headers, String name) {
    final values = headers[name];
    return values == null || values.isEmpty ? null : values.first;
  }

  String? _location(HttpHeaders headers) {
    final city = _header(headers, 'cf-meta-city');
    final colo = _header(headers, 'cf-meta-colo');
    if (city != null && colo != null) return '$city ($colo)';
    return colo ?? city;
  }

  void _validate(HttpClientResponse response) {
    if (response.statusCode != HttpStatus.ok) {
      throw _HttpFailure(response.statusCode);
    }
  }

  // ------------------------------------------------------------- throughput

  Future<double> _measure({required bool upload}) async {
    _status(upload ? SpeedTestStage.upload : SpeedTestStage.download);
    final connections = upload ? uploadConnections : downloadConnections;
    final limit = upload ? uploadLimit : downloadLimit;
    final client = _client = _newClient(connections);
    final watch = Stopwatch()..start();

    var moved = 0; // bytes moved in this phase, counted while streaming
    // Upload only: bytes confirmed by the server, and when. The OS send
    // buffer can hold megabytes, so bytes handed to the socket are not yet
    // sent; the final upload figure uses server-confirmed bytes instead.
    var acked = 0;
    final completions = <_Point>[];
    var stop = false;
    Object? lastError;

    void onBytes(int n) {
      moved += n;
      transferredBytes += n;
    }

    // Throughput sampling: one sample per interval after the ramp-up.
    final samples = <double>[];
    final history = <_Point>[const _Point(0, 0)];
    var last = history.first;
    var rampBytes = -1, rampUs = 0;
    _ticker = Timer.periodic(sampleInterval, (_) {
      final now = _Point(watch.elapsedMicroseconds, moved);
      if (now.us >= rampUp.inMicroseconds) {
        if (rampBytes < 0) {
          rampBytes = now.bytes;
          rampUs = now.us;
        } else {
          samples.add(_mbps(now.bytes - last.bytes, now.us - last.us));
        }
      }
      last = now;
      // Live value: average over the last ~1.5 s.
      history.add(now);
      while (history.length > 2 && now.us - history[1].us >= 1500000) {
        history.removeAt(0);
      }
      final live = _mbps(
        now.bytes - history.first.bytes,
        now.us - history.first.us,
      );
      if (upload) {
        uploadMbps = live;
      } else {
        downloadMbps = live;
      }
      progress = (now.us / phaseDuration.inMicroseconds).clamp(0.0, 1.0);
      if (!stop && (now.us >= phaseDuration.inMicroseconds || moved >= limit)) {
        stop = true;
        // Aborts the in-flight requests; workers then exit.
        client.close(force: true);
      }
      _emit();
    });

    Future<void> worker() async {
      // Start small so slow links get samples quickly, then grow so each
      // request lasts long enough that request overhead is negligible.
      var size = upload ? 100 * 1000 : 1000 * 1000;
      final maxSize = upload ? 25 * 1000 * 1000 : 100 * 1000 * 1000;
      var failures = 0;
      while (!stop) {
        _check();
        final timer = Stopwatch()..start();
        try {
          await _transfer(
            client,
            upload: upload,
            bytes: size,
            onBytes: onBytes,
            stopped: () => stop,
          );
          failures = 0;
          if (upload) {
            acked += size;
            completions.add(_Point(watch.elapsedMicroseconds, acked));
          }
          if (timer.elapsedMilliseconds < (upload ? 1000 : 2000)) {
            size = math.min(size * 2, maxSize);
          }
        } catch (e) {
          _check();
          if (stop) return;
          lastError = e;
          debugPrint(
            'SpeedTest ${upload ? 'upload' : 'download'} '
            'request of $size bytes failed: $e',
          );
          if (e is _HttpFailure || ++failures >= 3) return;
        }
      }
    }

    try {
      await Future.wait(List.generate(connections, (_) => worker()));
      _check();
      final elapsedUs = watch.elapsedMicroseconds;
      if (moved == 0) throw lastError ?? const FormatException('No data');
      if (upload) {
        // Rate between the first confirmed request after the ramp-up and
        // the last one: bytes confirmed in between, over that time.
        final steady = completions
            .where((p) => p.us >= rampUp.inMicroseconds)
            .toList();
        if (steady.length >= 2 && steady.last.us > steady.first.us) {
          return _mbps(
            steady.last.bytes - steady.first.bytes,
            steady.last.us - steady.first.us,
          );
        }
        if (completions.length >= 2 &&
            completions.last.us > completions.first.us) {
          return _mbps(
            completions.last.bytes - completions.first.bytes,
            completions.last.us - completions.first.us,
          );
        }
        if (acked > 0 && completions.isNotEmpty) {
          return _mbps(acked, completions.last.us);
        }
      }
      if (samples.length >= 4) {
        // Ookla-style trimmed mean: drop slowest 30% and fastest 10%.
        samples.sort();
        final from = (samples.length * 0.3).floor();
        final to = math.max(from + 1, (samples.length * 0.9).ceil());
        final kept = samples.sublist(from, math.min(to, samples.length));
        return kept.reduce((a, b) => a + b) / kept.length;
      }
      if (rampBytes >= 0 && elapsedUs > rampUs) {
        return _mbps(moved - rampBytes, elapsedUs - rampUs);
      }
      return _mbps(moved, elapsedUs);
    } finally {
      _ticker?.cancel();
      client.close(force: true);
      if (identical(_client, client)) _client = null;
    }
  }

  static double _mbps(int bytes, int micros) =>
      micros <= 0 ? 0 : bytes * 8 / micros;

  Future<void> _transfer(
    HttpClient client, {
    required bool upload,
    required int bytes,
    required void Function(int) onBytes,
    required bool Function() stopped,
  }) async {
    final uri = _endpoint(upload ? '/__up' : '/__down', bytes);
    final request = await client
        .openUrl(upload ? 'POST' : 'GET', uri)
        .timeout(requestTimeout);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache, no-store');
    if (upload) {
      request.headers.contentType = ContentType.binary;
      request.contentLength = bytes;
      // No overall timeout: a slow upload is still valid data, and the phase
      // timer aborts it when the measurement window ends.
      await request.addStream(_payload(bytes, onBytes, stopped));
    }
    final response = await request.close().timeout(requestTimeout);
    _validate(response);
    var received = 0;
    // Stream.timeout is an inactivity timeout, not a total-duration limit.
    await for (final chunk in response.timeout(requestTimeout)) {
      _check();
      received += chunk.length;
      if (!upload) onBytes(chunk.length);
    }
    _check();
    if (!upload && received != bytes && !stopped()) {
      throw const FormatException('Incomplete download');
    }
  }

  Stream<List<int>> _payload(
    int length,
    void Function(int) onBytes,
    bool Function() stopped,
  ) async* {
    final block = _uploadBlock ??= _randomBlock(256 * 1024);
    var sent = 0;
    while (sent < length) {
      _check();
      if (stopped()) return;
      final count = math.min(block.length, length - sent);
      // Counted as it is handed to the socket; backpressure keeps the
      // buffered amount small, and the ramp-up discards the initial fill.
      onBytes(count);
      sent += count;
      yield count == block.length
          ? block
          : Uint8List.sublistView(block, 0, count);
    }
  }

  static Uint8List _randomBlock(int size) {
    // Non-compressible data, generated once per controller.
    final random = math.Random();
    final block = Uint8List(size);
    for (var i = 0; i < size; i++) {
      block[i] = random.nextInt(256);
    }
    return block;
  }

  void cancel() {
    if (!_running) return;
    _cancelled = true;
    stage = SpeedTestStage.cancelled;
    _ticker?.cancel();
    _client?.close(force: true);
    _emit();
  }

  void dispose() {
    _disposed = true;
    cancel();
  }

  Map<String, Object?> snapshot() => {
    'stage': stage.index,
    'down': downloadMbps,
    'up': uploadMbps,
    'lat': latencyMs,
    'jit': jitterMs,
    'loc': serverLocation,
    'progress': progress,
    'bytes': transferredBytes,
    'error': error,
    'detail': errorDetail,
    'code': errorCode,
    'phase': _lastPhase.index,
    'running': _running,
  };
}

/// Runs [SpeedTestEngine] in a background isolate so that drawing the UI does
/// not compete with the network work (on phones this was costing up to half
/// of the measured speed), and exposes its state as a [ChangeNotifier].
class SpeedTestController extends ChangeNotifier {
  final Uri? server;
  SpeedTestController({this.server});

  SpeedTestStage stage = SpeedTestStage.idle;
  double? downloadMbps, uploadMbps, latencyMs, jitterMs;
  String? serverLocation;
  double progress = 0;
  int transferredBytes = 0;
  String? error;
  String? errorDetail;

  /// HTTP status of the failure, when the server answered with an error.
  int? errorCode;

  /// Last measuring phase reached (latency, download or upload): where a
  /// cancelled or failed test stopped.
  SpeedTestStage lastPhase = SpeedTestStage.idle;

  /// Samples a full phase produces (12 s every 250 ms), for charts.
  static const int samplesPerPhase = 48;

  /// Live speed samples of the current or last phase, one per ~250 ms.
  final List<double> downloadSamples = [];
  final List<double> uploadSamples = [];
  bool _running = false;
  bool _disposed = false;
  bool get running => _running;

  Isolate? _isolate;
  SendPort? _commands;
  bool _cancelRequested = false;

  Future<void> start() async {
    if (_running || _disposed) return;
    _running = true;
    _cancelRequested = false;
    stage = SpeedTestStage.latency;
    downloadMbps = uploadMbps = latencyMs = jitterMs = null;
    serverLocation = error = errorDetail = null;
    errorCode = null;
    lastPhase = SpeedTestStage.latency;
    downloadSamples.clear();
    uploadSamples.clear();
    progress = 0;
    transferredBytes = 0;
    _emit();
    final port = ReceivePort();
    final done = Completer<void>();
    port.listen((message) {
      if (done.isCompleted) return;
      if (message is SendPort) {
        _commands = message;
        if (_cancelRequested) message.send('cancel');
      } else if (message is Map) {
        _apply(message);
        if (message['final'] == true && !done.isCompleted) done.complete();
      }
    });
    try {
      _isolate = await Isolate.spawn(
        _speedTestIsolate,
        [port.sendPort, server?.toString()],
        debugName: 'speed-test',
        errorsAreFatal: true,
      );
      _isolate!.addOnExitListener(
        port.sendPort,
        response: {
          'final': true,
          'stage': SpeedTestStage.failed.index,
          'error':
              'No se pudo completar la medición. Revisa tu conexión y '
              'vuelve a intentarlo.',
          'running': false,
        },
      );
      await done.future;
    } catch (e) {
      stage = SpeedTestStage.failed;
      error =
          'No se pudo completar la medición. Revisa tu conexión y '
          'vuelve a intentarlo.';
      errorDetail = '$e';
    } finally {
      port.close();
      _isolate?.kill(priority: Isolate.immediate);
      _isolate = null;
      _commands = null;
      _running = false;
      if (_cancelRequested && stage != SpeedTestStage.completed) {
        stage = SpeedTestStage.cancelled;
      }
      _emit();
    }
  }

  void _apply(Map message) {
    stage = SpeedTestStage.values[message['stage'] as int];
    if (message.containsKey('down')) {
      downloadMbps = message['down'] as double?;
      uploadMbps = message['up'] as double?;
      latencyMs = message['lat'] as double?;
      jitterMs = message['jit'] as double?;
      serverLocation = message['loc'] as String?;
      progress = message['progress'] as double;
      transferredBytes = message['bytes'] as int;
    }
    error = message['error'] as String?;
    errorDetail = message['detail'] as String? ?? errorDetail;
    if (message.containsKey('phase')) {
      errorCode = message['code'] as int?;
      lastPhase = SpeedTestStage.values[message['phase'] as int];
    }
    if (stage == SpeedTestStage.download && downloadMbps != null) {
      downloadSamples.add(downloadMbps!);
    } else if (stage == SpeedTestStage.upload && uploadMbps != null) {
      uploadSamples.add(uploadMbps!);
    }
    _emit();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  void cancel() {
    if (!_running) return;
    _cancelRequested = true;
    stage = SpeedTestStage.cancelled;
    _commands?.send('cancel');
    // Give the engine a moment to close its sockets, then stop it anyway.
    Future.delayed(const Duration(seconds: 2), () {
      _isolate?.kill(priority: Isolate.immediate);
    });
    _emit();
  }

  @override
  void dispose() {
    cancel();
    _isolate?.kill(priority: Isolate.immediate);
    _disposed = true;
    super.dispose();
  }
}

Future<void> _speedTestIsolate(List<Object?> args) async {
  final out = args[0] as SendPort;
  final server = args[1] as String?;
  final commands = ReceivePort();
  final engine = SpeedTestEngine(
    server: server == null ? null : Uri.parse(server),
  );
  var lastSent = 0;
  final clock = Stopwatch()..start();
  var lastStage = engine.stage;
  engine.onChange = () {
    // Throttle to ~10 updates per second, but always send stage changes.
    final now = clock.elapsedMilliseconds;
    if (engine.stage == lastStage && now - lastSent < 100) return;
    lastStage = engine.stage;
    lastSent = now;
    out.send(engine.snapshot());
  };
  commands.listen((message) {
    if (message == 'cancel') engine.cancel();
  });
  out.send(commands.sendPort);
  await engine.start();
  out.send({...engine.snapshot(), 'final': true});
  commands.close();
}

class _Point {
  final int us, bytes;
  const _Point(this.us, this.bytes);
}

class _Cancelled implements Exception {
  const _Cancelled();
}

class _HttpFailure implements Exception {
  final int code;
  const _HttpFailure(this.code);
}
