import '../screens/chat_soporte.dart';
import 'home_reference_icons.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cherry_toast/cherry_toast.dart';
import 'package:app_cliente_novanet/screens/tuya_auth_screen.dart';
import 'package:app_cliente_novanet/screens/monitoreo_camarasscreen.dart';
import 'package:app_cliente_novanet/screens/publicidad_productos_widget.dart';
import 'package:app_cliente_novanet/screens/qrgenerator.dart';
import 'package:app_cliente_novanet/screens/users_screen.dart';
import 'package:app_cliente_novanet/screens/pagoshome.dart';
import 'package:app_cliente_novanet/screens/referidos_screen.dart';
import 'package:app_cliente_novanet/screens/services_screen.dart';
import 'package:app_cliente_novanet/screens/speed_test_screen.dart';
import 'package:app_cliente_novanet/utils/button.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:app_cliente_novanet/profile/profile.dart';
import 'package:app_cliente_novanet/screens/dialogPagoWidget.dart';
import 'package:google_fonts/google_fonts.dart';
import 'notifications.dart';
import 'home_components.dart';
import 'home_reference_widgets.dart';
import '../widgets/focus_carousel.dart';

class Home extends StatefulWidget {
  final bool fbprincipal;
  final String? chatTicket;
  const Home({Key? key, required this.fbprincipal, this.chatTicket}) : super(key: key);
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late ColorNotifire notifire;
  String fcNombreUsuario = '';
  String fcLlaveUnica = '';
  List<Map<String, dynamic>> _services = [];
  final _scroll = ScrollController();
  bool _cameraAccess = false;
  bool _loading = true;
  bool _loadError = false;
  int _tab = 0;
  bool _headerScrolled = false;

