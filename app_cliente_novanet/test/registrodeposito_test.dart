import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file/memory.dart';
import 'package:app_cliente_novanet/screens/registrodeposito.dart';
import 'package:app_cliente_novanet/screens/deposito_components.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_ml_kit/google_ml_kit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({
      'fcNombreUsuario': 'Cliente de prueba',
      'fcIdentidad': '0801199012345',
      'fcTelefono': '99990000'
    });
  });
  Future<void> open(WidgetTester tester, Widget child,
      {double scale = 1, Size size = const Size(390, 844)}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!),
        home: child));
    await tester.pumpAndSettle();
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  MockClient noNetwork() =>
      MockClient((request) async => http.Response('{"ip":"127.0.0.1"}', 200));

  testWidgets(
      'Deposit form adapts to both themes, enlarged text and keyboard with cached identity locked',
      (tester) async {
    for (final dark in [false, true]) {
      final colors = ColorNotifire()..setIsDark = dark;
      await open(
          tester, RegistroDepositoScreen(notifire: colors, client: noNetwork()),
          size: const Size(320, 568), scale: 1.6);
      expect(find.text('Tu pago, en un paso.'), findsOneWidget);
      expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          colors.backgroundColor);
      expect(
          tester
              .widgetList<TextField>(find.byType(TextField))
              .elementAt(1)
              .readOnly,
          isTrue);
      expect(
          tester
              .widgetList<TextField>(find.byType(TextField))
              .elementAt(2)
              .readOnly,
          isTrue);
      await tap(
          tester, find.widgetWithText(FilledButton, 'Registrar depósito'));
      expect(find.text('Ingresa el monto de tu depósito.'), findsOneWidget);
      expect(
          find.text('Agrega el comprobante de tu depósito.'), findsOneWidget);
      await tester.ensureVisible(find.byType(TextFormField).first);
      await tester.enterText(find.byType(TextFormField).first, '0');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tap(
          tester, find.widgetWithText(FilledButton, 'Registrar depósito'));
      expect(find.textContaining('mayor que cero'), findsOneWidget);
      colors.setIsDark = !dark;
      await tester.pumpAndSettle();
      expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          colors.backgroundColor);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
      'OCR amount chooser requires confirmation and can expose source text',
      (tester) async {
    final colors = ColorNotifire()..setIsDark = false;
    DepositAmountOption? selected;
    await open(
        tester,
        Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () async {
                      selected = await showDialog<DepositAmountOption>(
                          context: context,
                          builder: (_) => DepositAmountDialog(
                              colors: colors,
                              options: const [
                                DepositAmountOption(1500, 'Monto total'),
                                DepositAmountOption(15, 'Comisión')
                              ],
                              detectedText:
                                  'Monto total L 1,500.00\nComisión L 15.00',
                              format: (value) =>
                                  NumberFormat('#,##0.00', 'en_US')
                                      .format(value),
                              onManual: () => Navigator.pop(context)));
                    },
                    child: const Text('Elegir')))),
        size: const Size(320, 568),
        scale: 1.6);
    await tap(tester, find.text('Elegir'));
    expect(selected, isNull);
    await tap(tester, find.text('L 15.00'));
    await tap(tester, find.text('Ver todo el texto detectado'));
    expect(
        find.text('Monto total L 1,500.00\nComisión L 15.00'), findsOneWidget);
    colors.setIsDark = true;
    await tester.pumpAndSettle();
    await tap(tester, find.text('Usar L 15.00'));
    expect(selected!.value, 15);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sugiere el monto transferido sin sumar la comisión',
      (tester) async {
    await open(
        tester,
        RegistroDepositoScreen(
          notifire: ColorNotifire(),
          client: noNetwork(),
          pickImage: () async => File('images/bill.png'),
          readText: (_) async => RecognizedText(
              text:
                  'Monto transferido L 1.500,50\nComisión L 15.00\nTotal L 1,515.50',
              blocks: []),
        ));
    await tap(tester, find.text('Seleccionar imagen'));
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        '1,500.50');
    expect(find.byType(DepositAmountDialog), findsNothing);
  });

  testWidgets(
      'Upload preserves API payload, prevents duplicate requests and shows success only after confirmation',
      (tester) async {
    final colors = ColorNotifire();
    final response = Completer<http.Response>();
    final posts = <http.Request>[];
    final client = MockClient((request) async {
      if (request.method == 'GET') {
        return http.Response('{"ip":"127.0.0.1"}', 200);
      }
      posts.add(request);
      return response.future;
    });
    final fixtureBytes = File('images/bill.png').readAsBytesSync();
    final file = MemoryFileSystem().file('bill.png')
      ..writeAsBytesSync(fixtureBytes);
    await open(
        tester,
        RegistroDepositoScreen(
            notifire: colors,
            client: client,
            pickImage: () async => file,
            readText: (_) async => RecognizedText(text: '', blocks: [])));
    await tap(tester, find.text('Seleccionar imagen'));
    await tester.enterText(find.byType(TextFormField).first, '1,500.00');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester
        .ensureVisible(find.widgetWithText(FilledButton, 'Registrar depósito'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Registrar depósito'));
    await tester.pump();
    await tester.pump();
    expect(posts.length, 1);
    expect(find.text('Comprobante enviado'), findsNothing);
    expect(find.text('Enviando comprobante…'), findsOneWidget);
    expect(
        posts.single.url.path, endsWith('/Servicio/SubirComprobanteDeposito'));
    final data = jsonDecode(posts.single.body) as Map;
    expect(data['pcIdentidad'], '0801199012345');
    expect(data['pnValordelDeposito'], 1500);
    expect(data['pcArchivo'], base64Encode(fixtureBytes));
    expect(data['pcNombreArchivo'], endsWith('.png'));
    await tester.tap(find.text('Enviando comprobante…'));
    await tester.pump();
    expect(posts.length, 1);
    response.complete(http.Response('{}', 200));
    await tester.pumpAndSettle();
    expect(find.text('Comprobante enviado'), findsOneWidget);
    expect(find.text('L 1,500.00'), findsOneWidget);
    expect(find.textContaining('Esto no confirma todavía'), findsOneWidget);
    expect(find.text('Volver a pagos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
