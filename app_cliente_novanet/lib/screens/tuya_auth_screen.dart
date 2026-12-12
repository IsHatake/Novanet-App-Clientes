import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';

import '../service/tuya_service.dart';
import '../utils/colornotifire.dart';
import '../widgets/tuya_page.dart';
import 'tuya_devices_screen.dart';

enum _AuthMode { login, register, reset }

class TuyaAuthScreen extends StatefulWidget {
  const TuyaAuthScreen({Key? key}) : super(key: key);

  static const routeName = '/hogar-inteligente';

  @override
  State<TuyaAuthScreen> createState() => _TuyaAuthScreenState();
}

class _TuyaAuthScreenState extends State<TuyaAuthScreen>
    with WidgetsBindingObserver {
  final _form = GlobalKey<FormState>();
  final _country = TextEditingController(text: '504');
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  _AuthMode _mode = _AuthMode.login;
  Map<String, String>? _user;
  bool _busy = true;
  bool _consent = false;
  bool _connected = false;
  bool _obscure = true;
  String? _error;
  int _resendSeconds = 0;
  Timer? _resendTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restore();
  }

  Future<void> _restore() async {
    await _run(() async {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      _country.text = prefs.getString('tuyaCountryCode') ?? '504';
      _consent = prefs.getBool('tuyaConsentGranted') ?? false;
      if (_consent) await _connect();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _connected && !_busy) {
      _run(_refreshUser);
    }
  }

  Future<void> _refreshUser() async {
    final user = await TuyaService.getCurrentUser();
    if (mounted) setState(() => _user = user);
  }

  Future<void> _connect() async {
    await TuyaService.initialize();
    _connected = true;
    await _refreshUser();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('tuyaConsentGranted', true);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _error =
            '${error.message ?? 'No se pudo conectar con el servicio.'} (${error.code})');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'No se pudo completar la operación. Revisa tu conexión e inténtalo de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _validIdentity() {
    final country = _country.text.trim();
    final email = _email.text.trim();
    if (!RegExp(r'^\d{1,4}$').hasMatch(country) ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(
          () => _error = 'Revisa el código de país y tu correo electrónico.');
      return false;
    }
    return true;
  }

  Future<void> _sendCode() async {
    if (!_consent || !_validIdentity()) return;
    await _run(() async {
      if (!_connected) await _connect();
      await TuyaService.sendEmailCode(
        countryCode: _country.text.trim(),
        email: _email.text.trim(),
        resetPassword: _mode == _AuthMode.reset,
      );
      if (!mounted) return;
      _resendSeconds = 60;
      _resendTimer?.cancel();
      _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || _resendSeconds <= 1) {
          timer.cancel();
          if (mounted) setState(() => _resendSeconds = 0);
        } else {
          setState(() => _resendSeconds--);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Código enviado. Revisa también el correo no deseado.')),
      );
    });
  }

  Future<void> _submit() async {
    if (!_consent || !(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    await _run(() async {
      if (!_connected) await _connect();
      final country = _country.text.trim();
      final email = _email.text.trim();
      if (_mode == _AuthMode.reset) {
        await TuyaService.resetEmailPassword(
          countryCode: country,
          email: email,
          password: _password.text,
          code: _code.text.trim(),
        );
        _password.clear();
        _code.clear();
        if (!mounted) return;
        setState(() => _mode = _AuthMode.login);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('Contraseña actualizada. Ya puedes iniciar sesión.')),
        );
        return;
      }
      if (_mode == _AuthMode.register) {
        await TuyaService.registerEmail(
          countryCode: country,
          email: email,
          password: _password.text,
          code: _code.text.trim(),
        );
        // Registration behavior can vary by SDK; use an explicit login.
        if (mounted) setState(() => _mode = _AuthMode.login);
      }
      await TuyaService.loginEmail(
        countryCode: country,
        email: email,
        password: _password.text,
      );
      _password.clear();
      _code.clear();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('tuyaCountryCode', country);
      await _refreshUser();
    });
  }

  void _changeMode(_AuthMode mode) {
    setState(() {
      _mode = mode;
      _error = null;
      _password.clear();
      _code.clear();
    });
    _form.currentState?.reset();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _resendTimer?.cancel();
    _country.dispose();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_user != null) {
      return TuyaDevicesScreen(
        user: _user!,
        onLogout: () async {
          await TuyaService.logout();
          _password.clear();
          _code.clear();
          if (mounted) setState(() => _user = null);
        },
        onSessionExpired: () {
          if (mounted) setState(() => _user = null);
        },
      );
    }
    final colors = context.watch<ColorNotifire>();
    final registering = _mode == _AuthMode.register;
    final resetting = _mode == _AuthMode.reset;
    final needsCode = registering || resetting;
    return TuyaPage(children: [
      Center(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration:
              const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: Image.asset('images/logos.png', height: 64, width: 64),
        ),
      ),
      const SizedBox(height: 16),
      ...[
        Text(
            resetting
                ? 'Recuperar acceso'
                : registering
                    ? 'Crear cuenta'
                    : 'Accede a tu hogar',
            style: TextStyle(
                fontFamily: 'Gilroy Heavy',
                fontSize: 24,
                color: colors.getdarkscolor),
            textAlign: TextAlign.center),
        const SizedBox(height: 12),
        const Text(
            'Administra tu hogar desde Novanet. '
            'Inicia sesión con tu cuenta de hogar inteligente.',
            textAlign: TextAlign.center),
        const SizedBox(height: 24),
        Form(
          key: _form,
          child: Column(children: [
            TextFormField(
              controller: _country,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Código internacional del país',
                prefixIcon: Icon(Icons.public_outlined),
                prefixText: '+',
                helperText: 'Honduras: 504. Usa siempre el país de tu cuenta.',
              ),
              validator: (value) =>
                  RegExp(r'^\d{1,4}$').hasMatch(value?.trim() ?? '')
                      ? null
                      : 'Introduce un código de país válido.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              enabled: !_busy,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  prefixIcon: Icon(Icons.email_outlined)),
              validator: (value) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                      .hasMatch(value?.trim() ?? '')
                  ? null
                  : 'Introduce un correo válido.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              enabled: !_busy,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.lock_outline),
                labelText: resetting ? 'Nueva contraseña' : 'Contraseña',
                suffixIcon: IconButton(
                  tooltip:
                      _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon:
                      Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                ),
              ),
              validator: (value) =>
                  (value ?? '').isEmpty ? 'Introduce tu contraseña.' : null,
            ),
            if (needsCode) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _code,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Código de verificación'),
                validator: (value) => (value?.trim() ?? '').isEmpty
                    ? 'Introduce el código recibido por correo.'
                    : null,
              ),
              TextButton(
                onPressed:
                    _busy || !_consent || _resendSeconds > 0 ? null : _sendCode,
                child: Text(_resendSeconds > 0
                    ? 'Reenviar en $_resendSeconds s'
                    : 'Enviar código al correo'),
              ),
            ],
            const SizedBox(height: 16),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _consent,
              onChanged: _busy
                  ? null
                  : (value) async {
                      setState(() => _consent = value ?? false);
                      if (value != true) {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setBool('tuyaConsentGranted', false);
                      }
                    },
              title:
                  const Text('Autorizo conectar el hogar inteligente con Tuya '
                      'para gestionar mi cuenta y mis dispositivos.'),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _busy || !_consent ? null : _submit,
                child: Text(resetting
                    ? 'Actualizar contraseña'
                    : registering
                        ? 'Crear cuenta'
                        : 'Iniciar sesión'),
              ),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _changeMode(registering || resetting
                      ? _AuthMode.login
                      : _AuthMode.register),
              child: Text(registering || resetting
                  ? 'Ya tengo cuenta'
                  : 'Crear una cuenta de hogar inteligente'),
            ),
            if (!registering && !resetting)
              TextButton(
                onPressed: _busy ? null : () => _changeMode(_AuthMode.reset),
                child: const Text('Olvidé mi contraseña'),
              ),
          ]),
        ),
      ],
      if (_busy) ...[
        const SizedBox(height: 20),
        const Center(child: CircularProgressIndicator()),
      ],
      if (_error != null) ...[
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          child: Text(_error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      ],
    ]);
  }
}
