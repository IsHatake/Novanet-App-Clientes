import 'dart:convert';
import 'package:app_cliente_novanet/screens/monitoreo_camarasscreen.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late ColorNotifire colors;
  late List<String> names;
  late List<VoidCallback> loaded, failed;
  late bool serverError;
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'fiIDUnico': '42'});
    colors = ColorNotifire();
    names = ['Entrada', 'Sala', 'Garaje'];
    loaded = [];
    failed = [];
    serverError = false;
  });

  Future<void> open(WidgetTester tester,
      {double width = 390, double scale = 1}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = MockClient((request) async {
      expect(request.url.queryParameters['piIDUsuarioApp'], '42');
      if (serverError) return http.Response('', 500);
      return http.Response.bytes(
          utf8.encode(jsonEncode({
            'success': true,
            'data': [
              for (final name in names)
                {
                  'fcNombreCamara': name,
                  'fcURLCamara': 'https://example.test/$name'
                }
            ]
          })),
          200);
    });
    await tester.pumpWidget(ChangeNotifierProvider.value(
        value: colors,
        child: MaterialApp(
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!),
            home: CamarasWebView_screen(
                client: client,
                previewBuilder: (uri, ready, fail) {
                  loaded.add(ready);
                  failed.add(fail);
                  return Center(child: Text('Video ${uri.path}'));
                }))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
  }

  testWidgets('Cambio de cámara, carga tardía, reintento y ampliación',
      (tester) async {
    await open(tester);
    expect(find.text('3 asignadas'), findsOneWidget);
    expect(find.text('CARGANDO'), findsOneWidget);
    await tester.tap(find.text('Sala'));
    await tester.pump();
    loaded.first();
    await tester.pump();
    expect(find.text('CARGANDO'), findsOneWidget);
    failed.last();
    await tester.pumpAndSettle();
    expect(find.text('SIN CONEXIÓN'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    loaded.last();
    await tester.pumpAndSettle();
    expect(find.text('VISTA PREVIA'), findsOneWidget);
    await tester.tap(find.text('Ampliar'));
    await tester.pumpAndSettle();
    expect(find.text('Video /Sala'), findsOneWidget);
    expect(find.text('Mis cámaras'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(loaded.length, 3);
    await tester.tap(find.text('Recargar'));
    await tester.pump();
    expect(loaded.length, 4);
    await tester.pump(const Duration(seconds: 31));
    expect(find.text('SIN CONEXIÓN'), findsOneWidget);
  });

  testWidgets('Recupera la lista vacía y admite ambos temas con texto grande',
      (tester) async {
    names = [];
    await open(tester, width: 320, scale: 1.6);
    expect(find.text('0 asignadas'), findsOneWidget);
    colors.setIsDark = false;
    await tester.pumpAndSettle();
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        colors.backgroundColor);
    names = ['Entrada principal de la casa', 'Sala', 'Garaje', 'Patio'];
    await tester.ensureVisible(find.text('Actualizar cámaras'));
    await tester.tap(find.text('Actualizar cámaras'));
    await tester.pump();
    await tester.pump();
    loaded.last();
    await tester.pumpAndSettle();
    expect(find.text('4 asignadas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Distingue error de lista y cuenta sin cámaras', (tester) async {
    serverError = true;
    await open(tester);
    expect(find.text('No pudimos cargar tus cámaras'), findsOneWidget);
    serverError = false;
    names = [];
    await tester.tap(find.byTooltip('Actualizar lista'));
    await tester.pumpAndSettle();
    expect(find.text('Aún no tienes cámaras'), findsOneWidget);
  });
}
