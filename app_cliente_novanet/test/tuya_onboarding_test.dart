import 'dart:async';
import 'dart:convert';
import 'package:app_cliente_novanet/service/tuya_onboarding.dart';
import 'package:app_cliente_novanet/service/tuya_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('novanet/tuya');
  final native = <MethodCall>[];
  final requests = <http.Request>[];
  var completeVerified = true, rejectPrepare = false, requireProof = false;
  var uid = 'customer';
  Completer<void>? prepareDelay;
  setUp(() async {
    native.clear();
    requests.clear();
    completeVerified = true;
    rejectPrepare = false;
    requireProof = false;
    uid = 'customer';
    prepareDelay = null;
    SharedPreferences.setMockInitialValues({
      'UsuarioCache': 'customer@example.com',
      'ContraseniaCache': 'novanet-test-password',
      'novanetPrimaryLogin': true
    });
    TuyaService.onboarding = TuyaOnboarding(MockClient((request) async {
      requests.add(request);
      expect(request.url.scheme, 'https');
      expect(request.url.host, 'api.novanetgroup.com');
      if (request.url.path.endsWith('/Session')) {
        expect(jsonDecode(request.body)['password'], 'novanet-test-password');
        return http.Response(
            jsonEncode({'accessToken': 'signed-session'}), 200);
      }
      expect(request.headers['Authorization'], 'Bearer signed-session');
      expect(request.body, isNot(contains('wifi-secret')));
      if (request.url.path.endsWith('/AccountChallenge')) {
        return http.Response(
            jsonEncode({
              'uid': 'customer',
              'challengeId': 'challenge-test',
              'maskedEmail': 'c***@example.com',
              'expiresIn': 300
            }),
            200);
      }
      if (request.url.path.endsWith('/AccountConfirm')) {
        expect(jsonDecode(request.body)['code'], '123456');
        return http.Response(
            jsonEncode({
              'uid': 'customer',
              'proof': 'email-verified-proof',
              'expiresIn': 1200
            }),
            200);
      }
      if (request.url.path.endsWith('/Prepare')) {
        if (requireProof &&
            jsonDecode(request.body)['accountProof'] !=
                'email-verified-proof') {
          return http.Response(
              jsonEncode({
                'code': 'ACCOUNT_LINK_REQUIRED',
                'message': 'Confirma tu correo'
              }),
              409);
        }

        if (prepareDelay != null) {
          await prepareDelay!.future;
        }
        if (rejectPrepare) {
          return http.Response(
              jsonEncode({
                'code': 'DELEGATION_NOT_VERIFIED',
                'message': 'Acceso no confirmado'
              }),
              409);
        }
        return http.Response(
            jsonEncode({
              'uid': 'customer',
              'homeId': 200,
              'assembledToken': 'WE-corporate-temporary',
              'ticket': 'signed-pair-ticket',
              'expiresIn': 300,
              'sharedAccess': true
            }),
            200);
      }
      expect(jsonDecode(request.body)['ticket'], 'signed-pair-ticket');
      return http.Response(
          jsonEncode({
            'verified': completeVerified,
            'deviceId': 'device',
            'homeId': 200,
            'sharedAccess': true
          }),
          200);
    }));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      native.add(call);
      if (call.method == 'getCurrentUser') {
        return {'uid': uid, 'email': 'customer@example.com'};
      }
      if (call.method == 'startPairing') {
        return jsonEncode({'id': 'device', 'name': 'Camera'});
      }
      return 'null';
    });
    await TuyaService.cancelPairing();
    native.clear();
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  test(
      'pairing uses the server home and corporate token, never the selected personal home',
      () async {
    expect(await TuyaService.preparePairing(10, mode: 'camera'), 200);
    final preparation = native.singleWhere((c) => c.method == 'preparePairing');
    expect(preparation.arguments['homeId'], 200);
    expect(preparation.arguments['assembledToken'], 'WE-corporate-temporary');
    final device = await TuyaService.startPairing(
        homeId: 10, ssid: 'wifi', password: 'wifi-secret', mode: 'camera');
    expect(
        native
            .singleWhere((c) => c.method == 'startPairing')
            .arguments['homeId'],
        200);
    expect(device['corporateVerified'], true);
    expect(device['shared'], true);
    expect(
        requests.where((r) => r.url.path.endsWith('/Complete')), hasLength(1));
  });
  test(
      'separate account emails require a code and never send one in the background',
      () async {
    requireProof = true;
    await expectLater(
        TuyaService.preparePairing(10), throwsA(isA<PlatformException>()));
    expect(requests.where((r) => r.url.path.endsWith('/AccountChallenge')),
        isEmpty);
    expect(native.where((c) => c.method == 'preparePairing'), isEmpty);
    final challenge = await TuyaService.requestAccountVerification();
    await TuyaService.confirmAccountVerification(challenge, '123456');
    expect(await TuyaService.preparePairing(10), 200);
    expect(native.where((c) => c.method == 'preparePairing'), hasLength(1));
  });
  test('unverified delegation never falls back to personal SDK pairing',
      () async {
    rejectPrepare = true;
    await expectLater(
        TuyaService.preparePairing(10), throwsA(isA<PlatformException>()));
    expect(native.where((c) => c.method == 'preparePairing'), isEmpty);
    await expectLater(
        TuyaService.startPairing(
            homeId: 10, ssid: 'wifi', password: 'wifi-secret', mode: 'ap'),
        throwsA(isA<PlatformException>()));
    expect(native.where((c) => c.method == 'startPairing'), isEmpty);
  });
  test(
      'a native activation does not become verified until the server confirms it',
      () async {
    await TuyaService.preparePairing(10);
    completeVerified = false;
    await expectLater(
        TuyaService.startPairing(
            homeId: 10, ssid: 'wifi', password: 'wifi-secret', mode: 'ap'),
        throwsA(isA<PlatformException>()));
  });
  test('account changes invalidate a prepared corporate token', () async {
    await TuyaService.preparePairing(10);
    uid = 'another-customer';
    await expectLater(
        TuyaService.startPairing(
            homeId: 10, ssid: 'wifi', password: 'wifi-secret', mode: 'ap'),
        throwsA(isA<PlatformException>()));
    expect(native.where((c) => c.method == 'startPairing'), isEmpty);
  });
  test('cancel while the server prepares cannot revive a pairing operation',
      () async {
    prepareDelay = Completer<void>();
    final future = TuyaService.preparePairing(10);
    final expectation = expectLater(future, throwsA(isA<PlatformException>()));
    for (var i = 0;
        i < 10 && !requests.any((r) => r.url.path.endsWith('/Prepare'));
        i++) {
      await Future<void>.delayed(Duration.zero);
    }
    await TuyaService.cancelPairing();
    prepareDelay!.complete();
    await expectation;
    expect(native.where((c) => c.method == 'preparePairing'), isEmpty);
  });
  test(
      'BLE combo pairing requests an ez corporate token and forwards deviceUuid natively',
      () async {
    expect(await TuyaService.preparePairing(10, mode: 'combo'), 200);
    final prepareReq =
        requests.singleWhere((r) => r.url.path.endsWith('/Prepare'));
    expect(jsonDecode(prepareReq.body)['mode'], 'ez');
    final nativePrep =
        native.singleWhere((c) => c.method == 'preparePairing').arguments;
    expect(nativePrep['mode'], 'combo');
    final device = await TuyaService.startPairing(
      homeId: 10,
      ssid: 'wifi',
      password: 'wifi-secret',
      mode: 'combo',
      deviceUuid: 'ble-uuid-123',
    );
    final nativeStart =
        native.singleWhere((c) => c.method == 'startPairing').arguments;
    expect(nativeStart['mode'], 'combo');
    expect(nativeStart['deviceUuid'], 'ble-uuid-123');
    expect(nativeStart['homeId'], 200);
    expect(device['corporateVerified'], true);
    expect(device['shared'], true);
  });
}
