// ignore_for_file: unused_import

import 'package:app_cliente_novanet/home/seealltransaction.dart';
import 'package:app_cliente_novanet/login/login.dart';
import 'package:app_cliente_novanet/profile/editprofile.dart';
import 'package:app_cliente_novanet/screens/productos/productos_ui.dart';
import 'package:app_cliente_novanet/screens/qrgenerator.dart';
import 'package:app_cliente_novanet/screens/referidos_screen.dart';
import 'package:app_cliente_novanet/screens/users_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/colornotifire.dart';
import 'forgotpassword.dart';
import 'profile_icons.dart';

class Profile extends StatefulWidget {
  final bool fbprincipal;
  const Profile({Key? key, required this.fbprincipal}) : super(key: key);

  @override
  State<Profile> createState() => _ProfileState();
}

final RouteObserver<PageRoute> routeObserver = RouteObserver<PageRoute>();

class _ProfileState extends State<Profile> with RouteAware {
  String fcNombreUsuario = '';
  String fcUsuarioAcceso = '';
  String fcFoto = '';

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      fcUsuarioAcceso = prefs.getString('fcUsuarioAcceso') ?? '';
      fcNombreUsuario = prefs.getString('fcNombreUsuario') ?? '';
      fcFoto = prefs.getString('fcURLFotoPersonalizda') ?? '';
    });
  }

  Future<void> _loadDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    context.read<ColorNotifire>().setIsDark = prefs.getBool('setIsDark') ?? false;
  }

  Future<void> _setDarkMode(bool value) async {
    context.read<ColorNotifire>().setIsDark = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('setIsDark', value);
  }

  @override
  void initState() {
    super.initState();
    _loadData();
    _loadDarkMode();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() {
    _loadData();
  }

  void _open(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (context) => page));
  }

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: c.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: c.background,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 20, 4),
              child: Row(children: [
                IconButton(
                  tooltip: 'Regresar',
                  onPressed: () => Navigator.maybePop(context),
                  icon: ProfileIcon(PfIcons.arrowLeft, size: 22, color: c.text),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: Text('Mi perfil',
                      style: pText(c.text,
                          size: 17, weight: FontWeight.w700, height: 24 / 17)),
                ),
              ]),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                    children: [
                      _identity(c),
                      const SizedBox(height: 26),
                      _section(c, 'TU CUENTA', [
                        _option(c,
                            icon: PfIcons.user,
                            title: 'Información personal',
                            help: 'Edita tus datos y foto',
                            onTap: () => _open(const EditProfile())),
                        _option(c,
                            icon: PfIcons.history,
                            title: 'Historial de transacciones',
                            help: 'Consulta tus movimientos',
                            onTap: () => _open(const Seealltransaction())),
                      ]),
                      if (widget.fbprincipal) ...[
                        const SizedBox(height: 26),
                        _section(c, 'COMPARTE NOVANET', [
                          _option(c,
                              icon: PfIcons.gift,
                              title: 'Referidos',
                              help: 'Invita a alguien a conectarse',
                              onTap: () => _open(const referidos_Screen())),
                          _option(c,
                              icon: PfIcons.users,
                              title: 'Usuarios',
                              help: 'Administra tu cuenta familiar',
                              onTap: () => _open(usuarios_Screen(
                                  fbprincipal: widget.fbprincipal))),
                          _option(c,
                              icon: PfIcons.qr,
                              title: 'Compartir con un familiar',
                              help: 'Muestra tu código QR',
                              onTap: () => _open(const QrCodeGenerator())),
                        ]),
                      ],
                      const SizedBox(height: 26),
                      _section(c, 'PREFERENCIAS Y SEGURIDAD', [
                        _option(c,
                            icon: PfIcons.moon,
                            title: 'Modo oscuro',
                            help: 'Una apariencia a tu medida',
                            onTap: () => _setDarkMode(!c.dark),
                            trailing: _ThemeSwitch(
                                value: c.dark, onChanged: _setDarkMode)),
                        _option(c,
                            icon: PfIcons.key,
                            title: 'Cambiar contraseña',
                            help: 'Protege el acceso a tu cuenta',
                            onTap: () => _open(const ForgotPassword())),
                      ]),
                      const SizedBox(height: 26),
                      _logoutButton(c),
                    ],
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- identity

  String get _initials {
    final source = fcNombreUsuario.trim().isNotEmpty
        ? fcNombreUsuario.trim()
        : fcUsuarioAcceso.trim();
    if (source.isEmpty) return '';
    final words = source
        .split(RegExp(r'[\s._-]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length == 1) {
      final w = words.first;
      return (w.length > 1 ? w.substring(0, 2) : w).toUpperCase();
    }
    return (words.first.substring(0, 1) + words[1].substring(0, 1))
        .toUpperCase();
  }

  Widget _identity(PColors c) {
    final initials = Center(
      child: _initials.isEmpty
          ? ProfileIcon(PfIcons.user, size: 34, color: c.muted)
          : Text(_initials,
              style: GoogleFonts.manrope(
                  fontSize: 28, fontWeight: FontWeight.w800, color: c.text)),
    );
    return Column(children: [
      Semantics(
        label: 'Foto de perfil',
        button: fcFoto.isNotEmpty,
        child: GestureDetector(
          onTap: fcFoto.isEmpty ? null : () => _showPhoto(c),
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: c.tile,
              shape: BoxShape.circle,
              border: Border.all(color: PColors.orange, width: 2),
            ),
            child: ClipOval(
              child: fcFoto.isEmpty
                  ? initials
                  : Image.network(
                      fcFoto,
                      fit: BoxFit.cover,
                      width: 80,
                      height: 80,
                      errorBuilder: (context, error, stack) => initials,
                    ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
            color: c.surface, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          ProfileIcon(
              widget.fbprincipal ? PfIcons.shieldCheck : PfIcons.users,
              size: 13,
              color: c.accent),
          const SizedBox(width: 5),
          Text(widget.fbprincipal ? 'Cuenta principal' : 'Usuario familiar',
              style: pText(c.accent, size: 10, weight: FontWeight.w600)),
        ]),
      ),
      const SizedBox(height: 10),
      Text(fcNombreUsuario,
          textAlign: TextAlign.center,
          style: GoogleFonts.manrope(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: c.text)),
      if (fcUsuarioAcceso.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(fcUsuarioAcceso,
            textAlign: TextAlign.center,
            style: pText(c.muted, size: 13, height: 18 / 13)),
      ],
    ]);
  }

  void _showPhoto(PColors c) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: AspectRatio(
            aspectRatio: 1,
            child: ClipOval(
              child: Image.network(fcFoto,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) =>
                      Container(color: c.tile)),
            ),
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------------- options

  Widget _section(PColors c, String title, List<Widget> options) {
    final rows = <Widget>[];
    for (var i = 0; i < options.length; i++) {
      if (i > 0) {
        rows.add(Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Divider(height: 1, thickness: 1, color: c.border),
        ));
      }
      rows.add(options[i]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title,
          style: pText(c.muted, size: 10, weight: FontWeight.w600, height: 1.4)),
      const SizedBox(height: 10),
      Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Column(children: rows),
      ),
    ]);
  }

  Widget _option(PColors c,
      {required String icon,
      required String title,
      required String help,
      required VoidCallback onTap,
      Widget? trailing}) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(children: [
          ProfileIcon(icon, size: 21, color: c.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: pText(c.text,
                      size: 13, weight: FontWeight.w600, height: 18 / 13)),
              const SizedBox(height: 3),
              Text(help, style: pText(c.muted, size: 11, height: 15 / 11)),
            ]),
          ),
          const SizedBox(width: 12),
          trailing ?? ProfileIcon(PfIcons.chevronRight, size: 16, color: c.muted),
        ]),
      ),
    );
  }

  Widget _logoutButton(PColors c) {
    return Center(
      child: TextButton(
        onPressed: _confirmLogout,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.all(14),
          foregroundColor: c.accent,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          ProfileIcon(PfIcons.logOut, size: 18, color: c.accent),
          const SizedBox(width: 10),
          Text('Cerrar sesión',
              style: pText(c.accent, size: 13, weight: FontWeight.w600)),
        ]),
      ),
    );
  }

  // ------------------------------------------------------------------ logout

  Future<void> _confirmLogout() async {
    final salir = await showDialog<bool>(
      context: context,
      builder: (context) => const _LogoutDialog(),
    );
    if (salir == true && mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const Login()),
        (route) => false,
      );
    }
  }
}

