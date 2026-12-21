import 'dart:convert';
import 'package:app_cliente_novanet/widgets/tuya_alert_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('novanet/tuya');
  final calls = <MethodCall>[];
  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=');
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));
  testWidgets(
      'Event photos load by alert ID, expand and support multiple images',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: TuyaAlertPhotoCard(
                deviceId: 'camera',
                alertId: 'event',
                count: 2,
                title: 'Movimiento detectado',
                time: '10:15'))));
    await tester.pumpAndSettle();
    final initialCacheSize = PaintingBinding.instance.imageCache.currentSize;
    expect(calls.single.arguments, {
      'deviceId': 'camera',
      'alertId': 'event',
      'index': 0,
      'thumbnail': true
    });
    await tester.tap(find.text('Movimiento detectado'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsWidgets);
    expect(
        calls.any((c) =>
            c.arguments['thumbnail'] == false && c.arguments['index'] == 0),
        true);
    await tester.drag(find.byType(PageView), const Offset(-700, 0));
    await tester.pumpAndSettle();
    expect(find.text('Foto 2 de 2 · Desliza para ver más'), findsOneWidget);
    expect(
        calls.any((c) =>
            c.arguments['thumbnail'] == false && c.arguments['index'] == 1),
        true);
    expect(calls.every((c) => c.method == 'securityAlertImage'), true);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(PaintingBinding.instance.imageCache.currentSize,
        lessThanOrEqualTo(initialCacheSize));
  });
  testWidgets(
      'An alert without a picture stays readable without fetching an image',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: TuyaAlertPhotoCard(
                deviceId: 'camera',
                alertId: 'event',
                count: 0,
                title: 'Movimiento detectado',
                time: '10:15'))));
    await tester.pumpAndSettle();
    expect(find.text('Sin foto adjunta'), findsOneWidget);
    expect(calls, isEmpty);
    await tester.tap(find.text('Movimiento detectado'));
    await tester.pumpAndSettle();
    expect(find.byType(PageView), findsNothing);
  });
}
