import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_cliente_novanet/service/speed_test_controller.dart';

void main() {
  late HttpServer server;
  late SpeedTestEngine engine;
  late int downBytes, upBytes, activeDownloads, peakDownloads;
  late bool fail;
  Future<void> Function(HttpRequest)? onUpload;
  setUp(() async {
    downBytes = upBytes = activeDownloads = peakDownloads = 0;
    fail = false;
    onUpload = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    // Network settings belong to the engine, not its isolate/UI controller.
    engine = SpeedTestEngine(
        server: Uri.parse('http://127.0.0.1:${server.port}'),
        phaseDuration: const Duration(milliseconds: 250),
        rampUp: const Duration(milliseconds: 40),
        sampleInterval: const Duration(milliseconds: 20),
        requestTimeout: const Duration(seconds: 2),
        downloadLimit: 4 * 1024 * 1024,
        uploadLimit: 4 * 1024 * 1024,
        downloadConnections: 2,
        uploadConnections: 2,
        latencySamples: 3);
    server.listen((request) async {
      var isDownload = false;
      try {
        if (fail) {
          request.response.statusCode = 503;
        } else if (request.method == 'POST') {
          await for (final data in request) {
            upBytes += data.length;
          }
          if (onUpload != null) await onUpload!(request);
          await Future<void>.delayed(const Duration(milliseconds: 20));
        } else {
          final bytes = int.parse(request.uri.queryParameters['bytes']!);
          request.response.headers
              .add('server-timing', 'cfL4;desc="rtt=25000"');
          request.response.headers.add('server-timing', 'cfSpeedEdge;dur=3');
          request.response.headers.set('cf-meta-city', 'Servidor de prueba');
          request.response.headers.set('cf-meta-colo', 'TEST');
          request.response.contentLength = bytes;
          if (bytes > 0) {
            isDownload = true;
            activeDownloads++;
            peakDownloads = math.max(peakDownloads, activeDownloads);
          }
          final block = Uint8List(64 * 1024);
          for (var sent = 0; sent < bytes;) {
            final count = math.min(block.length, bytes - sent);
            request.response.add(block.sublist(0, count));
            await request.response.flush();
            downBytes += count;
            sent += count;
            await Future<void>.delayed(const Duration(milliseconds: 2));
          }
        }
        await request.response.close();
      } catch (_) {
        // Finishing a time-bounded phase closes outstanding server sockets.
      } finally {
        if (isDownload) activeDownloads--;
      }
    });
  });
  tearDown(() async {
    engine.dispose();
    await server.close(force: true);
  });
  test('Measures real transfer data and finishes both time-bounded phases',
      () async {
    await engine.start();
    expect(engine.stage, SpeedTestStage.completed);
    expect(downBytes, greaterThan(0));
    expect(upBytes, greaterThan(0));
    expect(engine.transferredBytes, greaterThan(0));
    expect(engine.downloadMbps, greaterThan(0));
    expect(engine.uploadMbps, greaterThan(0));
    expect(engine.running, isFalse);
    expect(peakDownloads, greaterThanOrEqualTo(2));
  });
  test('Reads TCP latency, jitter and server metadata from repeated headers',
      () async {
    await engine.start();
    expect(engine.stage, SpeedTestStage.completed);
    expect(engine.latencyMs, 25);
    expect(engine.jitterMs, 0);
    expect(engine.serverLocation, 'Servidor de prueba (TEST)');
  });
  test('Receives upload acknowledgements before completing the measurement',
      () async {
    final arrived = Completer<void>();
    final acknowledge = Completer<void>();
    onUpload = (_) async {
      if (!arrived.isCompleted) arrived.complete();
      await acknowledge.future;
    };
    final run = engine.start();
    await arrived.future.timeout(const Duration(seconds: 5));
    expect(engine.downloadMbps, greaterThan(0));
    expect(engine.stage, SpeedTestStage.upload);
    expect(engine.running, isTrue);
    acknowledge.complete();
    await run;
    expect(engine.stage, SpeedTestStage.completed);
    expect(engine.uploadMbps, greaterThan(0));
  });
  test('Cancelling upload closes active requests and permits a fresh run',
      () async {
    final arrived = Completer<void>();
    final hold = Completer<void>();
    onUpload = (_) async {
      if (!arrived.isCompleted) arrived.complete();
      await hold.future;
    };
    final run = engine.start();
    await arrived.future.timeout(const Duration(seconds: 5));
    engine.cancel();
    await run.timeout(const Duration(seconds: 3));
    hold.complete();
    expect(engine.stage, SpeedTestStage.cancelled);
    expect(engine.running, isFalse);
    onUpload = null;
    await engine.start();
    expect(engine.stage, SpeedTestStage.completed);
    expect(engine.error, isNull);
  });
  test('Server failure reports an error and retry recovers', () async {
    fail = true;
    await engine.start();
    expect(engine.stage, SpeedTestStage.failed);
    expect(engine.error, contains('503'));
    expect(engine.downloadMbps, isNull);
    expect(engine.uploadMbps, isNull);
    fail = false;
    await engine.start();
    expect(engine.stage, SpeedTestStage.completed);
    expect(engine.error, isNull);
  });
}
