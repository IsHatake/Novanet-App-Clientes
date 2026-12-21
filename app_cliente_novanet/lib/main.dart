import 'service/chat_local.dart';
import 'service/tuya_navigation.dart';
import 'package:app_cliente_novanet/service/notificaciones_Service.dart';
import 'package:app_cliente_novanet/service/signalR_Service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app_cliente_novanet/splashscreen.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:app_cliente_novanet/screens/tuya_auth_screen.dart';

final signalR = SignalRService("https://api.novanetgroup.com/notificaciones");

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configurarChatLocal();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  final PermissionStatus notificationPermissionStatus =
      await Permission.notification.status;

  if (notificationPermissionStatus != PermissionStatus.granted) {
    final PermissionStatus result = await Permission.notification.request();

    if (result != PermissionStatus.granted) {}
  }

  final notificationService = NotificationService();
  await notificationService.init();

  // final signalRService = SignalRService("https://api.novanetgroup.com/notificaciones");
  // await signalRService.init();

  await signalR.initialize();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => ColorNotifire(),
        ),
      ],
      child: const NovanetApp(),
    ),
  );
}

class NovanetApp extends StatelessWidget {
  const NovanetApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) => MaterialApp(
        navigatorObservers: [tuyaRouteObserver],
        initialRoute: '/',
        // Android can retain an earlier debug launch route. Always begin at
        // Novanet's welcome flow; the Tuya route is for internal navigation.
        onGenerateInitialRoutes: (_) => [
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/'),
            builder: (_) => const Splashscreen(),
          ),
        ],
        routes: {
          TuyaAuthScreen.routeName: (_) => const TuyaAuthScreen(),
        },
        debugShowCheckedModeBanner: false,
      );
}
