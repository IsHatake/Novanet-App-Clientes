import 'dart:convert';
import 'package:app_cliente_novanet/screens/chat_adjuntos.dart';
import 'package:app_cliente_novanet/service/chat_local.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const channel = MethodChannel('novanet/chat_video');
  final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=');
  Widget view(String tipo) => MaterialApp(
          home: Scaffold(
              body:
                  AdjuntoChat(ticket: 'prueba', color: Colors.black, mensaje: {
        'archivo': tipo == 'image/png' ? 'foto.png' : 'video.mp4',
        'tipo': tipo,
        'bytes': bytes.length,
        'id': 20,
      })));
  final events = <String>[];
  int requests = 0;
  MockClient client() => MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer prueba');
        requests++;
        return http.Response.bytes(bytes, 200);
      });
  setUp(() {
    requests = 0;
    events.clear();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(chatAndroid, (call) async {
      events.add(call.method);
      return false;
    });
    messenger.setMockMethodCallHandler(channel, (call) async {
      events.add(call.method);
      if (call.method == 'prepare') {
        return {'texture': 1, 'width': 640, 'height': 360, 'duration': 5000};
      }
      if (call.method == 'position') return {'ms': 500, 'playing': true};
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(chatAndroid, null);
      messenger.setMockMethodCallHandler(channel, null);
    });
  });
  testWidgets('La foto se muestra y se amplía sin guardarla', (tester) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(view('image/png'));
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
      await tester.tap(find.byType(Image));
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(requests, 1);
      expect(events, isNot(contains('guardar')));
    }, client);
  });
  testWidgets('El MP4 se carga al tocar y se pausa sin guardarlo',
      (tester) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(view('video/mp4'));
      await tester.pumpAndSettle();
      expect(requests, 0);
      await tester.tap(find.textContaining('Reproducir'));
      await tester.pumpAndSettle();
      expect(find.byType(Texture), findsOneWidget);
      await tester.tap(find.byTooltip('Pausar'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(requests, 1);
      expect(
          events, containsAllInOrder(['prepare', 'play', 'pause', 'release']));
      expect(events, isNot(contains('guardar')));
    }, client);
  });
}
