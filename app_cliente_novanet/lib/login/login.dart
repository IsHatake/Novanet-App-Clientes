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
  static const _amber = Color(0xFFFAA81A);
  static const _ink = Color(0xFF171717);
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _auth = LocalAuthentication();
  String _cachedUsername = '';
  String _cachedPassword = '';
  bool _isPasswordVisible = false;
  bool _isBiometricSupported = false;
  bool _isPrincipal = true;
  bool _isLoading = false;

  bool get _canUseBiometrics =>
      _isBiometricSupported &&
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
    if (_username.text.isEmpty || _password.text.isEmpty) {
      CherryToast.warning(
        backgroundColor: colors.getbackcolor,
        title: Text('Llene los campos vacíos',
            style: TextStyle(color: colors.getdarkscolor)),
        borderRadius: 8,
      ).show(context);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    try {
      await fetchLogin(context, _username.text, _password.text, _isPrincipal,
          colors.getbackcolor, colors.getdarkscolor);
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
    final bodyStyle =
        GoogleFonts.inter(fontSize: 15, height: 23 / 15, color: foreground);
    final labelStyle = GoogleFonts.inter(
        textStyle: bodyStyle,
        fontSize: 14,
        height: 18 / 14,
        fontWeight: FontWeight.w600);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: background,
              systemNavigationBarIconBrightness:
                  dark ? Brightness.light : Brightness.dark),
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: background,
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 16, 28, 32),
                  child: DefaultTextStyle(
                    style: bodyStyle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8)),
                            child: Image.asset('images/logos.png',
                                excludeFromSemantics: true),
                          ),
                          const SizedBox(width: 10),
                          Text('novanet',
                              style: GoogleFonts.manrope(
                                  fontSize: 24,
                                  height: 30 / 24,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1.2,
                                  color: foreground)),
                          const Spacer(),
                          Flexible(
                              child: Text('MI CUENTA',
                                  textAlign: TextAlign.end,
                                  style: labelStyle.copyWith(
                                      color: secondary,
                                      fontSize: 12,
                                      height: 16 / 12,
                                      letterSpacing: 0.96,
                                      fontWeight: FontWeight.w600))),
                        ]),
                        const SizedBox(height: 28),
                        Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                                width: 32,
                                height: 4,
                                decoration: BoxDecoration(
                                    color: _amber,
                                    borderRadius: BorderRadius.circular(2)))),
                        const SizedBox(height: 10),
                        Text('Qué bueno\ntenerte de vuelta.',
                            style: GoogleFonts.manrope(
                                fontSize: 34,
                                height: 39 / 34,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.53,
                                color: foreground)),
                        const SizedBox(height: 10),
                        Text(
                            'Tus servicios, pagos y soporte.\nTodo en un solo lugar.',
                            style: bodyStyle.copyWith(color: secondary)),
                        const SizedBox(height: 26),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                              color: surface,
                              borderRadius: BorderRadius.circular(14)),
                          child: Row(children: [
                            _accountOption('Principal', true, foreground,
                                background, secondary, labelStyle),
                            _accountOption('Familiar', false, foreground,
                                background, secondary, labelStyle),
                          ]),
                        ),
                        const SizedBox(height: 24),
                        _field(
                            label: 'Usuario o correo electrónico',
                            hint: 'Ingresa tu usuario',
                            controller: _username,
                            focusNode: _usernameFocus,
                            labelStyle: labelStyle,
                            bodyStyle: bodyStyle,
                            secondary: secondary,
                            border: border),
                        const SizedBox(height: 18),
                        _field(
                            label: 'Contraseña',
                            hint: 'Ingresa tu contraseña',
                            controller: _password,
                            focusNode: _passwordFocus,
                            labelStyle: labelStyle,
                            bodyStyle: bodyStyle,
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
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 14),
                                    textStyle: labelStyle.copyWith(
                                        decoration: TextDecoration.underline)),
                                child:
                                    const Text('¿Olvidaste tu contraseña?'))),
                        const SizedBox(height: 10),
                        ElevatedButton(
                          onPressed: _isLoading ? null : _signIn,
                          style: ElevatedButton.styleFrom(
                              backgroundColor: _amber,
                              foregroundColor: _ink,
                              disabledBackgroundColor: _amber.withOpacity(0.6),
                              disabledForegroundColor: _ink,
                              elevation: 0,
                              minimumSize: const Size.fromHeight(56),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 16),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              textStyle: GoogleFonts.inter(
                                  textStyle: bodyStyle,
                                  fontSize: 16,
                                  height: 20 / 16,
                                  fontWeight: FontWeight.w700)),
                          child: Row(children: [
                            const Expanded(child: Text('Iniciar sesión')),
                            if (_isLoading)
                              const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: _ink))
                            else
                              const Icon(Icons.arrow_forward, size: 22),
                          ]),
                        ),
                        if (_canUseBiometrics)
                          TextButton.icon(
                              onPressed: _isLoading ? null : _authenticate,
                              icon: const Icon(Icons.fingerprint, size: 23),
                              label: const Text('Ingresar con huella'),
                              style: TextButton.styleFrom(
                                  foregroundColor: foreground,
                                  minimumSize: const Size.fromHeight(54),
                                  textStyle: labelStyle))
                        else
                          const SizedBox(height: 24),
                        Divider(height: 1, thickness: 1, color: border),
                        const SizedBox(height: 12),
                        Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: _isLoading
                                  ? null
                                  : () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              const QrCodeScanner())),
                              child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  child: Row(children: [
                                    Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                            color: surface,
                                            borderRadius:
                                                BorderRadius.circular(12)),
                                        child: Icon(Icons.qr_code_rounded,
                                            size: 23, color: foreground)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                          Text('¿Eres usuario familiar?',
                                              style: labelStyle),
                                          const SizedBox(height: 4),
                                          Text('Ingresa escaneando tu QR',
                                              style: bodyStyle.copyWith(
                                                  fontSize: 13,
                                                  height: 16 / 13,
                                                  color: secondary)),
                                        ])),
                                    const SizedBox(width: 8),
                                    Icon(Icons.chevron_right,
                                        size: 18, color: foreground),
                                  ])),
                            )),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _accountOption(String label, bool principal, Color foreground,
      Color background, Color secondary, TextStyle style) {
    final selected = _isPrincipal == principal;
    return Expanded(
        child: Semantics(
            selected: selected,
            child: TextButton(
                onPressed: _isLoading
                    ? null
                    : () => setState(() => _isPrincipal = principal),
                style: TextButton.styleFrom(
                    backgroundColor: selected ? foreground : Colors.transparent,
                    foregroundColor: selected ? background : secondary,
                    minimumSize: const Size(0, 40),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    textStyle: style),
                child: Text(label))));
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
      TextField(
        controller: controller,
        focusNode: focusNode,
        enabled: !_isLoading,
        obscureText: password && !_isPasswordVisible,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType:
            password ? TextInputType.visiblePassword : TextInputType.text,
        textInputAction: password ? TextInputAction.done : TextInputAction.next,
        onSubmitted: (_) {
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
                  onPressed: () =>
                      setState(() => _isPasswordVisible = !_isPasswordVisible),
                  icon: Icon(
                      _isPasswordVisible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: secondary,
                      size: 22))
              : null,
        ),
      ),
    ]);
  }
}
