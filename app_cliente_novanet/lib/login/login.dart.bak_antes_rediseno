import 'package:app_cliente_novanet/localauthapi/local_auth_api.dart';
import 'package:app_cliente_novanet/profile/forgotpassword.dart';
import 'package:app_cliente_novanet/screens/qr_scanner_screen.dart';
import 'package:app_cliente_novanet/service/pruebaService.dart';
import 'package:cherry_toast/cherry_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/colornotifire.dart';

class Login extends StatefulWidget {
  const Login({Key? key}) : super(key: key);

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  static const _amber = Color(0xFFFAA71B);
  static const _ink = Color(0xFF171717);
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _auth = LocalAuthentication();
  final _formKey = GlobalKey<FormState>();
  String _cachedUsername = '';
  String _cachedPassword = '';
  bool _isPasswordVisible = false;
  bool _isBiometricSupported = false;
  bool _isPrincipal = true;
  bool _isLoading = false;
  bool _cachedIsPrincipal = true;

  bool get _canUseBiometrics =>
      _isBiometricSupported &&
      _isPrincipal == _cachedIsPrincipal &&
      _cachedUsername.isNotEmpty &&
      _cachedPassword.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadCache();
    _checkBiometrics();
  }

  Future<void> _loadCache() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _cachedUsername = prefs.getString('UsuarioCache') ?? '';
      _cachedPassword = prefs.getString('ContraseniaCache') ?? '';
      _cachedIsPrincipal = prefs.getBool('novanetPrimaryLogin') ?? true;
    });
  }

  Future<void> _checkBiometrics() async {
    bool supported;
    try {
      supported = await _auth.canCheckBiometrics;
    } catch (_) {
      supported = false;
    }
    if (mounted) setState(() => _isBiometricSupported = supported);
  }

  @override
  void dispose() {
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
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    try {
      await fetchLogin(context, _username.text.trim(), _password.text,
          _isPrincipal, colors.getbackcolor, colors.getdarkscolor);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _authenticate() async {
    if (_isLoading || !_canUseBiometrics) return;
    final colors = context.read<ColorNotifire>();
    setState(() => _isLoading = true);
    try {
      final authenticated = await LocalAuth.authenticate();
      if (!mounted) return;
      if (authenticated) {
        await fetchLogin(context, _cachedUsername, _cachedPassword,
            _isPrincipal, colors.getbackcolor, colors.getdarkscolor);
      } else {
        CherryToast.error(
          backgroundColor: colors.getbackcolor,
          title: Text('Autenticación fallida',
              style: TextStyle(color: colors.getdarkscolor)),
          borderRadius: 5,
        ).show(context);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.watch<ColorNotifire>().isDark;
    final background = dark ? _ink : Colors.white;
    final foreground = dark ? Colors.white : _ink;
    final secondary = dark ? const Color(0xFFBCC2CB) : const Color(0xFF58606B);
    final surface = dark ? const Color(0xFF292929) : const Color(0xFFF3F4F5);
    final border = dark ? const Color(0xFF4A4A4A) : const Color(0xFFD9DDE1);
    final body =
        GoogleFonts.inter(fontSize: 15, height: 20 / 15, color: foreground);
    final label = GoogleFonts.inter(
        fontSize: 14,
        height: 18 / 14,
        fontWeight: FontWeight.w600,
        color: foreground);
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: background,
        systemNavigationBarIconBrightness:
            dark ? Brightness.light : Brightness.dark,
      ),
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: background,
          body: ColoredBox(
            color: _amber,
            child: SafeArea(
              bottom: false,
              child: LayoutBuilder(builder: (context, viewport) {
                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: viewport.maxHeight),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                            child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 500),
                          child: _header(keyboardOpen),
                        )),
                        Container(
                          constraints: BoxConstraints(
                              minHeight: (viewport.maxHeight -
                                      (keyboardOpen ? 60 : 184))
                                  .clamp(0, double.infinity)),
                          decoration: BoxDecoration(
                              color: background,
                              borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(28))),
                          child: Center(
                              child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 500),
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(24, 24, 24,
                                  28 + MediaQuery.of(context).padding.bottom),
                              child: DefaultTextStyle(
                                style: body,
                                child: Form(
                                  key: _formKey,
                                  child: AutofillGroup(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text('Entra a tu cuenta',
                                            style: GoogleFonts.manrope(
                                                fontSize: 26,
                                                height: 32 / 26,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -0.91,
                                                color: foreground)),
                                        const SizedBox(height: 6),
                                        Text(
                                            'Gestiona tus servicios sin complicaciones.',
                                            style: body.copyWith(
                                                fontSize: 14,
                                                height: 20 / 14,
                                                color: secondary)),
                                        if (_canUseBiometrics) ...[
                                          const SizedBox(height: 16),
                                          OutlinedButton.icon(
                                            onPressed: _isLoading
                                                ? null
                                                : _authenticate,
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: foreground,
                                              backgroundColor: surface,
                                              side: BorderSide(color: border),
                                              minimumSize:
                                                  const Size.fromHeight(54),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 16,
                                                      vertical: 14),
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          14)),
                                            ),
                                            icon: const Icon(Icons.fingerprint,
                                                size: 26),
                                            label: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text('Ingresar con huella',
                                                      style: label),
                                                  Text(_cachedUsername,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: body.copyWith(
                                                          fontSize: 13,
                                                          color: secondary)),
                                                ]),
                                          ),
                                          const SizedBox(height: 12),
                                          Row(children: [
                                            Expanded(
                                                child: Divider(color: border)),
                                            Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 12),
                                                child: Text('o usa tus datos',
                                                    style: body.copyWith(
                                                        fontSize: 13,
                                                        color: secondary))),
                                            Expanded(
                                                child: Divider(color: border)),
                                          ]),
                                        ],
                                        const SizedBox(height: 18),
                                        Row(children: [
                                          _accountOption(
                                              'Principal',
                                              true,
                                              Icons.person_outline_rounded,
                                              foreground,
                                              background,
                                              secondary,
                                              surface,
                                              border,
                                              label),
                                          const SizedBox(width: 10),
                                          _accountOption(
                                              'Familiar',
                                              false,
                                              Icons.people_outline_rounded,
                                              foreground,
                                              background,
                                              secondary,
                                              surface,
                                              border,
                                              label),
                                        ]),
                                        const SizedBox(height: 10),
                                        Semantics(
                                            liveRegion: true,
                                            child: Text(
                                                _isPrincipal
                                                    ? 'Principal: usa los datos del titular del servicio.'
                                                    : 'Familiar: usa tu propio usuario o el QR que te compartió el titular.',
                                                style: body.copyWith(
                                                    fontSize: 13,
                                                    height: 18 / 13,
                                                    color: secondary))),
                                        const SizedBox(height: 18),
                                        _field(
                                            label:
                                                'Usuario o correo electrónico',
                                            hint: 'Ingresa tu usuario',
                                            controller: _username,
                                            focusNode: _usernameFocus,
                                            labelStyle: label,
                                            bodyStyle: body,
                                            secondary: secondary,
                                            border: border),
                                        const SizedBox(height: 16),
                                        _field(
                                            label: 'Contraseña',
                                            hint: 'Ingresa tu contraseña',
                                            controller: _password,
                                            focusNode: _passwordFocus,
                                            labelStyle: label,
                                            bodyStyle: body,
                                            secondary: secondary,
                                            border: border,
                                            password: true),
                                        Align(
                                            alignment: Alignment.centerRight,
                                            child: TextButton(
                                                onPressed: _isLoading
                                                    ? null
                                                    : () => Navigator.push(
                                                        context,
                                                        MaterialPageRoute(
                                                            builder: (_) =>
                                                                const ForgotPassword())),
                                                style: TextButton.styleFrom(
                                                    foregroundColor: foreground,
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        vertical: 12),
                                                    textStyle: label.copyWith(
                                                        decoration:
                                                            TextDecoration
                                                                .underline)),
                                                child: const Text(
                                                    '¿Olvidaste tu contraseña?'))),
                                        const SizedBox(height: 4),
                                        ElevatedButton(
                                          onPressed:
                                              _isLoading ? null : _signIn,
                                          style: ElevatedButton.styleFrom(
                                              backgroundColor: _amber,
                                              foregroundColor: _ink,
                                              disabledBackgroundColor:
                                                  _amber.withOpacity(0.6),
                                              disabledForegroundColor: _ink,
                                              elevation: 0,
                                              shadowColor: Colors.transparent,
                                              minimumSize:
                                                  const Size.fromHeight(56),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 20,
                                                      vertical: 16),
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          14)),
                                              textStyle: GoogleFonts.inter(
                                                  fontSize: 16,
                                                  height: 20 / 16,
                                                  fontWeight: FontWeight.w700)),
                                          child: Row(children: [
                                            Expanded(
                                                child: Semantics(
                                                    liveRegion: true,
                                                    child: Text(_isLoading
                                                        ? 'Iniciando sesión…'
                                                        : 'Iniciar sesión'))),
                                            const SizedBox(width: 8),
                                            if (_isLoading)
                                              const SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child:
                                                      CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          color: _ink))
                                            else
                                              const Icon(Icons.arrow_forward,
                                                  size: 22),
                                          ]),
                                        ),
                                        const SizedBox(height: 14),
                                        Material(
                                            color: surface,
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              onTap: _isLoading
                                                  ? null
                                                  : () => Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                          builder: (_) =>
                                                              const QrCodeScanner())),
                                              child: Padding(
                                                  padding:
                                                      const EdgeInsets.all(14),
                                                  child: Row(children: [
                                                    Icon(Icons.qr_code_rounded,
                                                        size: 26,
                                                        color: foreground),
                                                    const SizedBox(width: 12),
                                                    Expanded(
                                                        child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                          Text(
                                                              'Acceso familiar con QR',
                                                              style: label),
                                                          const SizedBox(
                                                              height: 3),
                                                          Text(
                                                              'Escanea y entra sin escribir tus datos',
                                                              style: body.copyWith(
                                                                  fontSize: 13,
                                                                  height:
                                                                      18 / 13,
                                                                  color:
                                                                      secondary)),
                                                        ])),
                                                    const SizedBox(width: 12),
                                                    Icon(Icons.chevron_right,
                                                        size: 18,
                                                        color: foreground),
                                                  ])),
                                            )),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(bool compact) {
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 8, 24, compact ? 16 : 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(10)),
              child:
                  Image.asset('images/logos.png', excludeFromSemantics: true)),
          const SizedBox(width: 10),
          Text('novanet',
              style: GoogleFonts.manrope(
                  fontSize: 25,
                  height: 32 / 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.25,
                  color: _ink)),
          const Spacer(),
          Flexible(
              child: Text('MI CUENTA',
                  textAlign: TextAlign.end,
                  style: GoogleFonts.inter(
                      fontSize: 12,
                      height: 16 / 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.96,
                      color: _ink))),
        ]),
        if (!compact) ...[
          const SizedBox(height: 22),
          LayoutBuilder(builder: (context, constraints) {
            final showIllustration = constraints.maxWidth >= 300 &&
                MediaQuery.textScalerOf(context).scale(1) <= 1.3;
            return Row(children: [
              Expanded(
                  child: Text('Tu mundo,\nconectado.',
                      style: GoogleFonts.manrope(
                          fontSize: 34,
                          height: 36 / 34,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.36,
                          color: _ink))),
              if (showIllustration)
                const ExcludeSemantics(
                    child: SizedBox(
                        width: 104,
                        height: 92,
                        child: CustomPaint(painter: _ConnectionPainter()))),
            ]);
          }),
        ],
      ]),
    );
  }

  Widget _accountOption(
      String label,
      bool principal,
      IconData icon,
      Color foreground,
      Color background,
      Color secondary,
      Color surface,
      Color border,
      TextStyle style) {
    final selected = _isPrincipal == principal;
    return Expanded(
        child: Semantics(
            selected: selected,
            child: TextButton(
                onPressed: _isLoading
                    ? null
                    : () => setState(() => _isPrincipal = principal),
                style: TextButton.styleFrom(
                    backgroundColor: selected ? foreground : surface,
                    foregroundColor: selected ? background : secondary,
                    minimumSize: const Size(0, 52),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 15),
                    side: BorderSide(color: selected ? foreground : border),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    textStyle: style),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icon, size: 20),
                  const SizedBox(width: 8),
                  Flexible(child: Text(label)),
                ]))));
  }

  Widget _field(
      {required String label,
      required String hint,
      required TextEditingController controller,
      required FocusNode focusNode,
      required TextStyle labelStyle,
      required TextStyle bodyStyle,
      required Color secondary,
      required Color border,
      bool password = false}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(label, style: labelStyle),
      const SizedBox(height: 8),
      Semantics(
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
            style: bodyStyle.copyWith(height: 1.2),
            cursorColor: _amber,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: bodyStyle.copyWith(color: secondary, height: 1.2),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
              isDense: true,
              filled: false,
              errorMaxLines: 3,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: border)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: border)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _amber, width: 2)),
              suffixIcon: password
                  ? IconButton(
                      tooltip: _isPasswordVisible
                          ? 'Ocultar contraseña'
                          : 'Mostrar contraseña',
                      onPressed: _isLoading
                          ? null
                          : () => setState(
                              () => _isPasswordVisible = !_isPasswordVisible),
                      icon: Icon(
                          _isPasswordVisible
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: secondary,
                          size: 22))
                  : null,
            ),
          )),
    ]);
  }
}

