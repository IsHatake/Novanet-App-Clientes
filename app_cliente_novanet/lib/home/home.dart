<<<<<<< Updated upstream
=======
import '../screens/chat_soporte.dart';
import 'home_reference_icons.dart';
>>>>>>> Stashed changes
import 'dart:convert';
import 'dart:ui';
import 'package:app_cliente_novanet/screens/monitoreo_camarasscreen.dart';
import 'package:app_cliente_novanet/screens/publicidad_productos_widget.dart';
import 'package:app_cliente_novanet/screens/qrgenerator.dart';
import 'package:app_cliente_novanet/screens/users_screen.dart';
import 'package:cherry_toast/cherry_toast.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get/get_rx/src/rx_typedefs/rx_typedefs.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:app_cliente_novanet/screens/chat_screen.dart';
import 'package:app_cliente_novanet/screens/pagoshome.dart';
import 'package:app_cliente_novanet/screens/payment_screen.dart';
import 'package:app_cliente_novanet/screens/referidos_screen.dart';
import 'package:app_cliente_novanet/screens/payservice_screen.dart';
import 'package:app_cliente_novanet/screens/referir_screen.dart';
import 'package:app_cliente_novanet/screens/services_screen.dart';
import 'package:app_cliente_novanet/screens/webviewtest_screen.dart';
import 'package:app_cliente_novanet/service/signalRChat_Service.dart';
//import 'package:app_cliente_novanet/toastconfig/toastconfig.dart';
import 'package:app_cliente_novanet/utils/button.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:app_cliente_novanet/utils/string.dart';
import 'package:app_cliente_novanet/home/notifications.dart';
import 'package:app_cliente_novanet/profile/profile.dart';
import 'package:app_cliente_novanet/screens/dialogPagoWidget.dart';

import '../utils/media.dart';

class Home extends StatefulWidget {
  final bool fbprincipal;
<<<<<<< Updated upstream
  const Home({Key? key, required this.fbprincipal}) : super(key: key);

=======
  final String? chatTicket;
  const Home({Key? key, required this.fbprincipal, this.chatTicket}) : super(key: key);
>>>>>>> Stashed changes
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with TickerProviderStateMixin {
  late ColorNotifire notifire;
  String fcNombreUsuario = '';
  String fcLlaveUnica = '';
  List productosDelServicioActual = [];
  List json2 = [];
  List<double> cuotas = [];
  bool _isExpanded = false;
  int _currentPage = 0;
  //late AnimationController _controller;
  //late Animation<double> _animation;
  late PageController _pageController;

  late AnimationController _shakeController;
  late Animation<Offset> _shakeAnimation;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;


  @override
  void initState() {
    super.initState();
    _loadData();
    _pageController = PageController();
    // _controller = AnimationController(
    //   vsync: this,
    //   duration: const Duration(seconds: 1),
    // )..repeat(reverse: true);
    // _animation = Tween<double>(begin: 1.0, end: 1.2).animate(
    //   CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    // );


    // 1. Shake principal (temblor constante como timbrando)
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400), // Rápido para efecto de vibración
    )..repeat(reverse: true); // Repetir siempre que haya notificaciones

    _shakeAnimation = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0.06, 0.03), // Temblor horizontal + un poco vertical
    ).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticInOut),
    );

    // 2. Pulse sutil (brillo leve que complementa)
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400), // Más lento para no competir con shake
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.12).animate( // Pulsación ligera
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Solo activar animaciones si hay notificaciones
    final hasNotifications = json2.isNotEmpty && json2[0]['fbNotificaciones'] == true;
    if (hasNotifications) {
      _shakeController.repeat(reverse: true);
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _shakeController.dispose();

    _pageController.dispose();
    //_controller.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final fcNombreUsuarioFull = prefs.getString('fcNombreUsuario') ?? '';
      final key = prefs.getString('fcLlaveUnica') ?? '';
      final dataAsString = prefs.getString('datalogin[3]') ?? '[]';
      final dataAsString2 = prefs.getString('datalogin[1]') ?? '[]';

      final data2 = jsonDecode(dataAsString2) as List<dynamic>;
      setState(() {
        fcNombreUsuario = fcNombreUsuarioFull.split(' ').first;
        fcLlaveUnica = key;
        productosDelServicioActual = jsonDecode(dataAsString);
        json2 = data2;
        cuotas = json2.isNotEmpty
            ? data2
                .map<double>(
                    (cuota) => (cuota["fnCuotaMensual"] ?? 0.0) as double)
                .toList()
            : [];
      });
    } catch (e) {
      CherryToast.error(
        title: const Text('Error al cargar datos'),
      ).show(context);
      debugPrint('Error in _loadData: $e');
    }
  }

  void _navigatePage(int direction) {
    if (_currentPage + direction >= 0 &&
        _currentPage + direction < cuotas.length) {
      setState(() {
        _currentPage += direction;
      });
      _pageController.animateToPage(
        _currentPage,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    notifire = Provider.of<ColorNotifire>(context);
    final height = MediaQuery.of(context).size.height;
    final width = MediaQuery.of(context).size.width;
    final bool hasNotifications = json2.isNotEmpty && json2[0]['fbNotificaciones'] ? true : false;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        automaticallyImplyLeading: false,
        backgroundColor: notifire.getorangeprimerycolor,
        title: Text(
          '${CustomStrings.hello} $fcNombreUsuario',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w400,
            fontSize: 18,
            fontFamily: 'Gilroy',
          ),
        ),
        actions: [



          Builder(
            builder: (context) {
              return FutureBuilder<bool>(
                future: () async {
                  final prefs = await SharedPreferences.getInstance();
                  final String? acceso = prefs.getString('fbAccesoCamaras');
                  return acceso == 'true';
                }(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const SizedBox.shrink();
                  }

                  final bool mostrar = snapshot.data ?? false;

                  return mostrar
                      ? IconButton(
                          icon: Icon(Icons.camera_outdoor_sharp,
                              color: notifire.getwhite),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CamarasWebView_screen(),
                            ),
                          ),
                        )
                      : const SizedBox.shrink();
                },
              );
            },
          ),

          if (widget.fbprincipal)
          IconButton(
            icon: Icon(Icons.family_restroom_rounded, color: notifire.getwhite),
            onPressed: () => {
              dialogUsuariosFamiliares(context)
            }
          ),

          IconButton(
            icon: Icon(Icons.help_outline, color: notifire.getwhite),
            onPressed: () => _launchUrlManual(
                'https://novanetgroup.com/NovanetApp/Manuales/Index.html'),
          ),
          IconButton(
      icon: AnimatedBuilder(
        animation: Listenable.merge([_shakeAnimation, _pulseAnimation]),
        builder: (context, child) {
          return Transform.translate(
            offset: hasNotifications == true ?  _shakeAnimation.value * 8 : Offset.zero, // Shake principal
            child: ScaleTransition(
              scale: hasNotifications == true ?  _pulseAnimation : const AlwaysStoppedAnimation(1.0),
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: hasNotifications
                      ? [
                          BoxShadow(
                            color: hasNotifications == true ? Colors.red.withOpacity(0.4 * _pulseAnimation.value) : Colors.transparent,
                            blurRadius: 10 * _pulseAnimation.value,
                            spreadRadius: 2 * _pulseAnimation.value,
                          ),
                        ]
                      : null,
                ),
                child: _notificationIcon(hasNotifications),
              ),
            ),
          );
        },
      ),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const Notificationindex("Notificaciones")),
      ),
    ),
          IconButton(
            icon: Image.asset("images/user_outline.png",
                color: notifire.getwhite, scale: 20),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => Profile(fbprincipal: widget.fbprincipal)),
            ),
          ),
          const SizedBox(
            width: 10,
          ),
        ],
      ),
      backgroundColor: notifire.getprimerycolor,
      body: SingleChildScrollView(
        child: Column(
          children: [
            _buildHeader(height, width),
            _buildServiceSection(height, width),
            const PagosPage(),
          ],
        ),
      ),
    );
  }

