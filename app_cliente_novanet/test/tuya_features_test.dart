import 'dart:convert';
import 'package:app_cliente_novanet/screens/tuya_features_screen.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('novanet/tuya');
  const events = MethodChannel('novanet/tuya_devices');
  final calls = <MethodCall>[];
  final device = <String, dynamic>{'id': 'plug', 'name': 'Enchufe sala'};
  var versions = <Map<String, dynamic>>[];
  var photoAlerts = false;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    calls.clear();
    versions = [];
    photoAlerts = false;
    messenger.setMockMethodCallHandler(events, (_) async => null);
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'listScenes':
          return jsonEncode([]);
        case 'listTimers':
          return jsonEncode([]);
        case 'firmwareInfo':
          return jsonEncode(versions);
        case 'securityAlerts':
          return jsonEncode(List.generate(
              photoAlerts ? 30 : 1,
              (i) => {
                    'id': 'a$i',
                    'time': 1796144400,
                    'code': 'ipc_motion',
                    'imageCount': photoAlerts ? 1 : 0,
                  }));
        case 'securityAlertImage':
          return base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=');
        case 'sceneOptions':
          return jsonEncode(['7']);
        case 'deviceDetail':
          return jsonEncode({
            ...device,
            'values': {'7': true},
            'points': [
              {
                'id': '7',
                'code': 'switch_1',
                'mode': 'rw',
                'property': {'type': 'bool'}
              },
              {
                'id': '9',
                'code': 'ptz_control',
                'mode': 'rw',
                'property': {
                  'type': 'enum',
                  'range': ['0', '2']
                }
              },
              {
                'id': '10',
                'code': 'device_restart',
                'mode': 'rw',
                'property': {'type': 'bool'}
              },
            ]
          });
        default:
          return 'null';
      }
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(events, null);
  });
  Future<void> open(WidgetTester tester, Widget page) async {
    await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => ColorNotifire()..setIsDark = false,
        child: MaterialApp(home: page)));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester) async {
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tap(tester, 'Enchufe sala');
    await tester.tap(find.byWidgetPredicate((w) =>
        w is DropdownButtonFormField && w.decoration.labelText == 'Función'));
    await tester.pumpAndSettle();
    expect(find.text('ptz control'), findsNothing);
    expect(find.text('device restart'), findsNothing);
    await tap(tester, 'Interruptor 1');
    await tester.tap(find.byWidgetPredicate((w) =>
        w is DropdownButtonFormField && w.decoration.labelText == 'Cambiar a'));
    await tester.pumpAndSettle();
    await tap(tester, 'Desactivado');
    await tap(tester, 'Usar selección');
  }

  testWidgets(
      'Security photos load near the viewport rather than all thirty at once',
      (tester) async {
    photoAlerts = true;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await open(tester, TuyaSecurityScreen(device: device));
    final initial = calls.where((c) => c.method == 'securityAlertImage').length;
    expect(initial, greaterThan(0));
    expect(initial, lessThan(10));
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    final next = calls.where((c) => c.method == 'securityAlertImage').length;
    expect(next, greaterThan(initial));
    expect(next, lessThan(30));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Firmware never starts from a query and requires confirmation',
      (tester) async {
    versions = [
      {'current': '1.0', 'version': '1.1', 'available': true, 'status': 1}
    ];
    await open(tester, TuyaFirmwareScreen(device: device));
    expect(calls.where((c) => c.method == 'updateFirmware'), isEmpty);
    await tester
        .ensureVisible(find.byWidgetPredicate((w) => w is ElevatedButton));
    await tester.tap(find.byWidgetPredicate((w) => w is ElevatedButton));
    await tester.pumpAndSettle();
    expect(find.text('Actualizar dispositivo'), findsOneWidget);
    await tap(tester, 'Cancelar');
    expect(calls.where((c) => c.method == 'updateFirmware'), isEmpty);
    await tester
        .ensureVisible(find.byWidgetPredicate((w) => w is ElevatedButton));
    await tester.tap(find.byWidgetPredicate((w) => w is ElevatedButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Actualizar ahora'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(calls.singleWhere((c) => c.method == 'updateFirmware').arguments,
        {'deviceId': 'plug', 'confirmed': true});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Security history queries one local day and translates events',
      (tester) async {
    await open(tester, TuyaSecurityScreen(device: device));
    final args =
        calls.singleWhere((c) => c.method == 'securityAlerts').arguments as Map;
    final start =
        DateTime.fromMillisecondsSinceEpoch((args['start'] as int) * 1000);
    expect(start.hour, 0);
    expect(args['end'] - args['start'], 86399);
    await tester.scrollUntilVisible(find.text('Movimiento detectado'), 200);
    expect(find.text('Movimiento detectado'), findsOneWidget);
    expect(calls.where((c) => c.method == 'setDeviceValue'), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Scenes save selected DP values only after explicit save',
      (tester) async {
    await open(tester, TuyaRoutinesScreen(homeId: 10, devices: [device]));
    await tap(tester, 'Crear rutina');
    await tester.enterText(find.byType(TextField), 'Apagar sala');
    await tap(tester, 'Agregar acción');
    await choose(tester);
    expect(calls.where((c) => c.method == 'createScene'), isEmpty);
    await tap(tester, 'Guardar rutina');
    final args = calls.singleWhere((c) => c.method == 'createScene').arguments;
    expect(args['homeId'], 10);
    expect(args['condition'], isNull);
    expect(args['actions'][0]['pointId'], '7');
    expect(args['actions'][0]['value'], false);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Schedules serialize Sunday-first days and do not execute the DP now',
      (tester) async {
    await open(tester, TuyaSchedulesScreen(device: device));
    await tap(tester, 'Agregar horario');
    await tester.enterText(find.byType(TextField), 'Noche');
    await tap(tester, 'Lun');
    await tap(tester, 'Vie');
    await tap(tester, 'Elegir acción del horario');
    await choose(tester);
    await tap(tester, 'Guardar horario');
    final args = calls.singleWhere((c) => c.method == 'saveTimer').arguments;
    expect(args['loops'], '0100010');
    expect(args['time'], '20:00');
    expect(args['pointId'], '7');
    expect(args['value'], false);
    expect(calls.where((c) => c.method == 'setDeviceValue'), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });
}
