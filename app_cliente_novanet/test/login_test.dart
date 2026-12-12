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
      await tester.ensureVisible(find.text('Ingresa escaneando tu QR'));
      await tester.pumpAndSettle();
      expect(
          find.text('Ingresa escaneando tu QR').hitTestable(), findsOneWidget);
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
}
