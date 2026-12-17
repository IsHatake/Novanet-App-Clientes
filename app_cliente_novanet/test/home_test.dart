import 'dart:convert';
import 'package:app_cliente_novanet/screens/speed_test_screen.dart';
import 'package:app_cliente_novanet/home/home.dart';
import 'package:app_cliente_novanet/home/home_components.dart';
import 'package:app_cliente_novanet/home/home_reference_widgets.dart';
import 'package:app_cliente_novanet/screens/pagoshome.dart';
import 'package:app_cliente_novanet/screens/publicidad_productos_widget.dart';
import 'package:app_cliente_novanet/screens/tuya_auth_screen.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> service(int i) => {
      'fcIDPrestamo': 'DEMO-$i',
      'fnCuotaMensual': i == 0 ? 687.5 : 750,
      'fiIDMoneda': i == 0 ? 1 : 2,
      'fitotal_debe': 0,
      'fcCuotasEnAtraso': '',
      'fdFechaProximoPago': '2026-12-20',
      'fdFechaCreacionSolicitud': '2024-03-05',
      'fiEstadoServicio': 1,
      'fcBarrio': 'Servicio de prueba $i',
      'fbNotificaciones': i == 0,
      'fiPlazoSeleccionado': 12,
      'fcDepartamento': 'Departamento de prueba',
      'fcMunicipio': 'Municipio de prueba',
      'fcDireccionDetallada':
          'Dirección de instalación larga para comprobar el ajuste de texto',
      'fcGeolocalizacion': '0,0',
      'Detalles': jsonEncode([
        {'fcProducto': 'Internet del servicio $i'},
        {'fcProducto': 'Producto adicional de prueba'}
      ]),
    };

Map<String, dynamic> payment(int i) => {
      'fiIDTransaccion': 'DEMO-$i',
      'fcOperacion': 'Pago',
      'fiIDMoneda': 1,
      'fnValorAbonado': i.isEven ? 500 : '750.50',
      'fcLugarResidencia': 'Ubicación de prueba con un nombre largo',
      'fdFechaTransaccion':
          DateTime(DateTime.now().year, DateTime.now().month - i, 10)
              .toIso8601String(),
    };

