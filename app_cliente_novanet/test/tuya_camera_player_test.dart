import 'package:app_cliente_novanet/models/tuya_point.dart';
import 'package:app_cliente_novanet/widgets/tuya_camera_player.dart';
import 'package:app_cliente_novanet/service/tuya_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:async';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  final deviceCalls = <MethodCall>[];
  int? viewId;
  int requestId = 0;
  bool videoCallSupported = false;
  bool permissionsGranted = true;
  int permissionRequests = 0;
  const permissionsChannel =
      MethodChannel('flutter.baseflow.com/permissions/methods');
  final nativeChannels = <MethodChannel>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const codec = StandardMethodCodec();

  setUp(() {
    calls.clear();
    deviceCalls.clear();
    viewId = null;
    requestId = 0;
    videoCallSupported = false;
    permissionsGranted = true;
    permissionRequests = 0;
    messenger.setMockMethodCallHandler(permissionsChannel, (call) async {
      if (call.method == 'requestPermissions') {
        permissionRequests++;
        return {
          for (final id in call.arguments as List)
            id: permissionsGranted ? 1 : 0
        };
      }
      return null;
    });
    messenger.setMockMethodCallHandler(const MethodChannel('novanet/tuya'),
        (call) async {
      deviceCalls.add(call);
      return 'null';
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform_views,
        (call) async {
      if (call.method == 'create') {
        viewId = call.arguments['id'] as int;
        final channel = MethodChannel('novanet/tuya_camera_$viewId');
        nativeChannels.add(channel);
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.method == 'videoCallSupport') return videoCallSupported;
          if (call.method == 'play') {
            requestId = call.arguments['requestId'] as int;
          }
          return null;
        });
      }
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(permissionsChannel, null);
    for (final channel in nativeChannels) {
      messenger.setMockMethodCallHandler(channel, null);
    }
    nativeChannels.clear();
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    messenger.setMockMethodCallHandler(
        const MethodChannel('novanet/tuya'), null);
  });

  Future<void> open(WidgetTester tester,
      {bool online = true, List<TuyaPoint> points = const []}) async {
    await tester.pumpWidget(MaterialApp(
        navigatorObservers: [tuyaRouteObserver],
        home: Scaffold(
            body: SingleChildScrollView(
                child: SizedBox(
                    width: 400,
                    child: TuyaCameraPlayer(
                        deviceId: 'test-camera',
                        online: online,
                        points: points))))));
    await tester.pumpAndSettle();
  }

  Future<void> emit(WidgetTester tester, String state,
      {bool muted = true,
      int? tag,
      String callState = 'idle',
      bool sharingVideo = false,
      bool talking = false,
      bool recording = false}) async {
    await messenger.handlePlatformMessage(
        'novanet/tuya_camera_$viewId',
        codec.encodeMethodCall(MethodCall('status', {
          'state': state,
          'muted': muted,
          'talking': talking,
          'callState': callState,
          'sharingVideo': sharingVideo,
          'recording': recording,
          'requestId': tag ?? requestId,
        })),
        (_) {});
    await tester.pumpAndSettle();
  }

  Future<void> start(WidgetTester tester) async {
    await tester.tap(find.text('Ver en vivo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets(
      'Opening another page stops hidden video and returning does not restart it',
      (tester) async {
    await open(tester);
    await start(tester);
    await emit(tester, 'playing');
    calls.clear();
    final context = tester.element(find.byType(TuyaCameraPlayer));
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Alertas'))));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'stop').length, 1);
    Navigator.of(tester.element(find.text('Alertas'))).pop();
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'play'), isEmpty);
    expect(find.text('Video detenido'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Opening the quality popup keeps the existing video running',
      (tester) async {
    await open(tester);
    await start(tester);
    await emit(tester, 'playing');
    calls.clear();
    await tester.tap(find.byType(PopupMenuButton<int>));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'stop'), isEmpty);
    Navigator.of(tester.element(find.byType(TuyaCameraPlayer))).pop();
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'stop'), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Opening a camera does not start video or audio until requested',
      (tester) async {
    await open(tester);
    expect(viewId, isNull);
    expect(calls, isEmpty);
    expect(find.text('Ver en vivo'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Captures and recording are explicit and reflect native recording state',
      (tester) async {
    await open(tester);
    expect(calls.where((c) => c.method == 'capture' || c.method == 'record'),
        isEmpty);
    await start(tester);
    await emit(tester, 'playing');
    await tester.ensureVisible(find.text('Capturar'));
    await tester.pump();
    await tester.tap(find.text('Capturar'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'capture').length, 1);
    expect(permissionRequests, 0);
    await tester.tap(find.text('Grabar'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'record').length, 1);
    expect(find.text('Detener grabación'), findsNothing);
    await emit(tester, 'playing', recording: true);
    expect(find.text('REC'), findsOneWidget);
    expect(find.text('Detener grabación'), findsOneWidget);
    await tester.tap(find.text('Detener grabación'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'record').length, 2);
    expect(permissionRequests, 0);
    await tester.ensureVisible(find.text('Detener video'));
    await tester.tap(find.text('Detener video'));
    await tester.pumpAndSettle();
    expect(find.text('REC'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Live video starts in SD and sound changes only after the playing state',
      (tester) async {
    await open(tester);
    await start(tester);
    expect(
        calls.singleWhere((c) => c.method == 'play').arguments['quality'], 2);
    await emit(tester, 'playing');
    await tester.ensureVisible(find.text('Escuchar'));
    await tester.pump();
    await tester.tap(find.text('Escuchar'));
    await tester.pumpAndSettle();
    expect(calls.singleWhere((c) => c.method == 'mute').arguments['muted'],
        isFalse);
    await emit(tester, 'playing', muted: false);
    expect(find.text('Silenciar'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(calls.where((c) => c.method == 'stop'), isNotEmpty);
  });

  testWidgets(
      'Late frame events cannot restart the UI after the user stops video',
      (tester) async {
    await open(tester);
    await start(tester);
    final oldRequest = requestId;
    await emit(tester, 'playing');
    await tester.ensureVisible(find.text('Detener video'));
    await tester.pump();
    await tester.tap(find.text('Detener video'));
    await tester.pumpAndSettle();
    await emit(tester, 'playing', tag: oldRequest);
    expect(find.text('Video detenido'), findsOneWidget);
    expect(find.text('Reintentar video'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('An offline camera cannot open a video session', (tester) async {
    await open(tester, online: false);
    expect(
        tester
            .widget<ElevatedButton>(
                find.byWidgetPredicate((widget) => widget is ElevatedButton))
            .onPressed,
        isNull);
    expect(find.text('La cámara está sin conexión.'), findsOneWidget);
    expect(calls, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Video call requires an explicit tap and permissions, and can hang up',
      (tester) async {
    videoCallSupported = true;
    await open(tester);
    await start(tester);
    await emit(tester, 'playing');
    expect(find.text('Videollamar'), findsOneWidget);
    expect(permissionRequests, 0);
    expect(calls.where((call) => call.method == 'videoCall'), isEmpty);
    await tester.ensureVisible(find.text('Videollamar'));
    await tester.tap(find.text('Videollamar'));
    await tester.pumpAndSettle();
    expect(permissionRequests, 1);
    expect(calls.singleWhere((call) => call.method == 'videoCall').arguments,
        {'enabled': true});
    await emit(tester, 'playing', callState: 'active', sharingVideo: true);
    expect(
        find.text('Llamada en curso · Cámara encendida · Micrófono silenciado'),
        findsOneWidget);
    expect(find.byTooltip('Cambiar cámara'), findsOneWidget);
    await tester.ensureVisible(find.text('Colgar'));
    await tester.tap(find.text('Colgar'));
    await tester.pumpAndSettle();
    expect(calls.lastWhere((call) => call.method == 'videoCall').arguments,
        {'enabled': false});
    expect(permissionRequests, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Denied phone permissions never start a video call',
      (tester) async {
    videoCallSupported = true;
    permissionsGranted = false;
    await open(tester);
    await start(tester);
    await emit(tester, 'playing');
    await tester.ensureVisible(find.text('Videollamar'));
    await tester.tap(find.text('Videollamar'));
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.method == 'videoCall'), isEmpty);
    expect(find.text('Permite cámara y micrófono para videollamar.'),
        findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Granting permissions after leaving never starts a video call',
      (tester) async {
    videoCallSupported = true;
    final permission = Completer<Map<int, int>>();
    messenger.setMockMethodCallHandler(permissionsChannel, (call) async {
      if (call.method == 'requestPermissions') return permission.future;
      return null;
    });
    await open(tester);
    await start(tester);
    await emit(tester, 'playing');
    await tester.ensureVisible(find.text('Videollamar'));
    await tester.tap(find.text('Videollamar'));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    permission.complete({1: 1, 7: 1});
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.method == 'videoCall'), isEmpty);
    expect(calls.where((call) => call.method == 'stop'), isNotEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Microphone and camera can be turned off and on without hanging up',
      (tester) async {
    videoCallSupported = true;
    await open(tester);
    await start(tester);
    await emit(tester, 'playing',
        callState: 'active', sharingVideo: true, talking: true);
    await tester.ensureVisible(find.byTooltip('Silenciar micrófono'));
    await tester.tap(find.byTooltip('Silenciar micrófono'));
    await tester.pumpAndSettle();
    expect(calls.lastWhere((c) => c.method == 'talk').arguments,
        {'enabled': false});
    await emit(tester, 'playing', callState: 'active', sharingVideo: true);
    await tester.ensureVisible(find.byTooltip('Apagar mi cámara'));
    await tester.tap(find.byTooltip('Apagar mi cámara'));
    await tester.pumpAndSettle();
    expect(calls.lastWhere((c) => c.method == 'callCamera').arguments,
        {'enabled': false});
    await emit(tester, 'playing', callState: 'active');
    expect(find.text('Colgar'), findsOneWidget);
    expect(find.byTooltip('Encender mi cámara'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Activar micrófono'));
    await tester.tap(find.byTooltip('Activar micrófono'));
    await tester.pumpAndSettle();
    expect(calls.lastWhere((c) => c.method == 'talk').arguments,
        {'enabled': true});
    await tester.ensureVisible(find.byTooltip('Encender mi cámara'));
    await tester.tap(find.byTooltip('Encender mi cámara'));
    await tester.pumpAndSettle();
    expect(calls.lastWhere((c) => c.method == 'callCamera').arguments,
        {'enabled': true});
    expect(calls.where((c) => c.method == 'videoCall' || c.method == 'stop'),
        isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Full screen keeps the existing player and call when enlarged and reduced',
      (tester) async {
    videoCallSupported = true;
    await open(tester);
    await start(tester);
    await emit(tester, 'playing',
        callState: 'active', sharingVideo: true, talking: true);
    final originalView = viewId;
    await tester.ensureVisible(find.text('Pantalla completa'));
    await tester.tap(find.text('Pantalla completa'));
    await tester.pumpAndSettle();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Salir de pantalla completa'), findsOneWidget);
    expect(viewId, originalView);
    expect(calls.where((c) => c.method == 'play'), hasLength(1));
    expect(calls.where((c) => c.method == 'stop' || c.method == 'videoCall'),
        isEmpty);
    await tester.ensureVisible(find.byTooltip('Apagar mi cámara'));
    await tester.tap(find.byTooltip('Apagar mi cámara'));
    await tester.pumpAndSettle();
    expect(calls.lastWhere((c) => c.method == 'callCamera').arguments,
        {'enabled': false});
    await emit(tester, 'playing', callState: 'active', talking: true);
    expect(find.byTooltip('Encender mi cámara'), findsOneWidget);
    await tester.tap(find.byTooltip('Salir de pantalla completa'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Salir de pantalla completa'), findsNothing);
    expect(viewId, originalView);
    expect(calls.where((c) => c.method == 'play'), hasLength(1));
    expect(calls.where((c) => c.method == 'stop' || c.method == 'videoCall'),
        isEmpty);
    await tester.ensureVisible(find.text('Pantalla completa'));
    await tester.tap(find.text('Pantalla completa'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Salir de pantalla completa'), findsNothing);
    expect(viewId, originalView);
    expect(calls.where((c) => c.method == 'stop' || c.method == 'videoCall'),
        isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Full screen toolbar stays at the safe bottom and buttons do not move when camera is off',
      (tester) async {
    videoCallSupported = true;
    await open(tester);
    await start(tester);
    await emit(tester, 'playing',
        callState: 'active',
        sharingVideo: true,
        talking: true,
        recording: true);
    await tester.ensureVisible(find.text('Pantalla completa'));
    await tester.tap(find.text('Pantalla completa'));
    await tester.pumpAndSettle();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(844, 390);
    tester.view.padding = const FakeViewPadding(left: 24, bottom: 20);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    await tester.pumpAndSettle();
    final toolbar =
        tester.getRect(find.byKey(const ValueKey('camera-fullscreen-toolbar')));
    expect(toolbar.bottom, closeTo(358, 0.1));
    expect(toolbar.height, 60);
    final labels = [
      'Escuchar',
      'Silenciar micrófono',
      'Apagar mi cámara',
      'Cambiar cámara',
      'Capturas y grabación',
      'Colgar'
    ];
    final rects =
        labels.map((label) => tester.getRect(find.byTooltip(label))).toList();
    for (final rect in rects) {
      expect(rect.center.dy, closeTo(rects.first.center.dy, 0.1));
      expect(toolbar.contains(rect.topLeft), true);
      expect(toolbar.contains(rect.bottomRight), true);
    }
    for (var i = 1; i < rects.length; i++) {
      expect(rects[i].left, greaterThanOrEqualTo(rects[i - 1].right));
    }
    expect(find.text('● REC'), findsOneWidget);
    await emit(tester, 'playing',
        callState: 'active', sharingVideo: false, talking: true);
    expect(tester.getRect(find.byTooltip('Colgar')), rects.last);
    expect(tester.getRect(find.byTooltip('Cambiar cámara')), rects[3]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Full screen controls hide and reappear without interrupting video',
      (tester) async {
    videoCallSupported = true;
    await open(tester);
    await start(tester);
    await emit(tester, 'playing',
        callState: 'active', sharingVideo: true, talking: true);
    final originalView = viewId;
    await tester.ensureVisible(find.text('Pantalla completa'));
    await tester.tap(find.text('Pantalla completa'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Colgar'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Colgar'), findsNothing);
    expect(find.byTooltip('Mostrar controles'), findsOneWidget);
    expect(viewId, originalView);
    expect(
        calls.where(
            (call) => call.method == 'stop' || call.method == 'videoCall'),
        isEmpty);
    await tester.tap(find.byType(PlatformViewLink));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Colgar'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mostrar controles'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Apagar mi cámara'), findsOneWidget);
    await tester.tap(find.byTooltip('Apagar mi cámara'));
    await tester.pumpAndSettle();
    expect(calls.lastWhere((call) => call.method == 'callCamera').arguments,
        {'enabled': false});
    await tester.tap(find.byTooltip('Salir de pantalla completa'));
    await tester.pumpAndSettle();
    expect(viewId, originalView);
    expect(calls.where((call) => call.method == 'play'), hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('PTZ is exposed only when both movement and stop are supported',
      (tester) async {
    final movement = TuyaPoint({
      'id': '119',
      'code': 'ptz_control',
      'mode': 'rw',
      'property': {
        'type': 'enum',
        'range': ['0', '2', '4', '6']
      }
    });
    await open(tester, points: [movement]);
    expect(find.text('Mover cámara'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await open(tester, points: [
      movement,
      TuyaPoint({
        'id': '116',
        'code': 'ptz_stop',
        'mode': 'rw',
        'property': {'type': 'bool'}
      })
    ]);
    await tester.ensureVisible(find.byTooltip('Derecha'));
    await tester.pump();
    await tester.tap(find.byTooltip('Derecha'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(deviceCalls.singleWhere((c) => c.method == 'moveCamera').arguments,
        {'deviceId': 'test-camera', 'direction': '2'});
    expect(
        deviceCalls.where((c) => c.method == 'stopCameraMovement'), isNotEmpty);

    // Holding a direction arrow keeps moving continuously and stops on release.
    deviceCalls.clear();
    final gesture =
        await tester.startGesture(tester.getCenter(find.byTooltip('Izquierda')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    expect(
        deviceCalls.where((c) => c.method == 'moveCamera').length,
        greaterThanOrEqualTo(3));
    expect(deviceCalls.where((c) => c.method == 'stopCameraMovement'), isEmpty);
    await gesture.up();
    await tester.pump();
    expect(deviceCalls.where((c) => c.method == 'stopCameraMovement'),
        hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });
}
