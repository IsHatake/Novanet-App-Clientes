import 'package:app_cliente_novanet/login/login.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const biometrics = MethodChannel('plugins.flutter.io/local_auth');

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(biometrics, (call) async {
      if (call.method == 'getAvailableBiometrics') return ['fingerprint'];
      return false;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(biometrics, null);
  });

  Future<void> open(WidgetTester tester,
      {bool dark = false,
      Size size = const Size(390, 844),
      double scale = 1}) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => ColorNotifire()..setIsDark = dark,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const Login(),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Password visibility and account choice preserve entered credentials',
      (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField).first, 'cliente@novanet.hn');
    await tester.enterText(find.byType(TextField).last, 'password-test');
    expect(tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isTrue);
    await tester.tap(find.byTooltip('Mostrar contraseña'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isFalse);
    await tester.tap(find.text('Familiar'));
    await tester.pumpAndSettle();
    final choice =
        tester.widget<TextButton>(find.widgetWithText(TextButton, 'Familiar'));
    expect(choice.style!.backgroundColor!.resolve({}), const Color(0xFF171717));
    expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'cliente@novanet.hn');
    expect(
        tester.widget<TextField>(find.byType(TextField).last).controller!.text,
        'password-test');
    expect(find.text('Ingresar con huella'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Small screen, large text and keyboard keep QR and login reachable in both themes',
      (tester) async {
    for (final dark in [false, true]) {
      await open(tester, dark: dark, size: const Size(320, 568), scale: 1.6);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();
      expect(find.text('Iniciar sesión').hitTestable(), findsOneWidget);
      await tester.ensureVisible(find.text('Acceso familiar con QR'));
      await tester.pumpAndSettle();
      expect(find.text('Acceso familiar con QR').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
    }
  });

  testWidgets('Biometrics require saved credentials and supported hardware',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'UsuarioCache': 'cliente',
      'ContraseniaCache': 'password-test',
    });
    await open(tester);
    expect(find.text('Ingresar con huella'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'Empty or whitespace usernames show inline errors without submitting',
      (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField).first, '   ');
    await tester.ensureVisible(find.text('Iniciar sesión'));
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pumpAndSettle();
    expect(
        find.text('Ingresa tu usuario o correo electrónico.'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña.'), findsOneWidget);
    expect(
        tester
            .widget<TextField>(find.byType(TextField).first)
            .focusNode!
            .hasFocus,
        isTrue);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'cliente');
    await tester.enterText(find.byType(TextField).last, 'password-test');
    await tester.pumpAndSettle();
    expect(find.text('Ingresa tu usuario o correo electrónico.'), findsNothing);
    expect(find.text('Ingresa tu contraseña.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Biometric access follows the saved account type and explains family access',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'UsuarioCache': 'cuenta.familiar@novanet.hn',
      'ContraseniaCache': 'password-test',
      'novanetPrimaryLogin': false,
    });
    await open(tester);
    expect(find.text('Ingresar con huella'), findsNothing);
    await tester.tap(find.text('Familiar'));
    await tester.pumpAndSettle();
    expect(find.text('Ingresar con huella'), findsOneWidget);
    expect(
        find.text(
            'Familiar: usa tu propio usuario o el QR que te compartió el titular.'),
        findsOneWidget);
    await tester.tap(find.text('Principal'));
    await tester.pumpAndSettle();
    expect(find.text('Ingresar con huella'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Saved credentials alone never display unsupported biometrics',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'UsuarioCache': 'cliente', 'ContraseniaCache': 'password-test'});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(biometrics, (call) async {
      if (call.method == 'getAvailableBiometrics') return <String>[];
      return false;
    });
    await open(tester);
    expect(find.text('Ingresar con huella'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
