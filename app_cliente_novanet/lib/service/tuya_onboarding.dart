import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../api.dart';

/// Authenticated corporate onboarding. The technical account's password and
/// session never enter the phone. Provisioning tokens stay in memory only.
class TuyaOnboarding {
  TuyaOnboarding(this.client);
  final http.Client client;
  String? _session;
  String? _username;
  DateTime? _sessionUntil;
  String? _accountProof, _proofUid;
  DateTime? _proofUntil;

  Future<Map<String, dynamic>> _post(String action, Map<String, dynamic> body,
      {String? session}) async {
    final uri = Uri.parse('${apiUrl}Novalock/$action');
    if (uri.scheme != 'https' || uri.host != 'api.novanetgroup.com') {
      throw PlatformException(
          code: 'ONBOARDING_ENDPOINT',
          message:
              'El servicio de alta corporativa requiere la conexión segura de Novanet.');
    }
    final request = http.Request('POST', uri)
      ..followRedirects = false
      ..headers.addAll({
        'Content-Type': 'application/json',
        if (session != null) 'Authorization': 'Bearer $session'
      })
      ..body = jsonEncode(body);
    final response = await http.Response.fromStream(
        await client.send(request).timeout(const Duration(seconds: 90)));
    Map<String, dynamic> data;
    try {
      data = Map<String, dynamic>.from(jsonDecode(response.body) as Map);
    } catch (_) {
      throw PlatformException(
          code: 'ONBOARDING_UNAVAILABLE',
          message:
              'No se pudo verificar el alta corporativa. Inténtalo de nuevo.');
    }
    if (response.statusCode != 200) {
      if (response.statusCode == 401) clear();
      throw PlatformException(
          code: data['code'] as String? ?? 'ONBOARDING_UNAVAILABLE',
          message: data['message'] as String? ??
              'No se pudo verificar el alta corporativa. Inténtalo de nuevo.');
    }
    return data;
  }

  Future<String> _authenticate() async {
    final prefs = await SharedPreferences.getInstance();
    final username = prefs.getString('UsuarioCache')?.trim() ?? '';
    if (_username == username &&
        _session != null &&
        _sessionUntil?.isAfter(DateTime.now()) == true) {
      return _session!;
    }
    clear();
    final password = prefs.getString('ContraseniaCache') ?? '';
    if (username.isEmpty || password.isEmpty) {
      throw PlatformException(
          code: 'NOVANET_SESSION_REQUIRED',
          message:
              'Inicia sesión de nuevo en Novanet antes de agregar dispositivos.');
    }
    // Uses the existing Novanet login cache; never saves a new copy of either
    // password, and never transmits Wi-Fi or Tuya passwords to this service.
    final data = await _post('Session', {
      'username': username,
      'password': password,
      'principal': prefs.getBool('novanetPrimaryLogin') ?? true
    });
    final token = data['accessToken'];
    if (token is! String || token.isEmpty) {
      throw PlatformException(
          code: 'NOVANET_SESSION_REQUIRED',
          message: 'No se pudo verificar tu sesión de Novanet.');
    }
    _username = username;
    _session = token;
    _sessionUntil = DateTime.now().add(const Duration(minutes: 18));
    return token;
  }

  Future<Map<String, dynamic>> prepare(String uid, String mode) async {
    final session = await _authenticate();
    final result = await _post(
        'Prepare',
        {
          'uid': uid,
          'mode': mode,
          if (_proofUid == uid && _proofUntil?.isAfter(DateTime.now()) == true)
            'accountProof': _accountProof
        },
        session: session);
    if (result['uid'] != uid ||
        result['sharedAccess'] != true ||
        result['homeId'] is! num ||
        (result['homeId'] as num) <= 0 ||
        result['ticket'] is! String ||
        (result['ticket'] as String).isEmpty ||
        result['assembledToken'] is! String ||
        (result['assembledToken'] as String).isEmpty ||
        result['expiresIn'] is! num ||
        (result['expiresIn'] as num) <= 120) {
      throw PlatformException(
          code: 'CORPORATE_PAIRING_NOT_VERIFIED',
          message:
              'No se pudo verificar la preparación del alta a nombre de Novanet.');
    }
    return result;
  }

  Future<Map<String, dynamic>> complete(String ticket, String deviceId) async {
    final result = await _post(
        'Complete', {'ticket': ticket, 'deviceId': deviceId},
        session: await _authenticate());
    if (result['verified'] != true ||
        result['sharedAccess'] != true ||
        result['deviceId'] != deviceId ||
        result['homeId'] is! num) {
      throw PlatformException(
          code: 'CORPORATE_PAIRING_NOT_VERIFIED',
          message:
              'Tuya todavía no confirmó la propiedad y el acceso compartido.');
    }
    return result;
  }

  Future<Map<String, dynamic>> beginAccountVerification(String uid) async {
    final result = await _post('AccountChallenge', {'uid': uid},
        session: await _authenticate());
    if (result['uid'] != uid ||
        result['challengeId'] is! String ||
        result['maskedEmail'] is! String) {
      throw PlatformException(
          code: 'ACCOUNT_VERIFICATION_FAILED',
          message: 'No se pudo preparar la verificación del correo.');
    }
    return result;
  }

  Future<void> confirmAccountVerification(
      String uid, String challengeId, String code) async {
    final result = await _post(
        'AccountConfirm', {'challengeId': challengeId, 'code': code},
        session: await _authenticate());
    if (result['uid'] != uid ||
        result['proof'] is! String ||
        (result['proof'] as String).isEmpty) {
      throw PlatformException(
          code: 'ACCOUNT_VERIFICATION_FAILED',
          message: 'No se pudo confirmar la cuenta personal.');
    }
    _accountProof = result['proof'] as String;
    _proofUid = uid;
    _proofUntil = DateTime.now().add(const Duration(minutes: 18));
  }

  void clear() {
    _session = null;
    _username = null;
    _sessionUntil = null;
    _accountProof = null;
    _proofUid = null;
    _proofUntil = null;
  }
}