// Vector artwork from the Paper login; decorative, never a connection indicator.
class _ConnectionPainter extends CustomPainter {
  const _ConnectionPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 104, size.height / 92);
    final rings = Paint()
      ..color = const Color(0x29171717)
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(const Offset(55, 46), 42, rings);
    canvas.drawCircle(const Offset(55, 46), 32, rings);
    canvas.save();
    canvas.translate(55, 46);
    canvas.rotate(-0.174533);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(-26, -26, 52, 52), const Radius.circular(18)),
        Paint()..color = _LoginState._ink);
    canvas.restore();
    final signal = Path()
      ..moveTo(40, 43)
      ..cubicTo(48, 35, 60, 35, 68, 43)
      ..moveTo(45, 49)
      ..cubicTo(50, 44, 58, 44, 63, 49)
      ..moveTo(50, 55)
      ..cubicTo(52, 53, 55, 53, 57, 55);
    canvas.drawPath(
        signal,
        Paint()
          ..color = _LoginState._amber
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round);
    canvas.drawCircle(
        const Offset(54, 60), 2, Paint()..color = _LoginState._amber);
    canvas.drawCircle(const Offset(18, 25), 5, Paint()..color = Colors.white);
    canvas.drawCircle(
        const Offset(88, 72), 4, Paint()..color = _LoginState._ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ConnectionPainter oldDelegate) => false;
}