Widget _notificationIcon(hasNotifications) {
    return ColorFiltered(
      colorFilter: ColorFilter.mode(
       hasNotifications == true ? notifire.isDark ? notifire.getdarkscolor : Colors.redAccent  : notifire.getprimerycolor , // Glow rojo
        BlendMode.srcIn,
      ),
      child: Image.asset(
        "images/notification.png",
        scale: 4,
      ),
    );
  }

  Widget _buildHeader(double height, double width) => Stack(
        children: [
          Image.asset("images/backphoto.png",
              fit: BoxFit.cover,
              color: notifire.getdarkscolor.withOpacity(0.5)),
          Column(
            children: [
              SizedBox(height: height / 40),
              _buildPaymentCard(
                  height,
                  width,
                  _pageController,
                  cuotas,
                  _currentPage,
                  (fn) => setState(() => _currentPage = fn),
                  _navigatePage),
              _buildIconButtons(height, width),
            ],
          ),
        ],
<<<<<<< Updated upstream
      );
=======
        const SizedBox(height: 16),
        if (_services.isEmpty)
          const HomeEmptyState(
              title: 'Todavía no hay servicios.',
              message: 'Aquí podrás consultar los detalles de tus servicios.'),
        if (_services.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: FocusCarousel(
                  itemCount: _services.length,
                  itemBuilder: (context, i, collapse) => HomeServiceCard(
                      key: ValueKey(
                          'service-${_services[i]['fcIDPrestamo']}-$i'),
                      service: _services[i],
                      collapse: _services.length > 1 ? collapse : null,
                      onLocation: () => _openGoogleMaps(
                          _services[i]['fcGeolocalizacion']?.toString())))),
      ]);
  Widget _help(HomeColors c) => Padding(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Estamos para ayudarte.', style: homeTitle(c, size: 28)),
        const SizedBox(height: 12),
        Text(
            'Comunícate con Novanet por WhatsApp, llámanos o consulta nuestras guías.',
            style: homeText(c, color: c.muted)),
        const SizedBox(height: 24),
        HomePanel(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              Text('Comunícate con Novanet', style: homeTitle(c, size: 20)),
              const SizedBox(height: 8),
              Text('Escríbenos para recibir ayuda con tu servicio o tus pagos.',
                  style: homeText(c, color: c.muted)),
              const SizedBox(height: 20),
              FilledButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => ChatSoporte(ticket: widget.chatTicket))),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('Chat con soporte'),
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF145798),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)))),
              const SizedBox(height: 12),
              FilledButton.icon(
                  onPressed: _openWhatsApp,
                  icon: Image.asset('images/wp.png', height: 24, width: 24),
                  label: Text('WhatsApp',
                      style: homeText(c,
                          weight: FontWeight.w700, color: Colors.white)),
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF128C4A),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)))),
              const SizedBox(height: 12),
              _buildCallButton(),
            ])),
        const SizedBox(height: 20),
        HomePanel(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              Text('Guías para tu servicio', style: homeTitle(c, size: 20)),
              const SizedBox(height: 8),
              Text('Encuentra instrucciones para usar la app y sus funciones.',
                  style: homeText(c, color: c.muted)),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                  onPressed: () => _launchUrlManual(
                      'https://novanetgroup.com/NovanetApp/Manuales/Index.html'),
                  icon: const HomeIcon(Icons.help_outline_rounded),
                  label: Text('Manual de ayuda',
                      style: homeText(c, weight: FontWeight.w600)),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: c.text,
                      side: BorderSide(color: c.border),
                      padding: const EdgeInsets.all(16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)))),
            ])),
      ]));
