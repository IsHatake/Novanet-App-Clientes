import 'dart:convert';
import 'package:app_cliente_novanet/screens/tuya_gallery_screen.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('novanet/tuya');
  final calls = <MethodCall>[];
  var empty = false;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    calls.clear();
    empty = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'mediaLibraryPermission') return false;
      if (call.method == 'mediaLibraryList') {
        return jsonEncode(empty
            ? []
            : [
                {
                  'uri': 'content://photo/1',
                  'time': 1796144400,
                  'video': false,
                  'name': 'Novanet_photo.jpg'
                },
                {
                  'uri': 'content://video/2',
                  'time': 1796144300,
                  'video': true,
                  'name': 'Novanet_video.mp4'
                },
              ]);
      }
      if (call.method == 'mediaLibraryImage')
        return base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=');
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => ColorNotifire()..setIsDark = false,
        child: const MaterialApp(home: TuyaGalleryScreen())));
    await tester.pumpAndSettle();
  }

  testWidgets('Stored photos open with zoom and videos use their validated URI',
      (tester) async {
    await open(tester);
    expect(find.byType(GridView), findsOneWidget);
    await tester.tap(find.text('Capturas'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.play_circle_fill), findsNothing);
    await tester.tap(find.byType(Image).first);
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(calls.lastWhere((c) => c.method == 'mediaLibraryImage').arguments,
        {'uri': 'content://photo/1', 'thumbnail': false});
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Videos'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.play_circle_fill));
    await tester.pumpAndSettle();
    expect(
        calls.singleWhere((c) => c.method == 'mediaLibraryOpenVideo').arguments,
        {'uri': 'content://video/2'});
  });
  testWidgets('Empty gallery explains how to save and can refresh',
      (tester) async {
    empty = true;
    await open(tester);
    expect(find.text('Todavía no tienes capturas ni grabaciones guardadas.'),
        findsOneWidget);
    expect(calls.where((c) => c.method == 'mediaLibraryImage'), isEmpty);
    empty = false;
    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNWidgets(2));
    expect(calls.where((c) => c.method == 'mediaLibraryOpenVideo'), isEmpty);
  });
}
