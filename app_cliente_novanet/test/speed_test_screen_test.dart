import 'package:app_cliente_novanet/screens/speed_test_screen.dart';
import 'package:app_cliente_novanet/service/speed_test_controller.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class FakeTest extends SpeedTestController {
  bool active = false;
  int starts = 0, cancels = 0;
  @override
  bool get running => active;
  @override
  Future<void> start() async {
    starts++;
    active = true;
    stage = SpeedTestStage.download;
    notifyListeners();
  }

  @override
  void cancel() {
    if (!active) return;
    cancels++;
    active = false;
    stage = SpeedTestStage.cancelled;
    notifyListeners();
  }

  void complete() {
    active = false;
    downloadMbps = 83.4;
    uploadMbps = 27.8;
    latencyMs = 12;
    stage = SpeedTestStage.completed;
    notifyListeners();
  }
}

void main() {
  testWidgets(
      'Native speed screen fits both themes and enlarged text without starting automatically',
      (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    for (final dark in [false, true]) {
      final controller = FakeTest();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(ChangeNotifierProvider(
          create: (_) => ColorNotifire()..setIsDark = dark,
          child: MaterialApp(
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(1.6)),
                  child: child!),
              home: SpeedTestScreen(controller: controller))));
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pumpAndSettle();
      expect(controller.starts, 0);
      expect(find.text('Descarga'), findsOneWidget);
      expect(find.text('Subida'), findsOneWidget);
      await tester.ensureVisible(find.text('Iniciar prueba'));
      await tester.tap(find.text('Iniciar prueba'));
      await tester.pumpAndSettle();
      expect(controller.starts, 1);
      expect(find.text('Midiendo descarga'), findsOneWidget);
      await tester.ensureVisible(find.text('Cancelar prueba'));
      await tester.tap(find.text('Cancelar prueba'));
      await tester.pumpAndSettle();
      expect(controller.cancels, 1);
      expect(find.text('Prueba cancelada'), findsOneWidget);
      await tester.ensureVisible(find.text('Volver a medir'));
      await tester.tap(find.text('Volver a medir'));
      await tester.pump();
      controller.complete();
      await tester.pumpAndSettle();
      expect(find.text('83.4'), findsOneWidget);
      expect(find.text('27.8'), findsNWidgets(2));
      expect(find.text('12 ms'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets('Leaving the screen cancels an active measurement',
      (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final controller = FakeTest();
    await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => ColorNotifire(),
        child: MaterialApp(home: SpeedTestScreen(controller: controller))));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Iniciar prueba'));
    await tester.tap(find.text('Iniciar prueba'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    expect(controller.cancels, 1);
    controller.dispose();
    expect(tester.takeException(), isNull);
  });
}