  void _updateHeader() {
    final scrolled = _scroll.hasClients && _scroll.offset > 1;
    if (scrolled != _headerScrolled) setState(() => _headerScrolled = scrolled);
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_updateHeader);
    _loadData();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _loadError = false;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final services = homeList(prefs.getString('datalogin[1]') ?? '[]');
      if (!mounted) return;
      setState(() {
        fcNombreUsuario = (prefs.getString('fcNombreUsuario') ?? '')
            .trim()
            .split(RegExp(r'\s+'))
            .first;
        fcLlaveUnica = prefs.getString('fcLlaveUnica') ?? '';
        _cameraAccess = prefs.getString('fbAccesoCamaras') == 'true';
        _services = services;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadError = true;
          _loading = false;
        });
      }
    }
  }

  void _selectTab(int tab) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _tab = tab);
  }

  void _testConnection() => Navigator.push(
      context, MaterialPageRoute(builder: (_) => const SpeedTestScreen()));
  @override
  Widget build(BuildContext context) {
    notifire = context.watch<ColorNotifire>();
    final c = HomeColors.of(context);
    return PopScope(
      canPop: false,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: HomeColors.navy,
            systemNavigationBarIconBrightness: Brightness.light),
        child: Scaffold(
          backgroundColor: HomeColors.navy,
          bottomNavigationBar: ColoredBox(
              color: c.background,
              child:
                  HomeMainNavigation(selected: _tab, onSelected: _selectTab)),
          body: DecoratedBox(
              decoration: BoxDecoration(
                  color: HomeColors.navy,
                  gradient: _tab == 0 && !_headerScrolled
                      ? homeHeaderGradient
                      : null),
              child: SafeArea(
                  bottom: false,
                  child: ColoredBox(
                      color: c.background,
                      child: Stack(children: [
                        NotificationListener<ScrollNotification>(
                            onNotification: (n) {
                              if (n.depth == 0 &&
                                  n.metrics.axis == Axis.vertical) {
                                final scrolled = n.metrics.pixels > 0;
                                if (_headerScrolled != scrolled) {
                                  setState(() => _headerScrolled = scrolled);
                                }
                              }
                              return false;
                            },
                            child: SingleChildScrollView(
                                controller: _scroll,
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      DecoratedBox(
                                          key: const ValueKey(
                                              'home-top-backdrop'),
                                          decoration: BoxDecoration(
                                              gradient: _tab == 0
                                                  ? homeHeaderGradient
                                                  : null),
                                          child: Visibility(
                                              visible: false,
                                              maintainState: true,
                                              maintainAnimation: true,
                                              maintainSize: true,
                                              child: _header(c,
                                                  placeholder: true))),
                                      _content(c),
                                    ]))),
                        Align(
                            alignment: Alignment.topCenter, child: _header(c)),
                      ])))),
        ),
      ),
    );
  }

  Widget _header(HomeColors c, {bool placeholder = false}) {
    final notification = _services.any((s) =>
        s['fbNotificaciones'] == true ||
        s['fbNotificaciones']?.toString() == 'true');
    final buttons = <Widget>[
      if (_cameraAccess)
        _utility(
            'Cámaras',
            Icons.camera_outdoor_outlined,
            () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const CamarasWebView_screen()))),
      if (widget.fbprincipal)
        _utility('Usuarios familiares', Icons.people_outline_rounded,
            () => dialogUsuariosFamiliares(context)),
      _utility(
          'Manual de ayuda',
          Icons.help_outline_rounded,
          () => _launchUrlManual(
              'https://novanetgroup.com/NovanetApp/Manuales/Index.html')),
      _utility(
          notification ? 'Notificaciones nuevas' : 'Notificaciones',
          Icons.notifications_none_rounded,
          () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const Notificationindex('Notificaciones'))),
          badge: notification),
      _utility(
          'Perfil',
          Icons.person_outline_rounded,
          () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => Profile(fbprincipal: widget.fbprincipal)))),
    ];
    return TweenAnimationBuilder<double>(
        tween: Tween(end: _tab != 0 || _headerScrolled ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeInOutCubic,
        builder: (context, blend, child) => ClipRRect(
            key: placeholder ? null : const ValueKey('home-header-clip'),
            borderRadius:
                BorderRadius.vertical(bottom: Radius.circular(30 * blend)),
            child: Container(
                key: placeholder ? null : const ValueKey('home-header'),
                width: double.infinity,
                decoration: BoxDecoration(
                    color: blend == 1 ? HomeColors.navy : Colors.transparent,
                    gradient: LinearGradient(
                        begin: homeHeaderGradient.begin,
                        end: homeHeaderGradient.end,
                        stops: homeHeaderGradient.stops,
                        colors: homeHeaderGradient.colors
                            .map((color) =>
                                Color.lerp(color, HomeColors.navy, blend)!)
                            .toList())),
                child: child)),
        child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
                  child: LayoutBuilder(builder: (context, box) {
                    final brand = Text(placeholder ? '' : 'novanet',
                        style: homeTitle(c, size: 25, color: Colors.white)
                            .copyWith(letterSpacing: -1));
                    if (box.maxWidth >= buttons.length * 44 + 120 &&
                        MediaQuery.textScalerOf(context).scale(1) <= 1.25) {
                      return Row(children: [
                        Expanded(child: brand),
                        const SizedBox(width: 8),
                        ...buttons.map((button) => placeholder
                            ? const SizedBox(width: 44, height: 44)
                            : button)
                      ]);
                    }
                    return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          brand,
                          const SizedBox(height: 12),
                          Align(
                              alignment: Alignment.centerRight,
                              child: Wrap(
                                  children: buttons
                                      .map((button) => placeholder
                                          ? const SizedBox(
                                              width: 44, height: 44)
                                          : button)
                                      .toList()))
                        ]);
                  })),
            )));
  }

  Widget _utility(String label, IconData icon, VoidCallback tap,
          {bool badge = false}) =>
      SizedBox(
          width: 44,
          height: 44,
          child: IconButton(
              tooltip: label,
              onPressed: tap,
              color: Colors.white,
              icon: Stack(clipBehavior: Clip.none, children: [
                HomeIcon(icon, size: 23),
                if (badge)
                  Positioned(
                      right: -1,
                      top: 0,
                      child: Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                              color: HomeColors.orange,
                              shape: BoxShape.circle))),
              ])));

  Widget _content(HomeColors c) {
    if (_tab == 3) return _help(c);
    if (_loading) {
      return const Padding(
          padding: EdgeInsets.all(32),
          child: Center(
              child: CircularProgressIndicator(color: HomeColors.orange)));
    }
    if (_loadError) {
      return Padding(
          padding: const EdgeInsets.all(20),
          child: HomeEmptyState(
              title: 'No pudimos cargar tu cuenta.',
              message: 'Vuelve a intentarlo para consultar tus servicios.',
              onRetry: _loadData));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_tab == 0) HomeConnectionHero(onManage: () => _selectTab(1)),
      ColoredBox(
          color: c.background,
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
                      child: LayoutBuilder(builder: (context, box) {
                        final wide = box.maxWidth >= 760 &&
                            MediaQuery.textScalerOf(context).scale(1) <= 1.3;
                        final summary = HomePaymentSummary(
                            services: _services, onPay: _handlePayment);
                        final actions = HomeActionTray(actions: [
                          if (widget.fbprincipal)
                            HomeAction(
                                'Referidos',
                                Icons.people_outline_rounded,
                                () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            const referidos_Screen()))),
                          HomeAction(
                              'Test', Icons.speed_rounded, _testConnection),
                          HomeAction('Comunícate', Icons.headset_mic_outlined,
                              () => _showWPDialog(context)),
                          HomeAction(
                              'Servicios',
                              Icons.inventory_2_outlined,
                              () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => AddServices_Screen(
                                          'Servicios',
                                          fbprincipal: widget.fbprincipal,
                                          productoBuscado: '')))),
                          HomeAction(
                              'Pagar', Icons.payments_outlined, _handlePayment,
                              primary: true),
                        ]);
                        final smart = HomeSmartAccess(
                            onTap: () => Navigator.pushNamed(
                                context, TuyaAuthScreen.routeName));
                        final services = _serviceSection(c);
                        return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_tab == 0) ...[
                                if (wide)
                                  Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(child: summary),
                                        const SizedBox(width: 24),
                                        Expanded(
                                            child: Column(children: [
                                          actions,
                                          const SizedBox(height: 24),
                                          smart
                                        ]))
                                      ])
                                else ...[
                                  summary,
                                  const SizedBox(height: 24),
                                  actions,
                                  const SizedBox(height: 24),
                                  smart
                                ],
                                const SizedBox(height: 28),
                                PublicidadProductosWidget(
                                    title: 'Conecta con algo nuevo',
                                    fbprincipal: widget.fbprincipal),
                                const SizedBox(height: 28),
                              ],
                              if (_tab == 1) ...[
                                HomeNetworkBanner(services: _services),
                                const SizedBox(height: 28)
                              ],
                              if (_tab == 2) ...[
                                summary,
                                const SizedBox(height: 28)
                              ],
                              if (_tab != 2 && wide)
                                Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: services),
                                      const SizedBox(width: 24),
                                      const Expanded(child: PagosPage())
                                    ])
                              else ...[
                                if (_tab != 2) ...[
                                  services,
                                  const SizedBox(height: 28)
                                ],
                                const PagosPage()
                              ],
                            ]);
                      }))))),
    ]);
  }

  Widget _serviceSection(HomeColors c) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        HomeSectionHeading(
            title: 'Mis servicios',
            onViewAll: _tab == 0 ? () => _selectTab(1) : null),
        if (_tab == 1) ...[
          const SizedBox(height: 8),
          Text('Todo lo que te conecta, en un solo lugar.',
              style: homeText(c, color: c.muted))
        ],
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

  Future<void> _openWhatsApp() async {
    try {
      final opened = await launchUrl(
          Uri.parse(
              'https://api.whatsapp.com/send/?phone=50489081273&text&type=phone_number&app_absent=0'),
          mode: LaunchMode.externalApplication);
      if (opened) return;
    } catch (_) {
      // Keep the help screen usable if WhatsApp cannot be opened.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('No se pudo abrir WhatsApp. Vuelve a intentarlo.')));
  }

  Future<void> _showWPDialog(BuildContext context) async {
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
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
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
    if (!await launchUrl(phoneUri)) {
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
      if (!mounted) return;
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
      if (!mounted) return;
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
      if (!mounted) return;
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
      if (!mounted) return;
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
          title: const Row(children: [
            Icon(Icons.check_circle_outline, color: Colors.green, size: 30),
            SizedBox(width: 10),
            Text('¡Éxito!')
          ]),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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

  void _handlePayment() {
    if (fcLlaveUnica.isEmpty) {
      _showWarningToast('Aún no cuentas con esta opción');
    } else {
      DialogPago(context, notifire, fcLlaveUnica);
    }
  }

  Future<void> _launchUrlManual(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri)) {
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

    if (!await launchUrl(googleMapsUri, mode: LaunchMode.externalApplication)) {
      CherryToast.error(
        backgroundColor: notifire.getbackcolor,
        title: Text(
          'No se pudo abrir Google Maps',
          style: TextStyle(color: notifire.getdarkscolor),
        ),
      ).show(context);
    }
  }
}

// ---- Estética del diálogo "Opciones de contacto" (igual a "Opciones de pago") ----
// Colores fijos del diseño (tema claro, igual al diálogo de pago)
const Color _kContactDark = Color(0xFF17171C);
const Color _kContactGray = Color(0xFF6B6B76);
const Color _kContactLightGray = Color(0xFFF2F2F4);
const Color _kContactCream = Color(0xFFFFF4E4);
const Color _kContactIcon = Color(0xFFB85B08);
const Color _kContactBrown = Color(0xFF55320B);
const Color _kContactYellow = Color(0xFFFFC94D);
const Color _kContactOrange = Color(0xFFFF8A1F);

class _ContactOptionCard extends StatelessWidget {
  final Widget icon;
  final String title;
  final String subtitle;
  final Color subtitleColor;
  final Color? backgroundColor;
  final Gradient? gradient;
  final VoidCallback onTap;

  const _ContactOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.subtitleColor,
    required this.onTap,
    this.backgroundColor,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          color: gradient == null ? backgroundColor : null,
          gradient: gradient,
          borderRadius: BorderRadius.circular(16),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: Center(child: icon),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _kContactDark,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        subtitle,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                          height: 16 / 11,
                          color: subtitleColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: _kContactDark,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
