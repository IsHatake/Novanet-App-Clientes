import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:app_cliente_novanet/api.dart';
import 'package:app_cliente_novanet/screens/chat_adjuntos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:signalr_netcore/signalr_client.dart';

void main() {
  final dir = Platform.environment['CHAT_TEST_DIR'];
  test('Flutter intercambia eventos y archivos con el hub de LocalDB',
      () async {
    final session = jsonDecode(await File('$dir/session.json').readAsString());
    final uri = Uri.parse(session['url']);
    expect(uri.host, '127.0.0.1');
    final previous = apiUrl;
    apiUrl = uri.toString();
    HubConnection socket() => HubConnectionBuilder()
        .withUrl(uri.resolve('/chat-soporte').toString())
        .build();
    final user = socket(), agent = socket();
    addTearDown(() async {
      apiUrl = previous;
      await user.stop();
      await agent.stop();
    });
    final writing = Completer<void>(), response = Completer<void>();
    final changed = Completer<void>(), received = Completer<void>();
    user.on('Escribiendo', (args) {
      if (args![0] == 0 && args[1] == true) response.complete();
    });
    agent.on('Escribiendo', (args) {
      if (args![0] == 11 && args[1] == true) writing.complete();
    });
    agent.on('Cambio', (args) {
      if (!changed.isCompleted && args![0] == 11) changed.complete();
    });
    user.on('Cambio', (args) {
      if (!received.isCompleted && args![0] == 0) received.complete();
    });
    await user.start();
    await agent.start();
    await user.invoke('Entrar', args: [session['client']]);
    await agent.invoke('Entrar', args: [session['agent']]);
    await user.send('Escribiendo', args: [0, true]);
    await agent.send('Escribiendo', args: [11, true]);
    await Future.wait([writing.future, response.future])
        .timeout(const Duration(seconds: 5));
    final image = File('$dir/camara.jpg.png');
    await image.writeAsBytes(base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII='));
    await enviarAdjunto(XFile(image.path), session['client']);
    await Future.wait([changed.future, received.future])
        .timeout(const Duration(seconds: 5));
    final inbox = await agent.invoke('Bandeja') as List;
    expect(inbox.first['loginId'], 11);
    final history = await user.invoke('Historial', args: [0, 0]) as List;
    expect(history.first['tipo'], 'image/png');
    final reply =
        history.firstWhere((m) => m['soporte'] == true && m['archivo'] != null);
    final result = await http.get(
        uri.resolve('/chat-soporte/archivos/${reply['id']}'),
        headers: {'Authorization': 'Bearer ${session['client']}'});
    expect(result.statusCode, 200);
    expect(result.bodyBytes.length, reply['bytes']);
  }, skip: dir == null);
}
