<<<<<<< Updated upstream
// ignore_for_file: unused_element

=======
import 'dart:math' as math;

import 'package:app_cliente_novanet/localauthapi/local_auth_api.dart';
import 'package:app_cliente_novanet/profile/forgotpassword.dart';
>>>>>>> Stashed changes
import 'package:app_cliente_novanet/screens/qr_scanner_screen.dart';
import 'package:app_cliente_novanet/utils/BiometricLoginButton.dart';
import 'package:cherry_toast/cherry_toast.dart';
import 'package:flutter/material.dart';
import 'package:app_cliente_novanet/localauthapi/local_auth_api.dart';
import 'package:local_auth/local_auth.dart';
import 'package:app_cliente_novanet/profile/forgotpassword.dart';
import 'package:app_cliente_novanet/service/pruebaService.dart';
import 'package:app_cliente_novanet/utils/string.dart';
import 'package:app_cliente_novanet/utils/textfeilds.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/colornotifire.dart';
<<<<<<< Updated upstream
import 'package:google_fonts/google_fonts.dart';
=======
import 'login_icons.dart';
>>>>>>> Stashed changes

// Diseño "Novanet · Acceso / Iniciar sesión" (versión con logo y nodos).
// Los colores salen de ColorNotifire para que funcione en modo claro y oscuro.
// Animaciones al estilo de la bienvenida: entrada escalonada, nodos de
// conexión que se encienden en secuencia, selector que se desliza, flecha del
// botón con empujoncitos y sacudida suave si faltan datos. Respetan la opción
// del sistema de reducir animaciones.
class Login extends StatefulWidget {
  const Login({
    Key? key,
  }) : super(key: key);

  @override
  State<Login> createState() => _LoginState();
}

<<<<<<< Updated upstream
class _LoginState extends State<Login> {
  late ColorNotifire notifire;
  final LocalAuthentication auth = LocalAuthentication();

  TextEditingController fcUsuarioAcceso = TextEditingController();
  TextEditingController fcPassword = TextEditingController();

  FocusNode focusPassword = FocusNode();
  FocusNode focusUsuario = FocusNode();

  String fcUsuarioAccesoCache = '';
  String fcPasswordCache = '';

  bool _isPasswordVisible = false;
  bool _isBiometricSupported = false;
  bool _isPrincipal = true;
  final bool _isLoading = false;
=======
class _LoginState extends State<Login> with TickerProviderStateMixin {
  static const _onAccent = Color(0xFF1C1C1C);
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _auth = LocalAuthentication();
  final _formKey = GlobalKey<FormState>();
  final _botonKey = GlobalKey();
  late ColorNotifire notifire;
  String _cachedUsername = '';
  String _cachedPassword = '';
  bool _isPasswordVisible = false;
  bool _isBiometricSupported = false;
  bool _isPrincipal = true;
  bool _isLoading = false;
  bool _cachedIsPrincipal = true;
  bool _presionado = false;
  bool _animacionesIniciadas = false;
  bool _sinAnimaciones = false;

  // Entrada escalonada de los bloques al abrir la pantalla.
  late final AnimationController _entrada = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1500));
  // Ciclo continuo: nodos de conexión y flecha del botón.
  late final AnimationController _pulso = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2800));
  // Sacudida de los campos cuando falta un dato.
  late final AnimationController _sacudida = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420));

  bool get _canUseBiometrics =>
      _isBiometricSupported &&
      _isPrincipal == _cachedIsPrincipal &&
      _cachedUsername.isNotEmpty &&
      _cachedPassword.isNotEmpty;
