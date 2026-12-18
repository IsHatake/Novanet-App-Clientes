import 'package:app_cliente_novanet/screens/tuya_auth_screen.dart';
import 'package:app_cliente_novanet/main.dart';
import 'package:app_cliente_novanet/splashscreen.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:provider/provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

void main() {
  const channel = MethodChannel('novanet/tuya');
  final calls = <MethodCall>[];
  bool loggedIn = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    loggedIn = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'loginEmail') loggedIn = true;
      if (call.method == 'logout') loggedIn = false;
      if (call.method == 'listHomes' || call.method == 'listDevices') {
        return jsonEncode([]);
      }
      if (call.method == 'getCurrentUser' && loggedIn) {
        return {'uid': 'test-user', 'email': 'test@example.com', 'name': ''};
      }
      return null;
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('novanet/tuya_devices'), (_) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('novanet/tuya_devices'), null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => ColorNotifire()..setIsDark = false,
      child: const MaterialApp(home: TuyaAuthScreen()),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> fillIdentity(WidgetTester tester) async {
    expect(find.text('Código internacional del país'), findsNothing);
    await tester.enterText(
        find.byType(TextFormField).at(0), 'test@example.com');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'The app starts at Novanet and opens Tuya only through internal navigation',
      (tester) async {
    tester.binding.platformDispatcher.defaultRouteNameTestValue =
        TuyaAuthScreen.routeName;
    addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => ColorNotifire(),
      child: const NovanetApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(Splashscreen), findsOneWidget);
    expect(find.byType(TuyaAuthScreen), findsNothing);
    expect(calls, isEmpty);
    final navigator = Navigator.of(tester.element(find.byType(Splashscreen)));
    navigator.pushNamed(TuyaAuthScreen.routeName);
    await tester.pumpAndSettle();
    expect(find.byType(TuyaAuthScreen), findsOneWidget);
    expect(find.text('Accede a tu hogar'), findsOneWidget);
    expect(tester.takeException(), isNull);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.byType(Splashscreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Opening the screen sends no account requests or emails',
      (tester) async {
    await open(tester);
    expect(calls, isEmpty);
    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(button.onPressed, isNull);
  });

  testWidgets(
      'Registration sends a code only on request and blocks immediate resend',
      (tester) async {
    await open(tester);
    await tester
        .ensureVisible(find.text('Crear una cuenta de hogar inteligente'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear una cuenta de hogar inteligente'));
    await tester.pumpAndSettle();
    await fillIdentity(tester);
    expect(calls, isEmpty);
    await tester.ensureVisible(find.text('Enviar código al correo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enviar código al correo'));
    await tester.pumpAndSettle();
    final request = calls.singleWhere((call) => call.method == 'sendEmailCode');
    expect(request.arguments,
        {'email': 'test@example.com', 'countryCode': '504', 'purpose': 1});
    final resend = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Reenviar en 60 s'));
    expect(resend.onPressed, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Password recovery requests a recovery code rather than registration',
      (tester) async {
    await open(tester);
    await tester.ensureVisible(find.text('Olvidé mi contraseña'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Olvidé mi contraseña'));
    await tester.pumpAndSettle();
    await fillIdentity(tester);
    await tester.ensureVisible(find.text('Enviar código al correo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enviar código al correo'));
    await tester.pumpAndSettle();
    expect(
        calls
            .singleWhere((call) => call.method == 'sendEmailCode')
            .arguments['purpose'],
        3);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'Login preserves password characters and logout returns to the form',
      (tester) async {
    await open(tester);
    await fillIdentity(tester);
    await tester.enterText(
        find.byType(TextFormField).at(1), ' example password ');
    await tester.ensureVisible(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Mis dispositivos'), findsOneWidget);
    expect(
        calls
            .singleWhere((call) => call.method == 'loginEmail')
            .arguments['password'],
        ' example password ');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(),
        unorderedEquals(['tuyaConsentGranted', 'tuyaCountryCode']));
    await tester
        .ensureVisible(find.text('Cerrar sesión del hogar inteligente'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrar sesión del hogar inteligente'));
    await tester.pumpAndSettle();
    expect(find.text('Accede a tu hogar'), findsOneWidget);
    expect(calls.where((call) => call.method == 'logout'), hasLength(1));
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).at(1))
            .controller!
            .text,
        isEmpty);
  });
}
