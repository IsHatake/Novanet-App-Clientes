import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../api.dart';

const chatAndroid = MethodChannel('novanet/chat');
String _host = const String.fromEnvironment('CHAT_LOCAL');
String _cert = const String.fromEnvironment('CHAT_CERT');
const _port = 5443;
bool get chatLocal => kDebugMode && _host.isNotEmpty && _cert.isNotEmpty;
String _activeHost = _host;

Uri get chatBase => chatLocal
    ? Uri(scheme: 'https', host: _activeHost, port: _port)
    : Uri.parse(apiUrl);

Future<void> configurarChatLocal() async {
  if (kDebugMode && Platform.isAndroid && _host.isEmpty) {
    final raw = await chatAndroid.invokeMethod<String>('local');
    if (raw != null) {
      final config = jsonDecode(raw) as Map<String, dynamic>;
      _host = config['host'];
      _cert = config['cert'];
    }
  }
  if (!chatLocal) return;
  _activeHost = _host;
  try {
    final socket =
        await Socket.connect(_host, _port, timeout: const Duration(seconds: 2));
    socket.destroy();
  } on SocketException {
    // adb reverse tcp:5443 tcp:5443 si la red bloquea conexiones entre equipos.
    _activeHost = '127.0.0.1';
  }
  HttpOverrides.global = _ChatLocalOverrides();
}

class _ChatLocalOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.badCertificateCallback = (cert, host, port) =>
        host == _activeHost && port == _port && base64Encode(cert.der) == _cert;
    return client;
  }
}
