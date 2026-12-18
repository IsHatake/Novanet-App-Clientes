import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'tuya_onboarding.dart';

/// Base Android bridge. Initialization does not validate credentials with Tuya
/// Cloud. Email authentication uses a separate Tuya app account.
class TuyaService {
  static const MethodChannel _channel = MethodChannel('novanet/tuya');
  static const EventChannel _deviceEvents =
      EventChannel('novanet/tuya_devices');
  static Stream<Map<String, dynamic>>? _events;
  @visibleForTesting
  static TuyaOnboarding onboarding = TuyaOnboarding(http.Client());
  static Map<String, dynamic>? _corporatePreparation;
  static DateTime? _corporateUntil;
  static int _corporateGeneration = 0;

  static Stream<Map<String, dynamic>> get deviceEvents =>
      _events ??= _deviceEvents.receiveBroadcastStream().map((event) =>
          Map<String, dynamic>.from(jsonDecode(event as String) as Map));

  static Future<dynamic> _deviceCall(String method,
      [Map<String, dynamic>? arguments]) async {
    _requireAndroid();
    final value = await _channel.invokeMethod<String>(method, arguments);
    return value == null ? null : jsonDecode(value);
  }

  static Future<List<Map<String, dynamic>>> listHomes() async =>
      (await _deviceCall('listHomes') as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

  static Future<Map<String, dynamic>> createHome(String name) async =>
      Map<String, dynamic>.from(
          await _deviceCall('createHome', {'name': name}) as Map);

  static Future<List<Map<String, dynamic>>> listDevices(int homeId) async =>
      (await _deviceCall('listDevices', {'homeId': homeId}) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

  static Future<Map<String, dynamic>> deviceDetail(String id) async =>
      Map<String, dynamic>.from(
          await _deviceCall('deviceDetail', {'deviceId': id}) as Map);

  static Future<Set<String>> devicePolicy(String id) async {
    final policy = await _channel
        .invokeMapMethod<String, dynamic>('devicePolicy', {'deviceId': id});
    if (policy == null || policy['blocked'] is! List) {
      throw PlatformException(
          code: 'ACCESS_NOT_VERIFIED',
          message: 'No se pudo verificar el acceso al dispositivo.');
    }
    return (policy['blocked'] as List).map((e) => '$e').toSet();
  }

  static Future<List<Map<String, dynamic>>> featureList(
          String method, Map<String, dynamic> arguments) async =>
      (await _deviceCall(method, arguments) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

  static Future<void> featureAction(
      String method, Map<String, dynamic> arguments) async {
    await _deviceCall(method, arguments);
  }

  static Future<List<String>> sceneOptions(String id, bool condition) async =>
      (await _deviceCall(
              'sceneOptions', {'deviceId': id, 'condition': condition}) as List)
          .map((e) => '$e')
          .toList();

  static Future<void> setDeviceValue(
      String deviceId, String pointId, dynamic value) async {
    await _deviceCall('setDeviceValue',
        {'deviceId': deviceId, 'pointId': pointId, 'value': value});
  }

  static Future<bool> mediaLibraryPermission() async =>
      await _channel.invokeMethod<bool>('mediaLibraryPermission') == true;

  static Future<Uint8List?> securityAlertImage(String deviceId, String alertId,
          {int index = 0, bool thumbnail = true}) =>
      _channel.invokeMethod<Uint8List>('securityAlertImage', {
        'deviceId': deviceId,
        'alertId': alertId,
        'index': index,
        'thumbnail': thumbnail,
      });

  static Future<Uint8List?> mediaLibraryImage(String uri,
          {bool thumbnail = true}) =>
      _channel.invokeMethod<Uint8List>(
          'mediaLibraryImage', {'uri': uri, 'thumbnail': thumbnail});

  static Future<void> openSavedVideo(String uri) =>
      _channel.invokeMethod<void>('mediaLibraryOpenVideo', {'uri': uri});

  static Future<void> renameDevice(String deviceId, String name) async {
    await _deviceCall('renameDevice', {'deviceId': deviceId, 'name': name});
  }

  static Future<void> removeDevice(String deviceId) async {
    await _deviceCall('removeDevice', {'deviceId': deviceId});
  }

  static Future<void> moveCamera(String deviceId, String direction) async {
    await _deviceCall(
        'moveCamera', {'deviceId': deviceId, 'direction': direction});
  }

  static Future<void> stopCameraMovement() async {
    await _deviceCall('stopCameraMovement');
  }

  static Future<int> preparePairing(int homeId, {String mode = 'ap'}) async {
    final generation = ++_corporateGeneration;
    _corporatePreparation = null;
    _corporateUntil = null;
    final user = await getCurrentUser();
    final uid = user?['uid'];
    if (uid == null || uid.isEmpty) {
      throw PlatformException(
          code: 'TUYA_SESSION_REQUIRED',
          message: 'Inicia sesión en Hogar inteligente.');
    }
    // Corporate backend accepts ez/ap/camera; BLE+Wi-Fi combo uses the same
    // Tuya pairing token issued for ez.
    final serverMode = mode == 'combo' ? 'ez' : mode;
    final prepared = await onboarding.prepare(uid, serverMode);
    if (generation != _corporateGeneration) {
      throw PlatformException(
          code: 'PAIRING_CANCELLED', message: 'Preparación cancelada.');
    }
    // Account changes during the server request invalidate this preparation.
    if ((await getCurrentUser())?['uid'] != uid) {
      throw PlatformException(
          code: 'ACCOUNT_CHANGED',
          message: 'La cuenta cambió. Prepara de nuevo la conexión.');
    }
    if (generation != _corporateGeneration) {
      throw PlatformException(
          code: 'PAIRING_CANCELLED', message: 'Preparación cancelada.');
    }
    await _deviceCall('preparePairing', {...prepared, 'mode': mode});
    if (generation != _corporateGeneration) {
      throw PlatformException(
          code: 'PAIRING_CANCELLED', message: 'Preparación cancelada.');
    }
    _corporatePreparation = {...prepared, 'mode': mode};
    _corporateUntil = DateTime.now()
        .add(Duration(seconds: (prepared['expiresIn'] as num).toInt() - 10));
    return (prepared['homeId'] as num).toInt();
  }

  static Future<Map<String, dynamic>> requestAccountVerification() async {
    final uid = (await getCurrentUser())?['uid'];
    if (uid == null || uid.isEmpty) {
      throw PlatformException(
          code: 'TUYA_SESSION_REQUIRED',
          message: 'Inicia sesión en Hogar inteligente.');
    }
    final challenge = await onboarding.beginAccountVerification(uid);
    if ((await getCurrentUser())?['uid'] != uid) {
      throw PlatformException(
          code: 'ACCOUNT_CHANGED',
          message: 'La cuenta cambió. Vuelve a verificarla.');
    }
    return challenge;
  }

  static Future<void> confirmAccountVerification(
      Map<String, dynamic> challenge, String code) async {
    final uid = (await getCurrentUser())?['uid'];
    if (uid == null || uid != challenge['uid']) {
      throw PlatformException(
          code: 'ACCOUNT_CHANGED',
          message: 'La cuenta cambió. Vuelve a verificarla.');
    }
    await onboarding.confirmAccountVerification(
        uid, challenge['challengeId'] as String, code);
  }

  static Future<void> openWifiSettings() async {
    await _deviceCall('openWifiSettings');
  }

  static Future<Map<String, dynamic>> scanWifiNetworks() async =>
      Map<String, dynamic>.from(await _deviceCall('scanWifiNetworks') as Map);

  static Future<Map<String, dynamic>> startLocalDiscovery(
      {int timeoutMs = 60000}) async {
    final result = await _deviceCall('startLocalDiscovery', {
      'timeoutMs': timeoutMs,
    });
    return result is Map
        ? Map<String, dynamic>.from(result)
        : <String, dynamic>{'started': false};
  }

  static Future<void> stopLocalDiscovery() async {
    await _deviceCall('stopLocalDiscovery');
  }

  static Future<void> cancelPairing() async {
    _corporateGeneration++;
    _corporatePreparation = null;
    _corporateUntil = null;
    await _deviceCall('cancelPairing');
  }

  static Future<Map<String, dynamic>> startPairing(
      {required int homeId,
      required String ssid,
      required String password,
      required String mode,
      String? deviceUuid}) async {
    final prepared = _corporatePreparation;
    if (prepared == null ||
        prepared['mode'] != mode ||
        _corporateUntil
                ?.isAfter(DateTime.now().add(const Duration(seconds: 130))) !=
            true ||
        (await getCurrentUser())?['uid'] != prepared['uid']) {
      throw PlatformException(
          code: 'CORPORATE_PAIRING_REQUIRED',
          message: 'Prepara de nuevo el alta a nombre de Novanet.');
    }
    try {
      final device =
          Map<String, dynamic>.from(await _deviceCall('startPairing', {
        'homeId': prepared['homeId'],
        'ssid': ssid,
        'password': password,
        'mode': mode,
        if (deviceUuid != null && deviceUuid.isNotEmpty)
          'deviceUuid': deviceUuid,
      }) as Map);
      final verified = await onboarding.complete(
          prepared['ticket'] as String, device['id'] as String);
      return {
        ...device,
        'homeId': verified['homeId'],
        'shared': true,
        'corporateVerified': true
      };
    } finally {
      _corporatePreparation = null;
      _corporateUntil = null;
    }
  }

  static void _requireAndroid() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError('La integración Tuya está disponible en Android.');
    }
  }

  /// Whether local keys exist and whether native initialization has run.
  static Future<Map<String, bool>> getStatus() async {
    _requireAndroid();
    final status = await _channel.invokeMapMethod<String, bool>('getStatus');
    return status ?? <String, bool>{'configured': false, 'initialized': false};
  }

  /// Checks the native SDK setup. Android initializes its context in Application
  /// before Activity lifecycle callbacks; account actions remain explicit.
  static Future<void> initialize() async {
    _requireAndroid();
    await _channel.invokeMethod<void>('initialize');
  }

  static Future<Map<String, String>?> getCurrentUser() async {
    _requireAndroid();
    return _channel.invokeMapMethod<String, String>('getCurrentUser');
  }

  static Future<void> sendEmailCode({
    required String countryCode,
    required String email,
    bool resetPassword = false,
  }) async {
    _requireAndroid();
    await _channel.invokeMethod<void>('sendEmailCode', {
      'countryCode': countryCode,
      'email': email,
      'purpose': resetPassword ? 3 : 1,
    });
  }

  static Future<void> loginEmail({
    required String countryCode,
    required String email,
    required String password,
  }) async {
    _requireAndroid();
    await _channel.invokeMethod<Object?>('loginEmail', {
      'countryCode': countryCode,
      'email': email,
      'password': password,
    });
  }

  static Future<void> registerEmail({
    required String countryCode,
    required String email,
    required String password,
    required String code,
  }) async {
    _requireAndroid();
    await _channel.invokeMethod<Object?>('registerEmail', {
      'countryCode': countryCode,
      'email': email,
      'password': password,
      'code': code,
    });
  }

  static Future<void> resetEmailPassword({
    required String countryCode,
    required String email,
    required String password,
    required String code,
  }) async {
    _requireAndroid();
    await _channel.invokeMethod<void>('resetEmailPassword', {
      'countryCode': countryCode,
      'email': email,
      'password': password,
      'code': code,
    });
  }

  static Future<void> logout() async {
    _requireAndroid();
    _corporateGeneration++;
    _corporatePreparation = null;
    _corporateUntil = null;
    onboarding.clear();
    await _channel.invokeMethod<void>('logout');
  }
}