>>>>>>> Stashed changes

  @override
  void initState() {
    super.initState();
<<<<<<< Updated upstream

    loadCache();
    checkBiometrics();
=======
    _loadCache();
    _checkBiometrics();
    _usernameFocus.addListener(_onFocusChange);
    _passwordFocus.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
>>>>>>> Stashed changes
  }

  Future<void> loadCache() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      fcUsuarioAccesoCache = prefs.getString("UsuarioCache") ?? '';
      fcPasswordCache = prefs.getString("ContraseniaCache") ?? '';
    });
  }

  Future<void> checkBiometrics() async {
    bool canCheckBiometrics;
    try {
      canCheckBiometrics = await auth.canCheckBiometrics;
    } catch (e) {
      canCheckBiometrics = false;
    }

<<<<<<< Updated upstream
    if (!mounted) return;

    setState(() {
      _isBiometricSupported = canCheckBiometrics;
    });
=======
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sinAnimaciones = MediaQuery.of(context).disableAnimations;
    if (_animacionesIniciadas) return;
    _animacionesIniciadas = true;
    if (_sinAnimaciones) {
      _entrada.value = 1;
    } else {
      _entrada.forward();
      _pulso.repeat();
    }
  }

  // Aparece desde abajo con desvanecido y una leve escala; cada bloque
  // empieza un poco después que el anterior.
  Widget _aparecer(int orden, Widget child) {
    final inicio = (0.12 + orden * 0.08).clamp(0.0, 0.7);
    final anim = CurvedAnimation(
      parent: _entrada,
      curve: Interval(inicio, (inicio + 0.42).clamp(0.0, 1.0),
          curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: anim,
      builder: (context, child) {
        final v = anim.value;
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, 28 * (1 - v)),
            child: Transform.scale(scale: 0.97 + 0.03 * v, child: child),
          ),
        );
      },
      child: child,
    );
  }

  // El logo cae suavemente con un pequeño rebote y se aclara.
  Widget _aparecerLogo(Widget child) {
    final escala = CurvedAnimation(
        parent: _entrada,
        curve: const Interval(0, 0.5, curve: Curves.easeOutBack));
    final opacidad = CurvedAnimation(
        parent: _entrada, curve: const Interval(0, 0.3, curve: Curves.easeOut));
    return AnimatedBuilder(
      animation: _entrada,
      builder: (context, child) => Opacity(
        opacity: opacidad.value,
        child: Transform.translate(
          offset: Offset(0, -14 * (1 - escala.value)),
          child:
              Transform.scale(scale: 0.82 + 0.18 * escala.value, child: child),
        ),
      ),
      child: child,
    );
  }

  @override
  void dispose() {
    _entrada.dispose();
    _pulso.dispose();
    _sacudida.dispose();
    _username.dispose();
    _password.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_isLoading) return;
    final colors = context.read<ColorNotifire>();
    if (!(_formKey.currentState?.validate() ?? false)) {
      if (_username.text.trim().isEmpty) {
        _usernameFocus.requestFocus();
      } else {
        _passwordFocus.requestFocus();
      }
      if (!_sinAnimaciones) _sacudida.forward(from: 0);
      HapticFeedback.lightImpact();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    var entro = false;
    try {
      entro = await fetchLogin(context, _username.text.trim(), _password.text,
          _isPrincipal, colors.getbackcolor, colors.getdarkscolor,
          origenTransicion: _centroBoton());
    } finally {
      // Si ya se está pasando al Home, el botón sigue como círculo de carga
      // para que la transición nazca de él sin parpadeos.
      if (mounted && !entro) setState(() => _isLoading = false);
    }
  }

  Future<void> _authenticate() async {
    if (_isLoading || !_canUseBiometrics) return;
    final colors = context.read<ColorNotifire>();
    setState(() => _isLoading = true);
    var entro = false;
    try {
      final authenticated = await LocalAuth.authenticate();
      if (!mounted) return;
      if (authenticated) {
        entro = await fetchLogin(context, _cachedUsername, _cachedPassword,
            _isPrincipal, colors.getbackcolor, colors.getdarkscolor,
            origenTransicion: _centroBoton());
      } else {
        CherryToast.error(
          backgroundColor: colors.getbackcolor,
          title: Text('Autenticación fallida',
              style: TextStyle(color: colors.getdarkscolor)),
          borderRadius: 5,
        ).show(context);
      }
    } finally {
      if (mounted && !entro) setState(() => _isLoading = false);
    }
>>>>>>> Stashed changes
  }

  // Centro del botón "Iniciar sesión" en la pantalla: de ahí nace la
  // transición al Home.
  Offset? _centroBoton() {
    final box = _botonKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  // ---------- Estilos ----------

  Color get _text => notifire.getdarkscolor;
  Color get _muted => notifire.getdarkgreycolor;
  Color get _surface => notifire.getbackcolor;
  Color get _accentIcon => notifire.getbluecolor;
  Color get _accent => notifire.getorangeprimerycolor;

  TextStyle _inter(Color color, double size,
          {FontWeight weight = FontWeight.w400, double? lineHeight}) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: lineHeight == null ? null : lineHeight / size,
      );

  @override
  Widget build(BuildContext context) {
    notifire = Provider.of<ColorNotifire>(context, listen: true);
<<<<<<< Updated upstream
    final height = MediaQuery.of(context).size.height;
    final width = MediaQuery.of(context).size.width;

    return GestureDetector(
        onTap: () {
          FocusScopeNode currentFocus = FocusScope.of(context);
          if (!currentFocus.hasPrimaryFocus &&
              currentFocus.focusedChild != null) {
            FocusManager.instance.primaryFocus?.unfocus();
          }
        },
        child: Scaffold(
          resizeToAvoidBottomInset: true,
          body: Stack(
            children: [
              // Fondo completo con imagen
              SizedBox.expand(
                child: Image.asset(
                  notifire.isDark ? "images/bg-dark.png" : "images/bg.png",
                  fit: BoxFit.cover,
                ),
              ),

              // Contenido principal dentro de una card centrada
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Container(
                      margin: EdgeInsets.symmetric(
                        horizontal: width * 0.06,
                        vertical: height * 0.02,
                      ),
                      padding: EdgeInsets.all(width * 0.06),
                      constraints: BoxConstraints(
                        maxWidth:
                            500, // Máximo ancho para tablets/pantallas grandes
                      ),
                      decoration: BoxDecoration(
                        color: notifire.getprimerycolor.withOpacity(0.95),
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.12),
                            blurRadius: 30,
                            spreadRadius: 5,
                            offset: const Offset(0, 15),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Logo flotando arriba de la card
                          Container(
                            padding: EdgeInsets.all(width * 0.05),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 25,
                                  spreadRadius: 8,
                                ),
                              ],
                            ),
                            child: Image.asset(
                              "images/logos.png",
                              height: height * 0.12,
                            ),
                          ),

                          SizedBox(height: height * 0.02),

                          // Título
                          Text(
                            'Bienvenido',
                            style: GoogleFonts.sen(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: notifire.getdarkscolor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: notifire.getorangeprimerycolor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Ingresar como ${_isPrincipal ? "Usuario Principal" : "Usuario Familiar"}',
                                    style: GoogleFonts.sen(
                                      color: notifire.getdarkscolor,
                                      fontSize: 12,
                                    ),
                                  ),
                                ]),
                          ),

                          const SizedBox(height: 15),

                          // Toggle Principal / Familiar
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: notifire.getdarkwhitecolor,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.06),
                                  blurRadius: 15,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () =>
                                        setState(() => _isPrincipal = true),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 300),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14),
                                      decoration: BoxDecoration(
                                        color: _isPrincipal
                                            ? notifire.getorangeprimerycolor
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Center(
                                        child: Text(
                                          'Usuario Principal',
                                          style: GoogleFonts.sen(
                                            color: _isPrincipal
                                                ? Colors.white
                                                : Colors.grey[700],
                                            fontWeight: _isPrincipal
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () =>
                                        setState(() => _isPrincipal = false),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 300),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14),
                                      decoration: BoxDecoration(
                                        color: !_isPrincipal
                                            ? notifire.getorangeprimerycolor
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Center(
                                        child: Text(
                                          'Usuario Familiar',
                                          style: GoogleFonts.sen(
                                            color: !_isPrincipal
                                                ? Colors.white
                                                : Colors.grey[700],
                                            fontWeight: !_isPrincipal
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          SizedBox(height: height * 0.04),

                          // Campo Correo
                          LoginTxt.textField(
                            notifire.getdarkscolor,
                            notifire.getdarkscolor,
                            notifire.getdarkscolor,
                            "images/email.png",
                            CustomStrings.emailhint,
                            notifire.getdarkwhitecolor,
                            fcUsuarioAcceso,
                            focusUsuario,
                          ),

                          SizedBox(height: height * 0.025),

                          // Campo Contraseña
                          passwordTextField(
                            notifire.getdarkscolor,
                            notifire.getdarkscolor,
                            notifire.getdarkscolor,
                            "images/password.png",
                            CustomStrings.passwordhint,
                            notifire.getdarkwhitecolor,
                            fcPassword,
                            _isPasswordVisible,
                            focusPassword,
                          ),

                          SizedBox(height: height * 0.02),

                          // Olvidó contraseña + Usuario Familiar QR
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (context) =>
                                              const QrCodeScanner()),
                                    );
                                  },
                                  child: Text(
                                    'QR Usuario Familiar',
                                    style: GoogleFonts.sen(
                                      color: notifire.isDark
                                          ? notifire.getdarkscolor
                                          : notifire.getorangeprimerycolor,
                                      fontSize: 14,
                                      decoration: notifire.isDark
                                          ? TextDecoration.underline
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: SizedBox(width: width * 0.05),
                              ),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (context) =>
                                            const ForgotPassword()),
                                  ),
                                  child: Text(
                                    CustomStrings.forgotpassword,
                                    style: GoogleFonts.sen(
                                      color: notifire.isDark
                                          ? notifire.getdarkscolor
                                          : notifire.getorangeprimerycolor,
                                      fontSize: 14,
                                      decoration: notifire.isDark
                                          ? TextDecoration.underline
                                          : null,
                                    ),
                                  ),
                                ),
                              )
                            ],
                          ),

                          SizedBox(height: height * 0.05),

                          // Botón de login
                          GestureDetector(
                            onTap: _isLoading
                                ? null
                                : () {
                                    if (fcUsuarioAcceso.text.isEmpty ||
                                        fcPassword.text.isEmpty) {
                                      CherryToast.warning(
                                        backgroundColor: notifire.getbackcolor,
                                        title: Text('Llene los campos vacíos',
                                            style: TextStyle(
                                                color: notifire.getdarkscolor)),
                                        borderRadius: 8,
                                      ).show(context);
                                      return;
                                    }
                                    fetchLogin(
                                      context,
                                      fcUsuarioAcceso.text,
                                      fcPassword.text,
                                      _isPrincipal,
                                      notifire.getbackcolor,
                                      notifire.getdarkscolor,
                                    );
                                  },
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              decoration: BoxDecoration(
                                color: notifire.getorangeprimerycolor,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: notifire.getorangeprimerycolor
                                        .withOpacity(0.4),
                                    blurRadius: 12,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      height: 24,
                                      width: 24,
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 3,
                                        ),
                                      ),
                                    )
                                  : Text(
                                      CustomStrings.login,
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.sen(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                          ),

                          SizedBox(height: height * 0.025),

                          // Huella biométrica (si aplica)
                          if (_isBiometricSupported &&
                              (fcUsuarioAccesoCache.isNotEmpty &&
                                  fcPasswordCache.isNotEmpty))
                            BiometricLoginButton(
                              onTap: _authenticate,
                              notifire: notifire,
                            ),

                          SizedBox(height: height * 0.06),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ));
  }

  Widget passwordTextField(
    Color textclr,
    Color hintclr,
    Color borderclr,
    String img,
    String hinttext,
    Color fillColor,
    TextEditingController controller,
    bool isPasswordVisible,
    FocusNode? focusNode,
  ) {
    bool obscureText = !isPasswordVisible;

    return Padding(
      padding: EdgeInsets.symmetric(
          horizontal: MediaQuery.of(context).size.width / 18),
      child: Container(
        color: Colors.transparent,
        height: MediaQuery.of(context).size.height / 13,
        child: TextField(
          controller: controller,
          autofocus: false,
          obscureText: obscureText,
          style: TextStyle(
            fontSize: 15,
            color: textclr,
          ),
          decoration: InputDecoration(
            hintText: hinttext,
            filled: true,
            fillColor: fillColor,
            suffixIcon: GestureDetector(
              onTap: () {
                setState(() {
                  _isPasswordVisible = !_isPasswordVisible;
                });
              },
              child: Padding(
                padding: EdgeInsets.symmetric(
                  vertical: MediaQuery.of(context).size.height / 50,
                  horizontal: MediaQuery.of(context).size.height / 70,
                ),
                child: Image.asset(
                  isPasswordVisible ? "images/show.png" : "images/oculto.png",
                  color: notifire.getorangeprimerycolor,
                  height: MediaQuery.of(context).size.height / 50,
                ),
              ),
            ),
            prefixIcon: Padding(
              padding: EdgeInsets.symmetric(
                vertical: MediaQuery.of(context).size.height / 100,
                horizontal: MediaQuery.of(context).size.height / 70,
              ),
              child: Image.asset(
                img,
                height: MediaQuery.of(context).size.height / 30,
              ),
            ),
            hintStyle: TextStyle(
              color: hintclr,
              fontSize: MediaQuery.of(context).size.height / 60,
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: borderclr),
              borderRadius: BorderRadius.circular(10),
            ),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Colors.grey.withOpacity(0.4)),
              borderRadius: BorderRadius.circular(10),
=======
    final canPop = Navigator.of(context).canPop();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (notifire.isDark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          .copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: notifire.getprimerycolor,
        systemNavigationBarIconBrightness:
            notifire.isDark ? Brightness.light : Brightness.dark,
      ),
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: notifire.getprimerycolor,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildMarca(canPop),
                    Expanded(
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(24, 18, 24, 32),
                        child: Form(
                          key: _formKey,
                          child: AutofillGroup(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _aparecer(1, _buildIntroduccion()),
                                if (_canUseBiometrics) ...[
                                  const SizedBox(height: 26),
                                  _aparecer(2, _buildHuella()),
                                  const SizedBox(height: 16),
                                  _aparecer(2, _buildSeparador()),
                                ],
                                const SizedBox(height: 26),
                                _aparecer(2, _buildTipoCuenta()),
                                const SizedBox(height: 26),
                                _aparecer(
                                  3,
                                  _conSacudida(
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        _field(
                                          label: 'Usuario o correo electrónico',
                                          hint: 'Ingresa tu usuario',
                                          controller: _username,
                                          focusNode: _usernameFocus,
                                        ),
                                        const SizedBox(height: 20),
                                        _field(
                                          label: 'Contraseña',
                                          hint: 'Ingresa tu contraseña',
                                          controller: _password,
                                          focusNode: _passwordFocus,
                                          password: true,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _aparecer(4, _buildRecuperar()),
                                const SizedBox(height: 18),
                                _aparecer(4, _buildBotonIniciar()),
                                const SizedBox(height: 26),
                                _aparecer(5, _buildRegistroQr()),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
>>>>>>> Stashed changes
            ),
          ),
        ),
      ),
    );
  }

<<<<<<< Updated upstream
  void _authenticate() async {
    final authenticate = await LocalAuth.authenticate();

    if (authenticate) {
      fetchLogin(context, fcUsuarioAccesoCache, fcPasswordCache, _isPrincipal,
          notifire.getbackcolor, notifire.getdarkscolor);
    } else {
      CherryToast.error(
        backgroundColor: notifire.getbackcolor,
        title: Text('Autenticación fallida',
            style: TextStyle(color: notifire.getdarkscolor),
            textAlign: TextAlign.start),
        borderRadius: 5,
      ).show(context);
    }
  }
}
=======
  // Sacudida horizontal que se apaga sola (avisa que falta un dato).
  Widget _conSacudida(Widget child) => AnimatedBuilder(
        animation: _sacudida,
        builder: (context, child) {
          final t = _sacudida.value;
          final dx = math.sin(t * math.pi * 4) * 7 * (1 - t);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: child,
      );

  // ---------- Secciones ----------

  Widget _buildMarca(bool canPop) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
        child: SizedBox(
          height: 66,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (canPop)
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: 'Regresar',
                    onPressed:
                        _isLoading ? null : () => Navigator.maybePop(context),
                    icon: LoginIcon(LgIcons.arrowLeft, size: 20, color: _text),
                  ),
                ),
              _aparecerLogo(Semantics(
                image: true,
                label: 'Novanet. Más velocidad a tu alcance',
                child: Image.asset(
                  notifire.isDark
                      ? 'images/logo_novanet_oscuro.png'
                      : 'images/logo_novanet_claro.png',
                  width: 190,
                  height: 66,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                  gaplessPlayback: true,
                ),
              )),
            ],
          ),
        ),
      );

  Widget _buildIntroduccion() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 28,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'BIENVENIDO A TU ESPACIO',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.3,
                      color: _muted,
                    ),
                  ),
                ),
                ExcludeSemantics(
                  child: SizedBox(
                    width: 64,
                    height: 28,
                    child: CustomPaint(
                      painter: _NodosPainter(
                        animation: _pulso,
                        animado: !_sinAnimaciones,
                        linea: notifire.borderColor,
                        nodo: _muted,
                        acento: _accent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Entra a tu cuenta.',
            style: GoogleFonts.manrope(
              fontSize: 28,
              height: 34 / 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: _text,
            ),
          ),
          const SizedBox(height: 10),
          Text('Tus servicios, siempre a mano.',
              style: _inter(_muted, 13, lineHeight: 19)),
        ],
      );

  Widget _buildHuella() => Material(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _isLoading ? null : _authenticate,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Icon(Icons.fingerprint, size: 26, color: _accentIcon),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ingresar con huella',
                          style: _inter(_text, 13,
                              weight: FontWeight.w600, lineHeight: 19)),
                      const SizedBox(height: 4),
                      Text(_cachedUsername,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _inter(_muted, 11, lineHeight: 16)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                LoginIcon(LgIcons.chevronRight, size: 18, color: _muted),
              ],
            ),
          ),
        ),
      );

  Widget _buildSeparador() => Row(
        children: [
          Expanded(child: Divider(color: notifire.borderColor, height: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('o usa tus datos', style: _inter(_muted, 12)),
          ),
          Expanded(child: Divider(color: notifire.borderColor, height: 1)),
        ],
      );

  Widget _buildTipoCuenta() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Stack(
              children: [
                // Indicador que se desliza hacia la opción elegida.
                Positioned.fill(
                  child: AnimatedAlign(
                    alignment: _isPrincipal
                        ? Alignment.centerLeft
                        : Alignment.centerRight,
                    duration: Duration(milliseconds: _sinAnimaciones ? 0 : 260),
                    curve: Curves.easeOutCubic,
                    child: FractionallySizedBox(
                      widthFactor: 0.5,
                      heightFactor: 1,
                      child: Padding(
                        padding: EdgeInsets.only(
                            left: _isPrincipal ? 0 : 2,
                            right: _isPrincipal ? 2 : 0),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: notifire.getpurplcolor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    _opcionCuenta('Principal', true, LgIcons.userRound),
                    const SizedBox(width: 4),
                    _opcionCuenta('Familiar', false, LgIcons.usersRound),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              layoutBuilder: (actual, anteriores) => Stack(
                alignment: Alignment.topLeft,
                children: [...anteriores, if (actual != null) actual],
              ),
              child: Text(
                _isPrincipal
                    ? 'Usa los datos del titular del servicio.'
                    : 'Usa tu propio usuario o el QR que te compartió el titular.',
                key: ValueKey(_isPrincipal),
                style: _inter(_muted, 12, lineHeight: 17),
              ),
            ),
          ),
        ],
      );

  Widget _opcionCuenta(String label, bool principal, String icono) {
    final selected = _isPrincipal == principal;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: _isLoading
                ? null
                : () => setState(() => _isPrincipal = principal),
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedScale(
                    scale: selected ? 1.1 : 1,
                    duration: Duration(milliseconds: _sinAnimaciones ? 0 : 260),
                    curve: Curves.easeOutBack,
                    child: LoginIcon(icono,
                        size: 18, color: selected ? _accentIcon : _muted),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _inter(selected ? _text : _muted, 12,
                          weight: selected ? FontWeight.w600 : FontWeight.w400),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecuperar() => Align(
        alignment: Alignment.centerRight,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: _isLoading
              ? null
              : () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ForgotPassword())),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Text('¿Olvidaste tu contraseña?',
                textAlign: TextAlign.right,
                style: _inter(_muted, 12,
                    weight: FontWeight.w600, lineHeight: 17)),
          ),
        ),
      );

  // Botón "Iniciar sesión":
  // - se hunde al tocarlo;
  // - un brillo lo recorre en cada ciclo y la flecha da dos empujoncitos;
  // - al iniciar sesión se encoge hasta un círculo con un indicador de carga
  //   y vuelve a su tamaño al terminar.
  Widget _buildBotonIniciar() => LayoutBuilder(builder: (context, c) {
        final duracion = Duration(milliseconds: _sinAnimaciones ? 0 : 420);
        return Center(
          child: AnimatedScale(
            scale: _presionado && !_isLoading ? 0.96 : 1,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            child: AnimatedContainer(
              key: _botonKey,
              duration: duracion,
              curve: Curves.easeInOutCubic,
              width: _isLoading ? 52 : c.maxWidth,
              height: 52,
              decoration: BoxDecoration(
                color: _accent,
                borderRadius: BorderRadius.circular(_isLoading ? 26 : 14),
                boxShadow: [
                  BoxShadow(
                    color: _accent
                        .withOpacity(_presionado || _isLoading ? 0.0 : 0.28),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(_isLoading ? 26 : 14),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _isLoading ? null : _signIn,
                    onHighlightChanged: (v) => setState(() => _presionado = v),
                    child: Semantics(
                      button: true,
                      liveRegion: true,
                      label: _isLoading ? 'Iniciando sesión' : null,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (!_isLoading && !_sinAnimaciones) _brillo(),
                          AnimatedSwitcher(
                            duration: Duration(
                                milliseconds: _sinAnimaciones ? 0 : 220),
                            transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child: ScaleTransition(
                                  scale:
                                      Tween(begin: 0.6, end: 1.0).animate(anim),
                                  child: child),
                            ),
                            child: _isLoading
                                ? const Center(
                                    key: ValueKey('cargando'),
                                    child: SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2.4,
                                          color: _onAccent),
                                    ),
                                  )
                                : OverflowBox(
                                    key: const ValueKey('texto'),
                                    minWidth: 0,
                                    maxWidth: c.maxWidth,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text('Iniciar sesión',
                                            maxLines: 1,
                                            style: _inter(_onAccent, 14,
                                                weight: FontWeight.w700)),
                                        const SizedBox(width: 12),
                                        AnimatedBuilder(
                                          animation: _pulso,
                                          builder: (context, child) {
                                            final t = _pulso.value;
                                            final dx = t < 0.3
                                                ? 4 *
                                                    math
                                                        .sin(t /
                                                            0.3 *
                                                            2 *
                                                            math.pi)
                                                        .abs()
                                                : 0.0;
                                            return Transform.translate(
                                                offset: Offset(dx, 0),
                                                child: child);
                                          },
                                          child: LoginIcon(LgIcons.arrowRight,
                                              size: 20, color: _onAccent),
                                        ),
                                      ],
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      });

  // Franja de luz diagonal que cruza el botón en la segunda parte del ciclo.
  Widget _brillo() => IgnorePointer(
        child: AnimatedBuilder(
          animation: _pulso,
          builder: (context, _) {
            const inicio = 0.45, fin = 0.8;
            final t = _pulso.value;
            if (t < inicio || t > fin) return const SizedBox.shrink();
            final p = Curves.easeInOut.transform((t - inicio) / (fin - inicio));
            return FractionalTranslation(
              translation: Offset(-1 + 2 * p, 0),
              child: Transform(
                transform: Matrix4.skewX(-0.35),
                alignment: Alignment.center,
                child: FractionallySizedBox(
                  widthFactor: 0.28,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [
                        Colors.white.withOpacity(0),
                        Colors.white.withOpacity(0.38),
                        Colors.white.withOpacity(0),
                      ]),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );

  // Fila con línea superior, sin tarjeta (como en el diseño).
  Widget _buildRegistroQr() => DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: notifire.borderColor)),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _isLoading
                ? null
                : () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const QrCodeScanner())),
            child: Padding(
              padding: const EdgeInsets.only(top: 22, bottom: 8),
              child: Row(
                children: [
                  LoginIcon(LgIcons.scanQrCode, size: 26, color: _accentIcon),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Crear usuario familiar',
                            style: _inter(_text, 13,
                                weight: FontWeight.w600, lineHeight: 19)),
                        const SizedBox(height: 4),
                        Text('Usa el QR que te compartió el titular.',
                            style: _inter(_muted, 11, lineHeight: 16)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  LoginIcon(LgIcons.chevronRight, size: 18, color: _muted),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _field({
    required String label,
    required String hint,
    required TextEditingController controller,
    required FocusNode focusNode,
    bool password = false,
  }) {
    OutlineInputBorder borde(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    const errorColor = Color(0xFFE5484D);
    final iconColor = focusNode.hasFocus ? _accentIcon : _muted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedDefaultTextStyle(
          duration: Duration(milliseconds: _sinAnimaciones ? 0 : 200),
          style: _inter(focusNode.hasFocus ? _accentIcon : _text, 12,
              weight: FontWeight.w600, lineHeight: 17),
          child: Text(label),
        ),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: Duration(milliseconds: _sinAnimaciones ? 0 : 220),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: _accent.withOpacity(focusNode.hasFocus ? 0.22 : 0),
                blurRadius: focusNode.hasFocus ? 0 : 0,
                spreadRadius: focusNode.hasFocus ? 4 : 0,
              ),
            ],
          ),
          child: Semantics(
            label: label,
            child: TextFormField(
              controller: controller,
              focusNode: focusNode,
              enabled: !_isLoading,
              obscureText: password && !_isPasswordVisible,
              autocorrect: false,
              enableSuggestions: false,
              autofillHints: password
                  ? const [AutofillHints.password]
                  : const [AutofillHints.username],
              keyboardType:
                  password ? TextInputType.visiblePassword : TextInputType.text,
              textInputAction:
                  password ? TextInputAction.done : TextInputAction.next,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (value) {
                final empty = password
                    ? (value ?? '').isEmpty
                    : (value ?? '').trim().isEmpty;
                if (!empty) return null;
                return password
                    ? 'Ingresa tu contraseña.'
                    : 'Ingresa tu usuario o correo electrónico.';
              },
              onFieldSubmitted: (_) {
                if (password) {
                  _signIn();
                } else {
                  _passwordFocus.requestFocus();
                }
              },
              style: _inter(_text, 13, lineHeight: 19),
              cursorColor: _accent,
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: _inter(_muted, 13, lineHeight: 19),
                errorStyle: _inter(errorColor, 11, lineHeight: 16),
                errorMaxLines: 3,
                filled: true,
                fillColor: _surface,
                isDense: true,
                contentPadding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
                border: borde(notifire.borderColor),
                enabledBorder: borde(notifire.borderColor),
                disabledBorder: borde(notifire.borderColor),
                focusedBorder: borde(_accent, 1.5),
                errorBorder: borde(errorColor),
                focusedErrorBorder: borde(errorColor, 1.5),
                suffixIconConstraints:
                    const BoxConstraints(minWidth: 50, minHeight: 44),
                suffixIcon: password
                    ? IconButton(
                        tooltip: _isPasswordVisible
                            ? 'Ocultar contraseña'
                            : 'Mostrar contraseña',
                        onPressed: _isLoading
                            ? null
                            : () => setState(
                                () => _isPasswordVisible = !_isPasswordVisible),
                        icon: LoginIcon(LgIcons.eye,
                            size: 18,
                            color: iconColor,
                            tachado: _isPasswordVisible),
                      )
                    : ExcludeSemantics(
                        child: Center(
                          widthFactor: 1,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 16, left: 16),
                            child: LoginIcon(LgIcons.userRound,
                                size: 18, color: iconColor),
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// Tres nodos unidos por una línea. En cada ciclo un destello naranja recorre
// la línea, los nodos se encienden uno tras otro y el último "late" con un
// halo, como una conexión que se establece.
class _NodosPainter extends CustomPainter {
  final Animation<double> animation;
  final bool animado;
  final Color linea;
  final Color nodo;
  final Color acento;

  _NodosPainter({
    required this.animation,
    required this.animado,
    required this.linea,
    required this.nodo,
    required this.acento,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 64, sy = size.height / 28;
    canvas.save();
    canvas.scale(sx, sy);
    const centros = [Offset(6, 14), Offset(32, 14), Offset(58, 14)];
    canvas.drawRect(
        const Rect.fromLTWH(6, 13.5, 52, 1), Paint()..color = linea);

    final t = animado ? animation.value : 1.0;

    // Destello que recorre la línea en la primera mitad del ciclo.
    if (animado && t < 0.5) {
      final avance = Curves.easeInOut.transform(t / 0.5);
      final x = 6 + 52 * avance;
      final rect = Rect.fromLTWH(x - 10, 13, 20, 2);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(colors: [
            acento.withOpacity(0),
            acento.withOpacity(0.9),
            acento.withOpacity(0),
          ]).createShader(rect),
      );
    }

    for (var i = 0; i < 3; i++) {
      final esUltimo = i == 2;
      // Cada nodo se enciende cuando le llega el destello.
      final llegada = i / 2 * 0.5;
      var brillo = 0.0;
      if (animado) {
        final d = t - llegada;
        if (d >= 0 && d < 0.25) brillo = 1 - d / 0.25;
      }
      final base = esUltimo ? acento : nodo;
      final color = Color.lerp(base, acento, brillo)!;
      final radio = 4 + 1.2 * brillo;
      canvas.drawCircle(centros[i], radio, Paint()..color = color);
    }

    // Halo del último nodo cuando llega la señal.
    if (animado && t >= 0.5) {
      final p = (t - 0.5) / 0.5;
      final avance = Curves.easeOut.transform(p);
      canvas.drawCircle(
        centros[2],
        4 + 7 * avance,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = acento.withOpacity(0.55 * (1 - p)),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NodosPainter old) =>
      old.animado != animado ||
      old.linea != linea ||
      old.nodo != nodo ||
      old.acento != acento;
}
>>>>>>> Stashed changes