/// "¿Cerrar sesión?" confirmation: returns true when the user leaves.
class _LogoutDialog extends StatelessWidget {
  const _LogoutDialog({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: c.border, width: 1),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                ProfileIcon(PfIcons.logOut, size: 28, color: c.accent),
                const Spacer(),
                Semantics(
                  button: true,
                  label: 'Cerrar',
                  child: InkResponse(
                    onTap: () => Navigator.pop(context, false),
                    radius: 22,
                    child: ProfileIcon(PfIcons.close, size: 20, color: c.muted),
                  ),
                ),
              ]),
              const SizedBox(height: 20),
              Text('¿Cerrar sesión?',
                  style: GoogleFonts.manrope(
                      fontSize: 25, fontWeight: FontWeight.w800, color: c.text)),
              const SizedBox(height: 20),
              Text('Tendrás que volver a iniciar sesión para acceder a tu cuenta.',
                  style: pText(c.muted, size: 14, height: 21 / 14)),
              const SizedBox(height: 20),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context, false),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PColors.orange,
                    foregroundColor: PColors.ink,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text('Seguir en mi cuenta',
                      style:
                          pText(PColors.ink, size: 14, weight: FontWeight.w600)),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 48,
                child: TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: TextButton.styleFrom(
                    foregroundColor: c.accent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text('Cerrar sesión',
                      style: pText(c.accent, size: 14, weight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 44 × 26 pill switch from the design.
class _ThemeSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const _ThemeSwitch({Key? key, required this.value, required this.onChanged})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    return Semantics(
      toggled: value,
      label: 'Modo oscuro',
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 44,
          height: 26,
          padding: const EdgeInsets.all(3),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: value ? PColors.orange : c.tile,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: value ? PColors.ink : c.muted,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}
