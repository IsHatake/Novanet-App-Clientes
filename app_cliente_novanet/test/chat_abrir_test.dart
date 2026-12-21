import 'package:app_cliente_novanet/screens/chat_adjuntos.dart';
import 'package:app_cliente_novanet/service/chat_local.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('Descargar, abrir la copia y detectar si se eliminó',
      (tester) async {
    const view = MaterialApp(
        home: Scaffold(
            body: AdjuntoChat(
      mensaje: {
        'id': 17,
        'archivo': 'guia.pdf',
        'tipo': 'application/pdf',
        'bytes': 5
      },
      ticket: 'test',
      color: Colors.black,
    )));
    String? stored;
    int downloads = 0, opens = 0;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(chatAndroid, (call) async {
      switch (call.method) {
        case 'disponible':
          return stored == call.arguments['id'];
        case 'guardar':
          stored = call.arguments['id'];
          return 'Descargas/Novanet';
        case 'abrir':
          expect(call.arguments['tipo'], 'application/pdf');
          opens++;
          return stored == call.arguments['id'];
      }
      throw StateError(call.method);
    });
    addTearDown(() => messenger.setMockMethodCallHandler(chatAndroid, null));
    await tester.pumpWidget(view);
    await tester.pumpAndSettle();
    expect(find.text('Abrir'), findsNothing);
    await http.runWithClient(() async {
      await tester.tap(find.text('guia.pdf'));
      await tester.pumpAndSettle();
    },
        () => MockClient((req) async {
              downloads++;
              return http.Response('%PDF-', 200);
            }));
    expect(find.text('Abrir'), findsOneWidget);
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(opens, 1);
    expect(downloads, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(view);
    await tester.pumpAndSettle();
    expect(find.text('Abrir'), findsOneWidget);
    stored = null;
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Abrir'), findsNothing);
    expect(find.textContaining('Descargar'), findsOneWidget);
  });
}