>>>>>>> Stashed changes

  Widget _buildPaymentCard(
      double height,
      double width,
      PageController _pageController,
      List cuotas,
      int _currentPage,
      Function(int) setState,
      Function(int) _navigatePage) {
    return Center(
      child: Container(
        height: height / 8, // Slightly taller for better content visibility
        width: width / 1.15, // Slightly narrower for a sleek look
        decoration: BoxDecoration(
          borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24)), // Softer, fully rounded corners
          gradient: LinearGradient(
            colors: [
              notifire.getorangeprimerycolor, // Coral start
              Color.fromARGB(255, 240, 120, 72), // Orange end
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              offset: Offset(4, 4),
              blurRadius: 10,
              spreadRadius: 1,
            ),
            BoxShadow(
              color: Colors.white.withOpacity(0.2),
              offset: Offset(-4, -4),
              blurRadius: 10,
              spreadRadius: 1,
            ),
          ], // Neumorphic shadow effect
        ),
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              onPageChanged: (index) {
                setState(index); // Actualiza el estado al deslizar
              },
              itemCount: cuotas.length,
              itemBuilder: (_, index) => _buildPaymentInfo(index, height),
              physics:
                  const BouncingScrollPhysics(), // Smooth, elastic scrolling
            ),
            if (_currentPage > 0)
              Positioned(
                left: 12,
                top: 0,
                bottom: 0,
                child: _buildNavigationButton(
                  icon: Icons.arrow_back_ios_new,
                  onPressed: () => _navigatePage(-1),
                  isLeft: true,
                ),
              ),
            if (_currentPage < cuotas.length - 1)
              Positioned(
                right: 12,
                top: 0,
                bottom: 0,
                child: _buildNavigationButton(
                  icon: Icons.arrow_forward_ios_rounded,
                  onPressed: () => _navigatePage(1),
                  isLeft: false,
                ),
              ),
            Positioned(
              bottom: 8,
              left: 0,
              right: 0,
              child: _buildPageIndicators(cuotas.length, _currentPage),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavigationButton({
    required IconData icon,
    required VoidCallback onPressed,
    required bool isLeft,
  }) {
    return SizedBox(
      width: 36,
      child: IconButton(
        icon: Icon(
          icon,
          color: Colors.white,
          size: 20,
        ),
        onPressed: onPressed,
        splashRadius: 20,
        padding: EdgeInsets.zero,
      ),
    );
  }

  Widget _buildPageIndicators(int itemCount, int currentPage) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        itemCount,
        (index) => AnimatedContainer(
          duration: Duration(milliseconds: 300),
          margin: EdgeInsets.symmetric(horizontal: 4),
          height: 8,
          width: currentPage == index ? 24 : 8,
          decoration: BoxDecoration(
            color: currentPage == index
                ? Colors.white
                : Colors.white.withOpacity(0.5),
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentInfo(int index, double height) {
    if (json2.isEmpty || index >= json2.length) {
      return const Center(child: Text('No hay datos disponibles'));
    }
    final hasAtraso = json2[index]['fcCuotasEnAtraso'] != '' &&
        json2[index]['fitotal_debe'] != 0.0;
    final currencySymbol = json2[index]['fiIDMoneda'] == 2 ? '\$' : 'L';
    final currencyFormat = NumberFormat.currency(
        locale: 'en', symbol: currencySymbol, decimalDigits: 2);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          hasAtraso
              ? 'Cuota a Pagar Servicio #${json2[index]["fcIDPrestamo"]}'
              : 'Cuota Mensual Servicio #${json2[index]["fcIDPrestamo"]}',
          style: TextStyle(
              color: Colors.white,
              fontSize: height / 50,
              fontFamily: 'Gilroy Medium'),
        ),
        Text(
          hasAtraso
              ? currencyFormat.format(json2[index]['fitotal_debe'])
              : currencyFormat.format(cuotas[index]),
          style: TextStyle(
              color: Colors.white,
              fontSize: height / 35,
              fontFamily: 'Gilroy Bold'),
        ),
        if (hasAtraso)
          Text(
            '${json2[index]['fcCuotasEnAtraso']}',
            style: TextStyle(
                color: Colors.white,
                fontSize: height / 60,
                fontFamily: 'Gilroy Medium'),
          )
        else if (json2[index]['fdFechaProximoPago'] != null)
          Text(
            'Próximo Pago: ${DateFormat('dd/MM/yyyy').format(DateTime.parse(json2[index]['fdFechaProximoPago']))}',
            style: TextStyle(
                color: Colors.white,
                fontSize: height / 60,
                fontFamily: 'Gilroy Medium'),
          ),
        SizedBox(height: height / 80),
      ],
    );
  }

  Widget _buildIconButtons(double height, double width) => Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: width / 38),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: notifire.getwhite,
              boxShadow: [
                BoxShadow(
                  color: notifire.getdarkscolor.withOpacity(0.3),
                  blurRadius: 5,
                  offset: const Offset(0, 0.75),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (widget.fbprincipal)
                  _buildIconButton(
                    "images/referir.png",
                    CustomStrings.referir,
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const referidos_Screen()),
                    ),
                    height,
                    width,
                  ),
                _buildIconButton(
                  "images/high-speed.png",
                  'Test',
                  () => _navigateOrShowToast(const WebviewTest_screen()),
                  height,
                  width,
                ),
                //  _buildIconButton(
                //   "images/high-speed.png",
                //   'Test',
                //   () => _navigateOrShowToast( HikvisionStreamWidget(rtspUrl: 'rtsp://716f898c7b71.entrypoint.cloud.wowza.com:1935/app-8F9K44lJ/304679fe_stream2',)),
                //   height,
                //   width,
                // ),
                _buildIconButton(
                  "images/apoyo.png",
                  'Comunícate',
                  () => _showWPDialog(context),
                  height,
                  width,
                ),
                _buildIconButton(
                  "images/caja.png",
                  CustomStrings.addservice,
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddServices_Screen(
                        'Servicios',
                        fbprincipal: widget.fbprincipal,
                        productoBuscado: '',
                      ),
                    ),
                  ),
                  height,
                  width,
                ),
                _buildIconButton(
                  "images/pagar.png",
                  CustomStrings.pay,
                  () => _handlePayment(),
                  height,
                  width,
                ),
              ],
            ),
          ),
        ),
      );

  Widget _buildIconButton(dynamic iconOrImage, String label, VoidCallback onTap,
          double height, double width) =>
      Flexible(
        child: Column(
          children: [
            GestureDetector(
              onTap: onTap,
              child: Container(
                height: height / 15,
                width: width / 7,
                decoration: BoxDecoration(
                  color: notifire.getprimerycolor,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                        color: Color.fromARGB(43, 0, 0, 0),
                        blurRadius: 15,
                        offset: Offset(0, 0.5),
                        spreadRadius: 0.12)
                  ],
                ),
                child: Center(
                  child: iconOrImage is IconData
                      ? Icon(iconOrImage,
                          color: notifire.isDark
                              ? const Color.fromARGB(190, 255, 255, 255)
                              : const Color(0xFFfaa61a),
                          size: height / 20)
                      : Image.asset(
                          iconOrImage,
                          color: notifire.isDark
                              ? const Color.fromARGB(190, 255, 255, 255)
                              : const Color(0xFFfaa61a),
                          height: height / 20,
                          width: height / 20,
                        ),
                ),
              ),
            ),
            SizedBox(height: height / 60),
            Text(label,
                style: TextStyle(
                    fontFamily: "Gilroy Bold",
                    color: notifire.getdarkscolor,
                    fontSize: height / 80)),
          ],
        ),
      );

  Widget _buildServiceSection(double height, double width) => Padding(
        padding: EdgeInsets.symmetric(horizontal: width / 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            
            PublicidadProductosWidget(
              titleColor: notifire.getdarkscolor,
              cardSize: 120,
              spacing: 12,
            ),
            SizedBox(height: height / 30),
            Text(CustomStrings.service,
                style: TextStyle(
                    fontFamily: "Gilroy Bold",
                    color: notifire.getdarkscolor,
                    fontSize: height / 40)),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: json2.length,
              itemBuilder: (_, index) =>
                  _buildServiceCard(index, height, width),
            ),
            SizedBox(height: height / 80),
          ],
        ),
      );

  Widget _buildServiceCard(int index, double height, double width) {
    List detalles;
    try {
      detalles = json.decode(json2[index]["Detalles"]) as List<dynamic>;
    } catch (e) {
      detalles = [];
      debugPrint('Error decoding Detalles: $e');
    }

    return Padding(
      padding: const EdgeInsets.symmetric(),
      child: Card(
        key: ValueKey(index),
        color: notifire.getbackcolor,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey.withOpacity(0.15), width: 1),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor:
                Colors.transparent, // Quita las barras de ExpansionTile
          ),
          child: ExpansionTile(
            initiallyExpanded: _isExpanded,
            onExpansionChanged: (expanded) =>
                setState(() => _isExpanded = expanded),
            tilePadding:
                EdgeInsets.symmetric(horizontal: width * 0.04, vertical: 8),
            childrenPadding: EdgeInsets.all(width * 0.04),
            iconColor: notifire.getdarkscolor,
            collapsedIconColor: notifire.getorangeprimerycolor,
            collapsedTextColor: notifire.getorangeprimerycolor,
            collapsedShape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: _buildServiceTitle(index, height, width)),
              ],
            ),
            children: [
              _buildServiceDetails(index, width),
              // Divider eliminado para quitar la barra
              _buildProductosSection(detalles, height, width),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServiceTitle(int index, double height, double width) => Padding(
        padding: EdgeInsets.symmetric(vertical: height * 0.003),
        child: Row(
          children: [
            Container(
              height: height * 0.05, // Reducido
              width: height * 0.05, // Reducido
              decoration: BoxDecoration(
                color: notifire.getprimerycolor.withOpacity(0.9),
                borderRadius:
                    BorderRadius.circular(8), // Bordes redondeados más suaves
              ),
              child: Icon(Icons.wifi,
                  color: notifire.getdarkscolor,
                  size: height * 0.025), // Tamaño reducido
            ),
            SizedBox(width: width * 0.02), // Espaciado reducido
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "${json2[index]["fcBarrio"].toString().capitalizeFirst!} \n#${json2[index]["fcIDPrestamo"]}",
                    style: TextStyle(
                      fontFamily: "Gilroy Bold",
                      color: notifire.getdarkscolor,
                      fontSize: height * 0.016, // Tamaño de fuente reducido
                    ),
                    maxLines: null,
                    overflow: TextOverflow.visible,
                  ),
                  SizedBox(height: height * 0.004), // Espaciado reducido
                  Text(
                    'Inicio: ${DateFormat('dd/MM/yyyy').format(DateTime.parse(json2[index]["fdFechaCreacionSolicitud"]))}',
                    style: TextStyle(
                      fontFamily: "Gilroy Medium",
                      color: notifire.getdarkscolor.withOpacity(0.7),
                      fontSize: height * 0.012, // Tamaño de fuente reducido
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: width * 0.015), // Espaciado reducido
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: json2[index]["fiEstadoServicio"] == 1
                        ? Colors.green.withOpacity(0.1)
                        : Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    json2[index]["fiEstadoServicio"] == 1
                        ? 'Activo'
                        : 'Inactivo',
                    style: TextStyle(
                      fontFamily: "Gilroy Bold",
                      color: json2[index]["fiEstadoServicio"] == 1
                          ? Colors.green
                          : Colors.red,
                      fontSize: height * 0.016,
                    ),
                  ),
                ),
                SizedBox(height: height * 0.005),
                GestureDetector(
                  onTap: () =>
                      _openGoogleMaps(json2[index]["fcGeolocalizacion"]),
                  child: Container(
                    width: height * 0.065,
                    height: height * 0.045,
                    decoration: BoxDecoration(
                      color: notifire.getorangeprimerycolor,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.location_on,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _buildServiceDetails(int index, double width) => Padding(
        padding: EdgeInsets.symmetric(horizontal: width * 0.015), // Reducido
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow("Plazo Seleccionado",
                json2[index]["fiPlazoSeleccionado"].toString()),
            SizedBox(height: 8), // Reducido
            _buildDetailRow(
                "Departamento", json2[index]["fcDepartamento"].toString()),
            SizedBox(height: 8), // Reducido
            _buildDetailRow(
                "Municipio", json2[index]["fcMunicipio"].toString()),
            SizedBox(height: 8), // Reducido
            _buildDetailRow("Barrio", json2[index]["fcBarrio"].toString()),
            SizedBox(height: 8), // Reducido
            _buildDetailRow("Dirección Exacta",
                json2[index]["fcDireccionDetallada"].toString().toUpperCase()),
          ],
        ),
      );

  Widget _buildDetailRow(String label, String value) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              "$label: ",
              style: TextStyle(
                fontFamily: "Gilroy Medium",
                color: notifire.getdarkscolor.withOpacity(0.6),
                fontSize: MediaQuery.of(context).size.height *
                    0.012, // Tamaño reducido
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontFamily: "Gilroy Medium",
                color: notifire.getdarkscolor,
                fontSize: MediaQuery.of(context).size.height *
                    0.012, // Tamaño reducido
              ),
              overflow: TextOverflow.visible,
              maxLines: null,
            ),
          ),
        ],
      );

  Widget _buildProductosSection(List detalles, double height, double width) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding:
                EdgeInsets.symmetric(horizontal: width * 0.015), // Reducido
            child: Text('Productos',
                style: TextStyle(
                    fontFamily: "Gilroy Medium",
                    color: notifire.getdarkscolor.withOpacity(0.6),
                    fontSize: height * 0.012)), // Tamaño reducido
          ),
          SizedBox(height: height * 0.008), // Espaciado reducido
          Wrap(
            spacing: width * 0.015,
            runSpacing: height * 0.008,
            children: List.generate(
              (detalles.length / 2).ceil(),
              (index) => _buildProductoRow(detalles, index, height, width),
            ),
          ),
        ],
      );

  Widget _buildProductoRow(
      List detalles, int index, double height, double width) {
    final firstIndex = index * 2;
    final secondIndex = firstIndex + 1;
    return Padding(
      padding: EdgeInsets.symmetric(
          vertical: height * 0.008, horizontal: width * 0.015), // Reducido
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
              child:
                  _buildProductoItem(detalles[firstIndex]["fcProducto"] ?? '')),
          SizedBox(width: width * 0.015), // Espaciado reducido
          Expanded(
              child: secondIndex < detalles.length
                  ? _buildProductoItem(
                      detalles[secondIndex]["fcProducto"] ?? '')
                  : Container()),
        ],
      ),
    );
  }

  Widget _buildProductoItem(String producto) => Row(
        children: [
          Icon(Icons.arrow_forward_ios_rounded,
              color: notifire.getdarkscolor.withOpacity(0.6),
              size: 9), // Tamaño reducido
          SizedBox(
              width: MediaQuery.of(context).size.width *
                  0.015), // Espaciado reducido
          Expanded(
            child: Text(
              producto,
              style: TextStyle(
                  fontFamily: "Gilroy Medium",
                  color: notifire.getdarkscolor.withOpacity(0.6),
                  fontSize: MediaQuery.of(context).size.height *
                      0.012, // Tamaño reducido
                  letterSpacing: 1.2),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );

  Future<void> _showWPDialog(BuildContext context) async {
    await showDialog(
      context: context,
<<<<<<< Updated upstream
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: SingleChildScrollView(
          child: Container(
            decoration: BoxDecoration(
              color: notifire.getbackcolor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: notifire.getdarkscolor.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            margin: const EdgeInsets.all(15),
            padding: const EdgeInsets.all(20),
=======
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Encabezado: ícono + cerrar
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: _kContactCream,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.headset_mic_outlined,
                          size: 24,
                          color: _kContactIcon,
                        ),
                      ),
                    ),
                    Material(
                      color: _kContactLightGray,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.pop(dialogContext),
                        child: const SizedBox(
                          width: 40,
                          height: 40,
                          child: Center(
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: _kContactGray,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Título y descripción
                Text(
                  'Opciones de contacto',
                  style: GoogleFonts.manrope(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                    color: _kContactDark,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Elige cómo quieres comunicarte con nosotros.',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                    color: _kContactGray,
                  ),
                ),
                const SizedBox(height: 24),

                // WhatsApp: misma acción que antes (_buildWPButton con 'WHATSAPP')
                _buildWPButton('WHATSAPP', 'WHATSAPP'),
                const SizedBox(height: 12),
                // Llamar: misma acción que _buildCallButton
                _ContactOptionCard(
                  icon: const Icon(
                    Icons.phone_outlined,
                    size: 22,
                    color: _kContactDark,
                  ),
                  title: 'Llamar',
                  subtitle: 'Llámanos al +504 2504-6682',
                  subtitleColor: _kContactBrown,
                  gradient: const LinearGradient(
                    begin: Alignment(0.966, -0.259),
                    end: Alignment(-0.966, 0.259),
                    colors: [_kContactYellow, _kContactOrange],
                    stops: [0.1749, 0.8251],
                  ),
                  onTap: () =>
                      _makePhoneCall('+50425046682'), // Prefijo internacional agregado
                ),
                const SizedBox(height: 24),

                // Cancelar
                SizedBox(
                  height: 44,
                  child: TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    style: TextButton.styleFrom(
                      foregroundColor: _kContactGray,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Cancelar',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _kContactGray,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWPButton(String label, String option) => _ContactOptionCard(
        onTap: () async {
          if (option == 'WHATSAPP') {
            if (!await launchUrl(Uri.parse(
                'https://api.whatsapp.com/send/?phone=50489081273&text&type=phone_number&app_absent=0'))) {
              throw Exception(
                  'Could not launch https://api.whatsapp.com/send/?phone=50489081273&text&type=phone_number&app_absent=0');
            }
          } else {
            widget.fbprincipal
                ? _showWPDialogNumeroTexto(context, option)
                : _showWPDialogNumero(context, option);
          }
        },
        icon: option == 'WHATSAPP'
            ? Image.asset('images/wp.png', height: 22, width: 22)
            : const Icon(
                Icons.support_agent_outlined,
                size: 22,
                color: _kContactDark,
              ),
        title: option == 'WHATSAPP'
            ? 'WhatsApp'
            : label[0] + label.substring(1).toLowerCase(),
        subtitle: option == 'WHATSAPP'
            ? 'Escríbenos por WhatsApp'
            : 'Escríbenos para recibir ayuda',
        subtitleColor: _kContactGray,
        backgroundColor: _kContactLightGray,
      );

  Future<void> dialogUsuariosFamiliares(BuildContext context) async {
    // Misma estética que el diálogo "Opciones de contacto" (_showWPDialog)
    await showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
>>>>>>> Stashed changes
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
<<<<<<< Updated upstream
=======
                // Encabezado: ícono + cerrar
>>>>>>> Stashed changes
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
<<<<<<< Updated upstream
                    Text(
                      'Opciones de Contacto',
                      style: TextStyle(
                        fontFamily: 'Gilroy Bold',
                        fontSize: 18,
                        color: notifire.getdarkscolor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // _buildWPButton('SOPORTE TÉCNICO', 'SOPORTE'),
                // const SizedBox(height: 12),
                // _buildWPButton('SOPORTE PAGOS', 'PAGOS'),
                // const SizedBox(height: 12),
                // _buildWPButton('CONTRATAR', 'CONTRATAR'),
                _buildWPButton('WHATSAPP', 'WHATSAPP'),

                const SizedBox(height: 12),
                _buildCallButton(),
                // const SizedBox(height: 12),
                // _buildChatButton()
                Align(
                  alignment: Alignment.center,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'Cancelar',
                      style: TextStyle(
                        color: notifire.getorangeprimerycolor,
                        fontFamily: 'Gilroy Medium',
                        fontSize: height * 0.016,
=======
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: _kContactCream,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.group_outlined,
                          size: 24,
                          color: _kContactIcon,
                        ),
                      ),
                    ),
                    Material(
                      color: _kContactLightGray,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.pop(dialogContext),
                        child: const SizedBox(
                          width: 40,
                          height: 40,
                          child: Center(
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: _kContactGray,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Título y descripción
                Text(
                  'Usuarios familiares',
                  style: GoogleFonts.manrope(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                    color: _kContactDark,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Elige cómo quieres gestionar tus usuarios familiares.',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                    color: _kContactGray,
                  ),
                ),
                const SizedBox(height: 24),

                // Comparte con familiar: genera un código QR
                _ContactOptionCard(
                  icon: const Icon(
                    Icons.qr_code_rounded,
                    size: 22,
                    color: _kContactDark,
                  ),
                  title: 'Comparte con familiar',
                  subtitle: 'Genera un código QR para invitar',
                  subtitleColor: _kContactGray,
                  backgroundColor: _kContactLightGray,
                  onTap: () {
                    Navigator.pop(dialogContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const QrCodeGenerator(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                // Ver usuarios familiares
                _ContactOptionCard(
                  icon: const Icon(
                    Icons.people_alt_outlined,
                    size: 22,
                    color: _kContactDark,
                  ),
                  title: 'Ver usuarios familiares',
                  subtitle: 'Consulta y administra tus familiares',
                  subtitleColor: _kContactBrown,
                  gradient: const LinearGradient(
                    begin: Alignment(0.966, -0.259),
                    end: Alignment(-0.966, 0.259),
                    colors: [_kContactYellow, _kContactOrange],
                    stops: [0.1749, 0.8251],
                  ),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => usuarios_Screen(
                          fbprincipal: widget.fbprincipal,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),

                // Cancelar
                SizedBox(
                  height: 44,
                  child: TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    style: TextButton.styleFrom(
                      foregroundColor: _kContactGray,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Cancelar',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _kContactGray,
>>>>>>> Stashed changes
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

<<<<<<< Updated upstream
  Widget _buildWPButton(String label, String option) => GestureDetector(
        onTap: ()async => {

            if (option == 'WHATSAPP'){
              if (!await launchUrl(
                      Uri.parse('https://api.whatsapp.com/send/?phone=50489081273&text&type=phone_number&app_absent=0'))) {
                    throw Exception(
                        'Could not launch https://api.whatsapp.com/send/?phone=50489081273&text&type=phone_number&app_absent=0')
                  }
            }
            else{
              widget.fbprincipal
              ? _showWPDialogNumeroTexto(context, option)
              : _showWPDialogNumero(context, option),
            }
     
        },
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset('images/wp.png', height: 24, width: 24),
              const SizedBox(width: 12),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'Gilroy Bold',
                      fontSize: 16)),
            ],
          ),
        ),
      );


Future<void> dialogUsuariosFamiliares(BuildContext context) async {
  // Obtener el tamaño de la pantalla para hacerlo responsivo
  final screenSize = MediaQuery.of(context).size;
  final screenHeight = screenSize.height;
  final screenWidth = screenSize.width;
  
  // Determinar si es dispositivo móvil o tablet/escritorio
  final bool isMobile = screenWidth < 600;
  final bool isTablet = screenWidth >= 600 && screenWidth < 1200;
  
  await showDialog(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 20 : screenWidth * 0.2,
        vertical: 24,
      ),
      child: SingleChildScrollView(
        child: Container(
          width: isMobile ? double.infinity : (isTablet ? 500 : 600),
          decoration: BoxDecoration(
            color: notifire.getbackcolor,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: notifire.getdarkscolor.withOpacity(0.15),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          margin: const EdgeInsets.all(15),
          padding: EdgeInsets.all(isMobile ? 20 : 25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Título con icono decorativo opcional
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Espacio vacío para equilibrar el icono de cierre (opcional)
                  const SizedBox(width: 24),
                  
                  Text(
                    'Usuarios Familiares',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Gilroy Bold',
                      fontSize: isMobile ? 18 : (isTablet ? 22 : 24),
                      color: notifire.getdarkscolor,
                    ),
                  ),
                  
                  // Botón de cierre rápido (opcional pero recomendado para UX)
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close,
                      color: notifire.getdarkscolor.withOpacity(0.5),
                      size: isMobile ? 20 : 24,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              
              const SizedBox(height: 20),
              
              // Botones con altura responsiva
              buildButtonUsuarios(
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => QrCodeGenerator(),
                  ),
                ), 
                'Comparte con Familiar', 
                Icon(
                  Icons.qr_code, 
                  color: Colors.white, 
                  size: isMobile ? 24 : 28,
                ),
                isMobile: isMobile,
                screenHeight: screenHeight,
              ),
              
              const SizedBox(height: 16),
              
              buildButtonUsuarios(
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => usuarios_Screen(
                      fbprincipal: widget.fbprincipal,
                    ),
                  ),
                ), 
                'Ver Usuarios Familiares', 
                Icon(
                  Icons.people_alt_outlined, 
                  color: Colors.white, 
                  size: isMobile ? 24 : 28,
                ),
                isMobile: isMobile,
                screenHeight: screenHeight,
              ),
              
              const SizedBox(height: 20),
              
              // Botón Cancelar mejorado
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 20 : 30,
                      vertical: isMobile ? 12 : 15,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'Cancelar',
                    style: TextStyle(
                      color: notifire.getorangeprimerycolor,
                      fontFamily: 'Gilroy Medium',
                      fontSize: isMobile ? 14 : (screenHeight * 0.018),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// Función auxiliar mejorada para los botones
Widget buildButtonUsuarios(
  VoidCallback onPressed,
  String text,
  Icon icon, {
  required bool isMobile,
  required double screenHeight,
}) {
  return ElevatedButton(
    onPressed: onPressed,
    style: ElevatedButton.styleFrom(
      backgroundColor: notifire.getorangeprimerycolor,
      foregroundColor: Colors.white,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 24,
        vertical: isMobile ? 14 : screenHeight * 0.018,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      elevation: 2,
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        icon,
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Gilroy SemiBold',
              fontSize: isMobile ? 14 : 16,
              color: Colors.white,
            ),
          ),
        ),
        // Espacio para equilibrar el icono (opcional)
        const SizedBox(width: 24),
      ],
    ),
  );
}

=======
>>>>>>> Stashed changes
  Widget _buildCallButton() => GestureDetector(
        onTap: () =>
            _makePhoneCall('+50425046682'), // Prefijo internacional agregado
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.phone, color: Colors.white, size: 24),
              SizedBox(width: 12),
              Text(
                'LLAMAR',
                style: TextStyle(
                    color: Colors.white,
                    fontFamily: 'Gilroy Bold',
                    fontSize: 16),
              ),
            ],
          ),
        ),
      );

      
  Widget _buildChatButton() => GestureDetector(
        onTap: () async {
          // Inicializamos SignalR después de un login exitoso
          ChatSignalRService chatSignalRService =
              ChatSignalRService("https://ptdto.com/ChatOrion/chathub");
          //ChatSignalRService chatSignalRService = ChatSignalRService("http://172.20.2.214:5035/chathub");

          // Llamamos al método de inicialización de SignalR
          await chatSignalRService.init();

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  ChatScreen(chatSignalRService: chatSignalRService),
            ),
          );
        },
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.build_circle_outlined, color: Colors.white, size: 24),
              SizedBox(width: 12),
              Text(
                'CHAT SOPORTE',
                style: TextStyle(
                    color: Colors.white,
                    fontFamily: 'Gilroy Bold',
                    fontSize: 16),
              ),
            ],
          ),
        ),
      );

  Future<void> _showWPDialogNumeroTexto(
      BuildContext context, String opcion) async {
    final textoController = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => _buildTextDialog(
          textoController, opcion, 'Ingrese un comentario', () {
        if (textoController.text.isEmpty) {
          _showWarningToast('Necesita ingresar un comentario');
          return;
        }
        _launchUrl(opcion, textoController.text);
        Navigator.pop(context);
      }),
    );
  }

  Future<void> _showWPDialogNumero(BuildContext context, String opcion) async {
    final numeroController = TextEditingController();
    final textoController = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) =>
          _buildNumberTextDialog(numeroController, textoController, opcion, () {
        final numero = numeroController.text;
        final texto = textoController.text;
        if (numero.isEmpty) {
          _showWarningToast('Ingrese un número de teléfono');
          return;
        }
        if (numero.length != 8) {
          _showWarningToast('Son necesarios 8 dígitos');
          return;
        }
        if (texto.isEmpty) {
          _showWarningToast('Necesita ingresar un comentario');
          return;
        }
        _launchUrlSecundario(opcion, numero, texto);
        Navigator.pop(context);
      }),
    );
  }

  Widget _buildTextDialog(TextEditingController controller, String opcion,
          String title, VoidCallback onConfirm) =>
      Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
              color: notifire.getbackcolor,
              borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.all(15),
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  style: const TextStyle(
                      color: Colors.black,
                      fontFamily: 'Gilroy Bold',
                      fontSize: 16)),
              const SizedBox(height: 15),
              SizedBox(
                height: 200,
                child: TextField(
                  controller: controller,
                  decoration: _inputDecoration('Comentario'),
                  keyboardType: TextInputType.multiline,
                  maxLines: null,
                  textAlignVertical: TextAlignVertical.top,
                ),
              ),
              const SizedBox(height: 15),
              GestureDetector(
                onTap: onConfirm,
                child: Custombutton.button(notifire.getorangeprimerycolor,
                    'Confirmar', MediaQuery.of(context).size.width / 2),
              ),
            ],
          ),
        ),
      );

  Widget _buildNumberTextDialog(
          TextEditingController numeroController,
          TextEditingController textoController,
          String opcion,
          VoidCallback onConfirm) =>
      Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
              color: notifire.getbackcolor,
              borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.all(15),
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                  'Ingrese el número de teléfono al cual desea se le contacte',
                  style: TextStyle(
                      color: Colors.black,
                      fontFamily: 'Gilroy Bold',
                      fontSize: 16)),
              const SizedBox(height: 15),
              TextField(
                controller: numeroController,
                maxLength: 8,
                decoration: _inputDecoration('Número de teléfono'),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 15),
              SizedBox(
                height: 200,
                child: TextField(
                  controller: textoController,
                  decoration: _inputDecoration('Comentario'),
                  keyboardType: TextInputType.multiline,
                  maxLines: null,
                  textAlignVertical: TextAlignVertical.top,
                ),
              ),
              const SizedBox(height: 15),
              GestureDetector(
                onTap: onConfirm,
                child: Custombutton.button(notifire.getorangeprimerycolor,
                    'Confirmar', MediaQuery.of(context).size.width / 2),
              ),
            ],
          ),
        ),
      );

  InputDecoration _inputDecoration(String hint) => InputDecoration(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        hintText: hint,
      );

  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await launchUrl(phoneUri)) {
      await launchUrl(phoneUri);
    } else {
      CherryToast.error(
        backgroundColor: notifire.getbackcolor,
        title: Text(
          'No se pudo abrir el marcador telefónico',
          style: TextStyle(color: notifire.getdarkscolor),
        ),
      ).show(context);
    }
  }

  Future<void> _launchUrl(String opcion, String comentario) async {
    final prefs = await SharedPreferences.getInstance();
    final fcNumeroTelefono = prefs.getString("fcTelefono") ?? '';
    final uri = Uri.parse('https://srv2.rob.chat/REST_API/Tickets/Nuevo/');
    final headers = {
      'key': '8cbea7517da189fdcd89ff68dac8e67c',
      'Content-Type': 'application/json'
    };
    final body = jsonEncode({
      'key': '8cbea7517da189fdcd89ff68dac8e67c',
      'grupo': opcion,
      'telefono': '504$fcNumeroTelefono',
      'texto':
          'Hola tu referencia es %Ticket%, dentro de un momento un agente te contactará.',
      'pushId': '15',
      'token': 'RC15',
      'variables': {'comentario': comentario},
    });

    _showLoadingDialog();
    try {
      final response = await http.post(uri, body: body, headers: headers);
      Navigator.of(context, rootNavigator: true).pop();
      if (response.statusCode == 200) {
        _showSuccessDialog();
      } else {
        CherryToast.error(
          backgroundColor: notifire.getbackcolor,
          title: Text(
            'Error al enviar el mensaje: ${response.statusCode}',
            style: TextStyle(color: notifire.getdarkscolor),
          ),
        ).show(context);
      }
    } catch (e) {
      Navigator.of(context, rootNavigator: true).pop();
      CherryToast.error(
        backgroundColor: notifire.getbackcolor,
        title: Text(
          'Error de conexión: $e',
          style: TextStyle(color: notifire.getdarkscolor),
        ),
      ).show(context);
      debugPrint('Error in _launchUrl: $e');
    }
  }

  Future<void> _launchUrlSecundario(
      String opcion, String numero, String comentario) async {
    final prefs = await SharedPreferences.getInstance();
    final fcIdentidad = prefs.getString("fcIdentidad") ?? '';
    final uri = Uri.parse('https://srv2.rob.chat/REST_API/Tickets/Nuevo/');
    final headers = {
      'key': '8cbea7517da189fdcd89ff68dac8e67c',
      'Content-Type': 'application/json'
    };
    final body = jsonEncode({
      'key': '8cbea7517da189fdcd89ff68dac8e67c',
      'grupo': opcion,
      'telefono': '504$numero',
      'pushId': '15',
      'token': 'RC15',
      'texto':
          'Hola tu referencia es %Ticket%, dentro de un momento un agente te contactará.',
      'variables': {
        'identidad': fcIdentidad,
        'nombre_completo': fcNombreUsuario,
        'comentario': comentario
      },
    });

    _showLoadingDialog();
    try {
      final response = await http.post(uri, body: body, headers: headers);
      Navigator.of(context, rootNavigator: true).pop();
      if (response.statusCode == 200) {
        _showSuccessDialog();
      } else {
        CherryToast.error(
          backgroundColor: notifire.getbackcolor,
          title: Text(
            'Error al enviar el mensaje: ${response.statusCode}',
            style: TextStyle(color: notifire.getdarkscolor),
          ),
        ).show(context);
      }
    } catch (e) {
      Navigator.of(context, rootNavigator: true).pop();
      CherryToast.error(
        backgroundColor: notifire.getbackcolor,
        title: Text(
          'Error de conexión: $e',
          style: TextStyle(color: notifire.getdarkscolor),
        ),
      ).show(context);
      debugPrint('Error in _launchUrlSecundario: $e');
    }
  }

  void _showLoadingDialog() => showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => Center(
            child: CircularProgressIndicator(
                color: notifire.getorangeprimerycolor)),
      );

  void _showSuccessDialog() => showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: Row(children: const [
            Icon(Icons.check_circle_outline, color: Colors.green, size: 30),
            SizedBox(width: 10),
            Text('¡Éxito!')
          ]),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Text(
                  'El ticket se generó correctamente. Nuestro equipo se pondrá en contacto contigo en breve.',
                  textAlign: TextAlign.center),
              SizedBox(height: 20),
              Icon(Icons.verified, color: Colors.green, size: 80),
            ],
          ),
          actions: [
            Center(
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                    backgroundColor: notifire.getorangeprimerycolor,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10))),
                child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    child: Text('OK',
                        style: TextStyle(fontSize: 16, color: Colors.white))),
              ),
            ),
          ],
        ),
      );

  void _showWarningToast(String message) => CherryToast.warning(
        backgroundColor: notifire.getbackcolor,
        title: Text(message,
            style: TextStyle(color: notifire.getdarkscolor),
            textAlign: TextAlign.start),
        borderRadius: 5,
      ).show(context);

  void _navigateOrShowToast(Widget page) {
    if (fcLlaveUnica.isEmpty) {
      _showWarningToast('Aún no cuentas con esta opción');
    } else {
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    }
  }

  void _handlePayment() {
    if (fcLlaveUnica.isEmpty) {
      _showWarningToast('Aún no cuentas con esta opción');
    } else {
      DialogPago(context, notifire, fcLlaveUnica);
    }
  }

  Future<void> _launchUrlManual(String url) async {
    final uri = Uri.parse(url);
    if (await launchUrl(uri)) {
      await launchUrl(uri);
    } else {
      CherryToast.error(
        backgroundColor: notifire.getbackcolor,
        title: Text(
          'No se pudo abrir el enlace: $url',
          style: TextStyle(color: notifire.getdarkscolor),
        ),
      ).show(context);
    }
  }

  Future<void> _openGoogleMaps(String? geolocalizacion) async {
    if (geolocalizacion == null || geolocalizacion.isEmpty) {
      CherryToast.error(
        backgroundColor: notifire.getbackcolor,
        title: Text(
          'No hay geolocalización disponible',
          style: TextStyle(color: notifire.getdarkscolor),
        ),
      ).show(context);
      return;
    }

    final coords = geolocalizacion.split(',');
    if (coords.length != 2) {
      CherryToast.error(
        backgroundColor: notifire.getbackcolor,
        title: Text(
          'Formato de geolocalización inválido',
          style: TextStyle(color: notifire.getdarkscolor),
        ),
      ).show(context);
      return;
    }

    final lat = coords[0].trim();
    final lng = coords[1].trim();
    final googleMapsUri =
        Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');

    if (await launchUrl(googleMapsUri)) {
      await launchUrl(googleMapsUri, mode: LaunchMode.externalApplication);
    } else {
      CherryToast.error(
        backgroundColor: notifire.getbackcolor,
        title: Text(
          'No se pudo abrir Google Maps',
          style: TextStyle(color: notifire.getdarkscolor),
        ),
      ).show(context);
    }
  }

  Future<void> _launchTest() async {
    if (!await launchUrl(
        Uri.parse('https://www.fast.com/es/'))) {
      throw Exception(
          'Could not launch https://www.fast.com/es/');
    }
  }

  Future<void> _launchPago(fcLlaveUnica) async {
    if (!await launchUrl(
        Uri.parse('https://ppos.novanetgroup.com/PagoCuotav2?id=$fcLlaveUnica'))) {
      throw Exception(
          'Could not launch https://ppos.novanetgroup.com/PagoCuotav2?id=$fcLlaveUnica');
    }
  }
}