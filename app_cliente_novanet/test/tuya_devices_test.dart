import 'dart:async';
import 'dart:convert';
import 'package:app_cliente_novanet/service/tuya_onboarding.dart';
import 'package:app_cliente_novanet/service/tuya_service.dart';
import 'package:http/testing.dart';
import 'package:app_cliente_novanet/models/tuya_point.dart';
import 'package:app_cliente_novanet/screens/tuya_devices_screen.dart';
import 'package:app_cliente_novanet/screens/tuya_pairing_screen.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Onboarding extends TuyaOnboarding {
  _Onboarding()
      : super(MockClient((_) async => throw StateError('Unexpected HTTP')));
  bool requireProof = false, confirmed = false;
  int sentCodes = 0;
  @override
  Future<Map<String, dynamic>> beginAccountVerification(String uid) async {
    sentCodes++;
    return {
      'uid': uid,
      'challengeId': 'challenge',
      'maskedEmail': 'c***@example.com'
    };
  }

  @override
  Future<void> confirmAccountVerification(
      String uid, String challengeId, String code) async {
    if (code != '123456') {
      throw PlatformException(
          code: 'INVALID_VERIFICATION_CODE', message: 'Código incorrecto');
    }
    confirmed = true;
  }

  @override
  Future<Map<String, dynamic>> prepare(String uid, String mode) async {
    if (requireProof && !confirmed) {
      throw PlatformException(
          code: 'ACCOUNT_LINK_REQUIRED', message: 'Confirma tu correo');
    }
    return {
      'uid': uid,
      'homeId': 20,
      'ticket': 'server-ticket',
      'assembledToken': 'WE-test-token',
      'expiresIn': 300,
      'sharedAccess': true,
    };
  }

  @override
  Future<Map<String, dynamic>> complete(String ticket, String deviceId) async =>
      {
        'verified': true,
        'deviceId': deviceId,
        'homeId': 20,
        'sharedAccess': true,
      };
}

