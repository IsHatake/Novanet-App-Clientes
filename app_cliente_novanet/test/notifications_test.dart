import 'dart:async';
import 'dart:convert';
import 'package:app_cliente_novanet/home/notifications.dart';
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
  late List<String> deleted;
  late bool error, empty, deleteError;
  Completer<void>? waiting;
  const first =
      'Recibimos tu comprobante de depósito. Puedes consultar el registro en tu historial de pagos.';
  const second =
      'Tu solicitud de productos fue registrada. Consulta el detalle desde Mis solicitudes.';
  Map<String, dynamic> notice(int id, String text, String time) => {
        'fiIDNotificacion': id,
        'fcNotificacion': text,
        'fdFechaEnvio': '2026-12-$time',
        'fbVisibilidad': id != 5
      };
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(
        {'fiIDCliente': '42', 'fiIDCuentaFamiliar': '90', 'fiIDUnico': '17'});
    colors = ColorNotifire();
    deleted = [];
    error = empty = deleteError = false;
    waiting = null;
  });

  Future<void> open(WidgetTester tester,
      {double width = 390, double scale = 1}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = MockClient((request) async {
      if (request.url.path.endsWith('Notificaciones_By_Cliente_Eliminar')) {
        deleted.add(request.url.queryParameters['piIDNotificacion']!);
        return http.Response(
            jsonEncode({
              'success': !deleteError,
              'data': {'codeStatus': 1}
            }),
            200);
      }
      expect(request.url.queryParameters['fiIDEquifax'], '42');
      await waiting?.future;
      if (error) return http.Response('', 503);
      return http.Response.bytes(
          utf8.encode(jsonEncode({
            'success': true,
            'data': empty
                ? []
                : [
                    notice(
                        3,
                        'Recuerda que puedes consultar tu factura desde la sección de pagos.',
                        '15T15:40:00'),
                    notice(2, second, '16T08:15:00'),
                    notice(1, first, '16T10:30:00'),
                    notice(
                        4,
                        'Ya puedes administrar los usuarios de tu cuenta familiar desde tu perfil.',
                        '15T09:05:00'),
                    notice(5, 'Oculto', '16T10:40:00')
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
            home: Notificationindex('Notificaciones', client: client))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('Agrupa por día, ordena, filtra y elimina desde el detalle',
      (tester) async {
    await open(tester);
    expect(find.text('4 notificaciones'), findsOneWidget);
    expect(find.text('Oculto'), findsNothing);
    expect(find.text('16 DIC 2026'), findsOneWidget);
    expect(tester.getTopLeft(find.text(first)).dy,
        lessThan(tester.getTopLeft(find.text(second)).dy));
    expect(find.text('3:40 p. m.'), findsOneWidget);
    await tester.tap(find.text(first));
    await tester.pumpAndSettle();
    expect(find.text('16/12/2026 · 10:30:00 a. m.'), findsOneWidget);
    colors.setIsDark = false;
    await tester.pumpAndSettle();
    expect(tester.widget<Dialog>(find.byType(Dialog)).backgroundColor,
        colors.surfaceColor);
    await tester.tap(find.text('Eliminar notificación'));
    await tester.pumpAndSettle();
    expect(deleted, ['1']);
    expect(find.text('3 notificaciones'), findsOneWidget);
    expect(find.text(first), findsNothing);
  });

  testWidgets('Deslizar revela la acción y un error conserva el mensaje',
      (tester) async {
    await open(tester);
    await tester.drag(find.text(first), const Offset(145, 0));
    await tester.pumpAndSettle();
    expect(deleted, isEmpty);
    deleteError = true;
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(deleted, ['1']);
    expect(find.text(first), findsOneWidget);
    expect(find.textContaining('No pudimos eliminar'), findsOneWidget);
    deleteError = false;
    await tester.tap(find.byTooltip('Eliminar notificación').first);
    await tester.pumpAndSettle();
    expect(find.text(first), findsNothing);
  });

  testWidgets(
      'Carga, error, reintento, bandeja vacía y actualización con texto grande',
      (tester) async {
    waiting = Completer<void>();
    colors.setIsDark = false;
    await open(tester, width: 320, scale: 1.6);
    expect(find.text('Cargando tus mensajes…'), findsOneWidget);
    error = true;
    waiting!.complete();
    await tester.pumpAndSettle();
    expect(find.text('No pudimos cargar tus avisos'), findsOneWidget);
    error = false;
    empty = true;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Sin notificaciones por ahora'), findsOneWidget);
    empty = false;
    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(first));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Cerrar'));
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(deleted, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