class _ViewConfig {
  final Size size;
  final double scale;
  final bool dark;
  const _ViewConfig(this.size, this.scale, this.dark);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({
      'fcNombreUsuario': 'Cliente de prueba',
      'fcLlaveUnica': '',
      'fbAccesoCamaras': 'true',
      'datalogin[1]': jsonEncode([service(0), service(1)]),
      'datalogin[4]': jsonEncode(List.generate(7, payment)),
    });
  });

  Future<void> ensureVisible(WidgetTester tester, Finder finder) =>
      Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);

  Future<void> advance(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
  }

  Future<void> open(WidgetTester tester, Widget child,
      {Size size = const Size(390, 844),
      double scale = 1,
      bool dark = false}) async {
    await tester.pumpWidget(const SizedBox());
    await advance(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      for (final font in <String, String>{
        'Gilroy': 'fonts/Gilroy-Medium.ttf',
        'Gilroy Medium': 'fonts/Gilroy-Medium.ttf',
        'Gilroy Bold': 'fonts/Gilroy-Bold.otf',
        'Gilroy Heavy': 'fonts/Gilroy-Heavy.ttf',
      }.entries) {
        final loader = FontLoader(font.key)
          ..addFont(rootBundle.load(font.value));
        await loader.load();
      }
    });
    await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => ColorNotifire()..setIsDark = dark,
        child: MaterialApp(
            routes: {
              TuyaAuthScreen.routeName: (_) =>
                  const Scaffold(body: Text('Destino de hogar'))
            },
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!),
            home: child)));
    await advance(tester);
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await advance(tester);
  }

  testWidgets(
      'Home blocks back to login while child navigation and logout work',
      (tester) async {
    await open(tester, const Scaffold(body: Text('Login de prueba')));
    final navigator =
        Navigator.of(tester.element(find.text('Login de prueba')));
    navigator.push(
        MaterialPageRoute<void>(builder: (_) => const Home(fbprincipal: true)));
    await advance(tester);
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await advance(tester);

    await navigator.maybePop();
    await advance(tester);
    expect(find.byType(Home), findsOneWidget);
    await tester.binding.handlePopRoute();
    await advance(tester);
    expect(find.byType(Home), findsOneWidget);
    expect(find.text('Login de prueba'), findsNothing);

    navigator.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Pantalla interna'))));
    await advance(tester);
    await navigator.maybePop();
    await tester.pumpAndSettle();
    expect(find.byType(Home), findsOneWidget);
    expect(find.text('Pantalla interna'), findsNothing);

    navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Login de prueba'))),
        (_) => false);
    await tester.pumpAndSettle();
    expect(find.text('Login de prueba'), findsOneWidget);
    expect(find.byType(Home), findsNothing);
    expect(navigator.canPop(), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Help opens WhatsApp directly and handles launch failure',
      (tester) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final calls = <MethodCall>[];
    var launchSucceeds = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return launchSucceeds;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    for (final principal in [true, false]) {
      await open(tester, Home(fbprincipal: principal),
          size: const Size(320, 568), scale: 1.6);
      await tester.tap(find.descendant(
          of: find.byType(HomeMainNavigation), matching: find.text('Ayuda')));
      await advance(tester);
      expect(find.text('CHAT SOPORTE'), findsNothing);
      expect(find.text('LLAMAR'), findsOneWidget);
      await ensureVisible(tester, find.text('WhatsApp'));
      final before = calls.length;
      await tester.tap(find.text('WhatsApp'));
      await advance(tester);
      expect(calls.length, before + 1);
      expect(calls.last.method, 'launch');
      final args = calls.last.arguments as Map;
      expect(Uri.parse(args['url'] as String).queryParameters['phone'],
          '50489081273');
      expect(args['useWebView'], isFalse);
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('Opciones de Contacto'), findsNothing);
      expect(tester.takeException(), isNull);
    }
    launchSucceeds = false;
    await tester.tap(find.text('WhatsApp'));
    await advance(tester);
    expect(find.text('No se pudo abrir WhatsApp. Vuelve a intentarlo.'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Header shares the background at top and turns black on scroll; theme updates',
      (tester) async {
    await open(tester, const Home(fbprincipal: true), dark: true);
    BoxDecoration header() => tester
        .widget<Container>(find.byKey(const ValueKey('home-header')))
        .decoration! as BoxDecoration;
    expect(header().color, Colors.transparent);
    expect(header().gradient, isNotNull);
    expect(
        tester
            .widget<DecoratedBox>(
                find.byKey(const ValueKey('home-top-backdrop')))
            .decoration,
        const BoxDecoration(gradient: homeHeaderGradient));
    expect(
        tester
            .widget<ClipRRect>(find.byKey(const ValueKey('home-header-clip')))
            .borderRadius,
        BorderRadius.zero);
    expect(find.byKey(const ValueKey('home-hero-rounded')), findsOneWidget);
    final context = tester.element(find.byType(Home));
    final theme = context.read<ColorNotifire>();
    final panelFinder = find
        .descendant(
            of: find.byType(HomePanel).first, matching: find.byType(Container))
        .first;
    expect(
        (tester.widget<Container>(panelFinder).decoration! as BoxDecoration)
            .color,
        theme.getbackcolor);
    theme.setIsDark = false;
    await advance(tester);
    expect(
        (tester.widget<Container>(panelFinder).decoration! as BoxDecoration)
            .color,
        theme.getbackcolor);
    final scroll = find
        .descendant(
            of: find.byType(Home), matching: find.byType(SingleChildScrollView))
        .first;
    await tester.drag(scroll, const Offset(0, -220));
    await tester.pumpAndSettle();
    expect(header().color, HomeColors.navy);
    expect(
        tester
            .widget<ClipRRect>(find.byKey(const ValueKey('home-header-clip')))
            .borderRadius,
        const BorderRadius.vertical(bottom: Radius.circular(30)));
    expect(
        (header().gradient! as LinearGradient)
            .colors
            .every((color) => color == HomeColors.navy),
        isTrue);
    tester.widget<SingleChildScrollView>(scroll).controller!.jumpTo(0);
    await tester.pumpAndSettle();
    expect(header().color, Colors.transparent);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Test shortcut opens native measurement even without a payment key',
      (tester) async {
    await open(tester, const Home(fbprincipal: false));
    await ensureVisible(tester, find.text('Test'));
    await tester.tap(find.text('Test'));
    await advance(tester);
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
    expect(find.byType(SpeedTestScreen), findsOneWidget);
    expect(find.text('Iniciar prueba'), findsOneWidget);
    expect(find.text('Aún no cuentas con esta opción'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(Home), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reference home adapts across devices and text sizes',
      (tester) async {
    for (final config in [
      const _ViewConfig(Size(320, 568), 1.0, false),
      const _ViewConfig(Size(390, 844), 1.0, false),
      const _ViewConfig(Size(844, 390), 1.0, false),
      const _ViewConfig(Size(768, 1024), 1.0, false),
      const _ViewConfig(Size(1280, 800), 1.0, true),
      const _ViewConfig(Size(320, 568), 1.6, true),
      const _ViewConfig(Size(768, 1024), 1.6, false),
    ]) {
      await open(tester, const Home(fbprincipal: true),
          size: config.size, scale: config.scale, dark: config.dark);
      expect(find.byTooltip('Cámaras'), findsOneWidget);
      expect(find.byTooltip('Usuarios familiares'), findsOneWidget);
      await ensureVisible(tester, find.text('Hogar inteligente'));
      await advance(tester);
      expect(find.text('Hogar inteligente').hitTestable(), findsOneWidget);
      final firstService = find.byType(HomeServiceCard).first;
      await ensureVisible(tester, firstService);
      await tester.tap(find.descendant(
          of: firstService,
          matching: find.textContaining('Servicio de prueba 0')));
      await advance(tester);
      expect(find.text('Internet del servicio 0'), findsOneWidget);
      expect(find.text('Internet del servicio 1'), findsNothing);
      await ensureVisible(tester, find.text('Historial de pagos'));
      await advance(tester);
      expect(find.text('Historial de pagos').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull,
          reason: '${config.size}, scale ${config.scale}');
    }
  });

  testWidgets(
      'Payment carousel changes service and preserves its amount and currency',
      (tester) async {
    await open(tester, const Home(fbprincipal: true));
    await ensureVisible(tester, find.byType(HomePaymentSummary));
    await advance(tester);
    expect(find.text('L 687.50'), findsOneWidget);
    await tester.tap(find.byTooltip('Servicio siguiente').first);
    await advance(tester);
    expect(
        find.textContaining('Servicio #DEMO-1').hitTestable(), findsOneWidget);
    expect(find.text('\$750.00').hitTestable(), findsOneWidget);
    await tester.drag(find.byType(HomePaymentSummary), const Offset(280, 0));
    for (var frame = 0; frame < 6; frame++) {
      await advance(tester);
      if (find.text('L 687.50').hitTestable().evaluate().isNotEmpty) break;
    }
    expect(find.text('L 687.50').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Family role hides principal actions and smart home keeps its existing route',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'datalogin[1]': '[]',
      'datalogin[4]': '[]',
      'fbAccesoCamaras': 'false'
    });
    await open(tester, const Home(fbprincipal: false));
    expect(find.text('Referidos'), findsNothing);
    expect(find.byTooltip('Usuarios familiares'), findsNothing);
    expect(find.byTooltip('Cámaras'), findsNothing);
    await ensureVisible(tester, find.text('Hogar inteligente'));
    await tester.tap(find.text('Hogar inteligente'));
    await advance(tester);
    expect(find.text('Destino de hogar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'History pagination and period filtering work without fixed card heights',
      (tester) async {
    await open(
        tester,
        const Scaffold(
            body: SingleChildScrollView(
                padding: EdgeInsets.all(20), child: PagosPage())));
    expect(find.text('DEMO-0 · Pago'), findsOneWidget);
    expect(find.text('DEMO-6 · Pago'), findsNothing);
    await ensureVisible(tester, find.byTooltip('Página siguiente'));
    await tester.tap(find.byTooltip('Página siguiente'));
    await advance(tester);
    expect(find.text('DEMO-6 · Pago'), findsOneWidget);
    expect(find.text('DEMO-0 · Pago'), findsNothing);
    await ensureVisible(tester, find.byType(DropdownButton<String>));
    await tester.tap(find.byType(DropdownButton<String>));
    await advance(tester);
    await tester.tap(find.text('Últimos 3 meses').last);
    await advance(tester);
    expect(find.text('DEMO-0 · Pago'), findsOneWidget);
    expect(find.text('DEMO-6 · Pago'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Long product titles and callbacks remain usable on a small screen',
      (tester) async {
    var taps = 0;
    await open(
        tester,
        Scaffold(
            body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: HomeProductCarousel(items: [
                  AdItem(
                      imageUrl: '',
                      title:
                          'Producto con un nombre largo para probar el espacio disponible',
                      subtitle: '',
                      onTap: () => taps++)
                ]))),
        size: const Size(320, 568),
        scale: 1.6);
    await tester.tap(find.text(
        'Producto con un nombre largo para probar el espacio disponible'));
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Location and invoice buttons remain independent from service expansion',
      (tester) async {
    var locations = 0;
    var invoices = 0;
    await open(
        tester,
        Scaffold(
            body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(children: [
                  HomeServiceCard(
                      service: service(0), onLocation: () => locations++),
                  HomePaymentRow(
                      payment: payment(0), onInvoice: () => invoices++),
                ]))),
        size: const Size(320, 568),
        scale: 1.6);
    await ensureVisible(tester, find.byTooltip('Ver ubicación del servicio'));
    await tester.tap(find.byTooltip('Ver ubicación del servicio'));
    await advance(tester);
    expect(locations, 1);
    expect(find.text('Productos incluidos'), findsNothing);
    await ensureVisible(tester, find.byTooltip('Ver factura DEMO-0'));
    await tester.tap(find.byTooltip('Ver factura DEMO-0'));
    expect(invoices, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Invalid cache shows a recoverable state instead of crashing',
      (tester) async {
    SharedPreferences.setMockInitialValues({'datalogin[1]': 'invalid json'});
    await open(tester, const Home(fbprincipal: true));
    expect(find.text('No pudimos cargar tu cuenta.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'Reference tabs keep services, payments and help functional without invented telemetry',
      (tester) async {
    await open(tester, const Home(fbprincipal: true));
    expect(find.text('¡Más velocidad a tu alcance!'), findsOneWidget);
    expect(find.text('842'), findsNothing);
    expect(find.text('Probar de nuevo'), findsNothing);
    expect(find.textContaining('Mbps'), findsNothing);
    expect(find.text('Test'), findsOneWidget);
    final serviceHeading =
        find.widgetWithText(HomeSectionHeading, 'Mis servicios');
    final allServices =
        find.descendant(of: serviceHeading, matching: find.text('Ver todo'));
    await ensureVisible(tester, allServices);
    await tester.tap(allServices);
    await advance(tester);
    expect(find.byType(HomeConnectionHero), findsNothing);
    final nav = find.byType(HomeMainNavigation);
    await tester
        .tap(find.descendant(of: nav, matching: find.text('Servicios')));
    await advance(tester);
    expect(find.text('Tus servicios Novanet'), findsOneWidget);
    expect(find.text('2 servicios activos'), findsOneWidget);
    expect(find.byType(HomeConnectionHero), findsNothing);
    await tester.tap(find.descendant(of: nav, matching: find.text('Pagos')));
    await advance(tester);
    expect(find.text('TU PRÓXIMA CUOTA'), findsOneWidget);
    expect(find.text('Pagar ahora'), findsOneWidget);
    expect(find.text('Historial de pagos'), findsOneWidget);
    await tester.tap(find.descendant(of: nav, matching: find.text('Ayuda')));
    await advance(tester);
    expect(find.text('Estamos para ayudarte.'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Contactar a Novanet'), findsNothing);
    expect(find.text('CHAT SOPORTE'), findsNothing);
    expect(find.text('LLAMAR'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