void main() {
  const channel = MethodChannel('novanet/tuya');
  const events = MethodChannel('novanet/tuya_devices');
  const permissions = MethodChannel('flutter.baseflow.com/permissions/methods');
  final calls = <MethodCall>[];
  Completer<String>? pairing;
  var policy = <String>[];
  var policyUnavailable = false;
  Map<String, dynamic>? detailOverride;
  var noHomes = false;
  var wifiPermission = true;
  final camera = {
    'id': 'camera',
    'name': 'Cámara entrada',
    'category': 'sp',
    'online': true
  };
  final plug = {
    'id': 'plug',
    'name': 'Enchufe sala',
    'category': 'cz',
    'online': true
  };
  final detail = {
    'id': 'plug',
    'name': 'Enchufe sala',
    'online': true,
    'values': {'7': false, '18': 235},
    'points': [
      {
        'id': '7',
        'code': 'switch_1',
        'mode': 'rw',
        'property': {'type': 'bool'}
      },
      {
        'id': '18',
        'code': 'temp_current',
        'mode': 'ro',
        'property': {
          'type': 'value',
          'scale': 1,
          'unit': '°C',
          'min': 0,
          'max': 1000,
          'step': 1
        }
      },
    ],
  };
  setUp(() {
    TuyaService.onboarding = _Onboarding();
    calls.clear();
    pairing = null;
    policy = [];
    policyUnavailable = false;
    detailOverride = null;
    noHomes = false;
    wifiPermission = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissions, (call) async {
      if (call.method == 'checkPermissionStatus') {
        return 0;
      }
      if (call.method == 'requestPermissions') {
        return {
          for (final id in call.arguments as List) id: wifiPermission ? 1 : 0
        };
      }
      return null;
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(events, (_) async => null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'startLocalDiscovery':
          return jsonEncode({'started': true});
        case 'stopLocalDiscovery':
          return 'null';
        case 'scanWifiNetworks':
          return jsonEncode({
            'cached': false,
            'networks': [
              {'ssid': 'Test Network', 'connected': true, 'secured': true},
              {'ssid': 'Otra red', 'connected': false, 'secured': true},
              {'ssid': 'SmartLife-4A2F', 'connected': false, 'secured': false}
            ]
          });
        case 'getCurrentUser':
          return {'uid': 'customer-test', 'email': 'customer@example.com'};
        case 'listHomes':
          return jsonEncode(noHomes
              ? []
              : [
                  {'id': 10, 'name': 'Mi casa'}
                ]);
        case 'listDevices':
          return jsonEncode([camera, plug]);
        case 'devicePolicy':
          if (policyUnavailable) {
            throw PlatformException(code: 'ACCESS_NOT_VERIFIED');
          }
          return {'blocked': policy, 'version': 0};
        case 'deviceDetail':
          return jsonEncode(detailOverride ?? detail);
        case 'startPairing':
          pairing = Completer<String>();
          return pairing!.future;
        case 'cancelPairing':
          if (pairing?.isCompleted == false) {
            pairing!
                .completeError(PlatformException(code: 'PAIRING_CANCELLED'));
          }
          return 'null';
        default:
          return 'null';
      }
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissions, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(events, null);
  });
  Future<void> open(WidgetTester tester, Widget page) async {
    await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => ColorNotifire()..setIsDark = false,
        child: MaterialApp(home: page)));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> chooseWifi(WidgetTester tester, String ssid) async {
    await tester.ensureVisible(find.byTooltip('Buscar redes Wi-Fi'));
    await tester.tap(find.byTooltip('Buscar redes Wi-Fi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(ListTile, ssid));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Administrative suspension disables customer controls and cannot be cleared by the UI',
      (tester) async {
    policy = ['all'];
    await open(tester, const TuyaDeviceScreen(deviceId: 'plug'));
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.textContaining('Novanet ha restringido'), findsOneWidget);
    expect(calls.where((c) => c.method == 'setDeviceValue'), isEmpty);
    policy = []; // Simulate an administrator's server-side reactivation.
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNotNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('An unavailable policy does not enable controls', (tester) async {
    policyUnavailable = true;
    await open(tester, const TuyaDeviceScreen(deviceId: 'plug'));
    expect(find.byType(SwitchListTile), findsNothing);
    expect(
        find.textContaining('No se pudo verificar el acceso.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
      'A shared recipient cannot reset or unlink the owner device from Novanet',
      (tester) async {
    detailOverride = {
      ...detail,
      'shared': true,
      'points': [
        {
          'id': '40',
          'code': 'factory_reset',
          'name': '恢复出厂设置',
          'mode': 'rw',
          'property': {'type': 'bool'}
        },
      ],
    };
    await open(tester, const TuyaDeviceScreen(deviceId: 'plug'));
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.textContaining('Tienes acceso compartido'), findsOneWidget);
    final remove = find
        .ancestor(
            of: find.text('Quitar dispositivo'),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton))
        .first;
    expect(tester.widget<ButtonStyleButton>(remove).onPressed, isNull);
    expect(
        calls.where(
            (c) => c.method == 'removeDevice' || c.method == 'setDeviceValue'),
        isEmpty);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
      'A new account can start corporate onboarding without creating a personal home',
      (tester) async {
    noHomes = true;
    await open(
        tester,
        TuyaDevicesScreen(user: const {
          'uid': 'customer-test',
          'email': 'customer@example.com'
        }, onLogout: () async {}, onSessionExpired: () {}));
    await tap(tester, find.text('Agregar dispositivo'));
    expect(find.byType(TuyaPairingScreen), findsOneWidget);
    expect(calls.where((c) => c.method == 'createHome'), isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
  testWidgets('The home list loads its devices and name search filters them',
      (tester) async {
    await open(
        tester,
        TuyaDevicesScreen(
            user: const {'email': 'example@example.com'},
            onLogout: () async {},
            onSessionExpired: () {}));
    expect(
        calls.singleWhere((c) => c.method == 'listDevices').arguments['homeId'],
        10);
    expect(find.text('Cámara entrada'), findsOneWidget);
    expect(find.text('Enchufe sala'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'cámara');
    await tester.pumpAndSettle();
    expect(find.text('Cámara entrada'), findsOneWidget);
    expect(find.text('Enchufe sala'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Category filters use real devices and preserve the selected home',
      (tester) async {
    await open(
        tester,
        TuyaDevicesScreen(
            user: const {'email': 'example@example.com'},
            onLogout: () async {},
            onSessionExpired: () {}));
    expect(find.text('2 equipos · 2 en línea'), findsOneWidget);
    await tap(tester, find.widgetWithText(ChoiceChip, 'Cámaras'));
    expect(find.text('Cámara entrada'), findsOneWidget);
    expect(find.text('Enchufe sala'), findsNothing);
    await tap(tester, find.widgetWithText(ChoiceChip, 'Enchufes'));
    expect(find.text('Enchufe sala'), findsOneWidget);
    expect(find.text('Cámara entrada'), findsNothing);
    expect(calls.where((call) => call.method == 'listDevices'), hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Controls use the device schema ID and leave sensor readings read only',
      (tester) async {
    await open(tester, const TuyaDeviceScreen(deviceId: 'plug'));
    expect(find.byType(SwitchListTile), findsOneWidget);
    expect(find.text('23.5 °C'), findsOneWidget);
    await tap(tester, find.byType(Switch));
    expect(calls.singleWhere((c) => c.method == 'setDeviceValue').arguments,
        {'deviceId': 'plug', 'pointId': '7', 'value': true});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Camera settings hide vendor fields and show Spanish choices',
      (tester) async {
    detailOverride = {
      ...camera,
      'values': {'108': '0'},
      'points': [
        {
          'id': '108',
          'code': 'basic_nightvision',
          'name': '红外夜视',
          'mode': 'rw',
          'property': {
            'type': 'enum',
            'range': ['0', '1', '2']
          }
        },
        {
          'id': '231',
          'code': 'ipc_auto_lock_screen',
          'name': '自动锁屏',
          'mode': 'rw',
          'property': {
            'type': 'enum',
            'range': ['0', '30']
          }
        },
      ]
    };
    await open(tester, const TuyaDeviceScreen(deviceId: 'camera'));
    expect(find.text('Ver en vivo'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    await tap(tester, find.text('Ajustes de la cámara'));
    expect(find.text('Visión nocturna'), findsOneWidget);
    expect(find.text('红外夜视'), findsNothing);
    expect(find.text('自动锁屏'), findsNothing);
    await tap(tester, find.byType(DropdownButtonFormField<String>));
    await tap(tester, find.text('Encendida').last);
    expect(calls.singleWhere((c) => c.method == 'setDeviceValue').arguments,
        {'deviceId': 'camera', 'pointId': '108', 'value': '2'});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Removal requires confirmation before calling Tuya',
      (tester) async {
    await open(tester, const TuyaDeviceScreen(deviceId: 'plug'));
    await tap(tester, find.text('Quitar dispositivo'));
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(calls.where((c) => c.method == 'removeDevice'), isEmpty);
    await tap(tester, find.widgetWithText(TextButton, 'Cancelar'));
    expect(calls.where((c) => c.method == 'removeDevice'), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Local discovery surfaces nearby Tuya hotspots and pre-fills connected 2.4 GHz Wi-Fi',
      (tester) async {
    expect(isTuyaDeviceHotspot('SmartLife-4A2F'), isTrue);
    expect(isTuyaDeviceHotspot('SL-99AB'), isTrue);
    expect(isTuyaDeviceHotspot('MiCasaWifi'), isFalse);

    await open(tester, const TuyaPairingScreen(homeId: 10));
    expect(find.text('Buscar dispositivos cercanos'), findsOneWidget);
    await tester.ensureVisible(find.text('Buscar dispositivos cercanos'));
    await tester.pump();
    await tester.tap(find.text('Buscar dispositivos cercanos'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Detener búsqueda'), findsOneWidget);
    expect(calls.where((c) => c.method == 'startLocalDiscovery'), hasLength(1));
    expect(calls.where((c) => c.method == 'scanWifiNetworks'), hasLength(1));
    expect(find.text('Red local · SmartLife-4A2F'), findsOneWidget);

    await tester.ensureVisible(find.text('Agregar'));
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    final fields =
        tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();
    expect(fields[0].controller!.text, 'Test Network');
    expect(find.textContaining('SmartLife-4A2F'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets(
      'Wi-Fi selection clears the previous network password without preparing or pairing',
      (tester) async {
    await open(tester, const TuyaPairingScreen(homeId: 10));
    await tap(tester, find.text('Enchufes, luces y sensores Wi-Fi'));
    expect(calls.where((c) => c.method == 'scanWifiNetworks'), isEmpty);
    await chooseWifi(tester, 'Test Network');
    await tester.enterText(find.byType(TextFormField).at(1), 'old password');
    await chooseWifi(tester, 'Otra red');
    final fields =
        tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();
    expect(fields[0].controller!.text, 'Otra red');
    expect(tester.widgetList<TextField>(find.byType(TextField)).first.readOnly,
        true);
    expect(fields[1].controller!.text, isEmpty);
    expect(
        calls.where(
            (c) => c.method == 'preparePairing' || c.method == 'startPairing'),
        isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('Wi-Fi discovery does not run when location permission is denied',
      (tester) async {
    wifiPermission = false;
    await open(tester, const TuyaPairingScreen(homeId: 10));
    await tap(tester, find.text('Enchufes, luces y sensores Wi-Fi'));
    await tap(tester, find.byTooltip('Buscar redes Wi-Fi'));
    expect(calls.where((c) => c.method == 'scanWifiNetworks'), isEmpty);
    expect(find.textContaining('Permite la ubicación precisa'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets(
      'Email verification sends only on request and prepares after the code is confirmed',
      (tester) async {
    final backend = TuyaService.onboarding as _Onboarding;
    backend.requireProof = true;
    await open(tester, const TuyaPairingScreen(homeId: 10));
    await tap(tester, find.text('Cámara Wi-Fi'));
    await chooseWifi(tester, 'Test Network');
    await tester.enterText(find.byType(TextFormField).at(1), 'test password');
    await tap(tester, find.text('Siguiente'));
    expect(backend.sentCodes, 0);
    expect(calls.where((c) => c.method == 'preparePairing'), isEmpty);
    await tester.ensureVisible(find.text('Enviar código de verificación'));
    await tester.tap(find.text('Enviar código de verificación'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(backend.sentCodes, 1);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextField, 'Código de seis dígitos'), '123456');
    await tester.tap(find.widgetWithText(FilledButton, 'Verificar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(backend.confirmed, true);
    expect(calls.where((c) => c.method == 'preparePairing'), hasLength(1));
    expect(calls.where((c) => c.method == 'startPairing'), hasLength(1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
  testWidgets(
      'Camera QR pairing prepares and starts in one step, and can cancel cleanly',
      (tester) async {
    await open(tester, const TuyaPairingScreen(homeId: 10));
    await tap(tester, find.text('Cámara Wi-Fi'));
    await chooseWifi(tester, 'Test Network');
    await tester.enterText(find.byType(TextFormField).at(1), 'test password');
    await tester.ensureVisible(find.text('Siguiente'));
    await tester.tap(find.text('Siguiente'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls.where((c) => c.method == 'preparePairing'), hasLength(1));
    expect(calls.singleWhere((c) => c.method == 'startPairing').arguments, {
      'homeId': 20,
      'ssid': 'Test Network',
      'password': 'test password',
      'mode': 'camera'
    });
    await tester.ensureVisible(find.text('Cancelar búsqueda'));
    await tester.pump();
    await tester.tap(find.text('Cancelar búsqueda'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'cancelPairing'), hasLength(1));
    expect(find.text('Siguiente'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  test(
      'Numeric settings convert display units to raw values and validate steps',
      () {
    final point = TuyaPoint({
      'id': '9',
      'mode': 'rw',
      'property': {
        'type': 'value',
        'min': 0,
        'max': 1000,
        'step': 5,
        'scale': 1
      }
    });
    expect(point.parseDisplayValue('23,5'), 235);
    expect(() => point.parseDisplayValue('23.6'), throwsFormatException);
    expect(() => point.parseDisplayValue('101'), throwsFormatException);
    expect(() => point.parseDisplayValue('NaN'), throwsFormatException);
    expect(
        TuyaPoint({
          'id': '10',
          'mode': 'ro',
          'property': {'type': 'bool'}
        }).editable,
        isFalse);
  });
}
