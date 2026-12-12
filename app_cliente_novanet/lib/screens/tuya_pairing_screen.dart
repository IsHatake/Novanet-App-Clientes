import '../models/tuya_text.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../service/tuya_service.dart';
import '../widgets/tuya_page.dart';

class TuyaPairingScreen extends StatefulWidget {
  const TuyaPairingScreen({Key? key, required this.homeId}) : super(key: key);
  final int homeId;
  @override
  State<TuyaPairingScreen> createState() => _TuyaPairingScreenState();
}

class _TuyaPairingScreenState extends State<TuyaPairingScreen> {
  final _form = GlobalKey<FormState>();
  final _ssid = TextEditingController();
  final _password = TextEditingController();
  String _mode = 'ap';
  String? _qr, _error;
  bool _prepared = false, _busy = false, _pairing = false, _reset = false;
  bool _manualSsid = false;
  DateTime? _preparedAt;
  bool _linkRequired = false;
  Map<String, dynamic>? _accountChallenge;
  DateTime? _challengeUntil;
  StreamSubscription<Map<String, dynamic>>? _events;

  @override
  void initState() {
    super.initState();
    _events = TuyaService.deviceEvents.listen((event) {
      if (mounted && event['type'] == 'pairingQr') {
        setState(() => _qr = event['qr'] as String?);
      }
    }, onError: (Object error) {
      if (mounted) {
        setState(() => _error =
            'Se interrumpió la búsqueda. Cancela e inténtalo de nuevo.');
      }
    });
  }

  Future<bool> _permissions() async {
    final info = await DeviceInfoPlugin().androidInfo;
    final location = await Permission.locationWhenInUse.request();
    if (!location.isGranted) return false;
    if (info.version.sdkInt >= 33 &&
        !(await Permission.nearbyWifiDevices.request()).isGranted) {
      return false;
    }
    return true;
  }

  Future<void> _chooseWifi() => _run(() async {
        if (!(await Permission.locationWhenInUse.request()).isGranted) {
          throw PlatformException(
              code: 'WIFI_PERMISSION',
              message:
                  'Permite la ubicación precisa para encontrar redes Wi-Fi cercanas.');
        }
        final scan = await TuyaService.scanWifiNetworks();
        if (!mounted) return;
        final networks = (scan['networks'] as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
        final choice = await showModalBottomSheet<Map<String, dynamic>>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            showDragHandle: true,
            builder: (sheetContext) => SizedBox(
                height: MediaQuery.of(sheetContext).size.height * .7,
                child: Column(children: [
                  const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: Text('Elige tu red Wi-Fi',
                          style: TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold))),
                  const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Redes de 2.4 GHz para tu dispositivo')),
                  if (scan['cached'] == true)
                    const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                            'Estas son las últimas redes detectadas. Si falta la tuya, cierra y vuelve a buscar.')),
                  Expanded(
                      child: networks.isEmpty
                          ? const Center(
                              child: Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Text(
                                      'No encontramos redes de 2.4 GHz. Acércate al router y vuelve a buscar.',
                                      textAlign: TextAlign.center)))
                          : ListView.builder(
                              itemCount: networks.length,
                              itemBuilder: (_, index) {
                                final network = networks[index];
                                return ListTile(
                                    leading: const Icon(Icons.wifi),
                                    title: Text(network['ssid'] as String),
                                    subtitle: Text(network['connected'] == true
                                        ? 'Conectada en este teléfono · 2.4 GHz'
                                        : '2.4 GHz'),
                                    trailing: Icon(network['secured'] == true
                                        ? Icons.lock_outline
                                        : Icons.lock_open_outlined),
                                    onTap: () =>
                                        Navigator.pop(sheetContext, network));
                              })),
                  const Divider(height: 1),
                  ListTile(
                      leading: const Icon(Icons.settings_outlined),
                      title: const Text('Abrir ajustes Wi-Fi'),
                      onTap: () =>
                          Navigator.pop(sheetContext, {'settings': true})),
                  ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: const Text('Escribir una red oculta'),
                      onTap: () =>
                          Navigator.pop(sheetContext, {'manual': true})),
                ])));
        if (choice == null || !mounted) return;
        if (choice['settings'] == true) {
          await TuyaService.openWifiSettings();
          return;
        }
        setState(() {
          _manualSsid = choice['manual'] == true;
          if (!_manualSsid) {
            final ssid = choice['ssid'] as String;
            if (_ssid.text != ssid) _password.clear();
            _ssid.text = ssid;
          }
        });
      });

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on PlatformException catch (error) {
      if (mounted && error.code != 'PAIRING_CANCELLED') {
        if (error.code == 'ACCOUNT_LINK_REQUIRED') _linkRequired = true;
        if (error.code == 'ACCOUNT_CHANGED' ||
            error.code == 'VERIFICATION_EXPIRED') {
          _accountChallenge = null;
          _challengeUntil = null;
        }
        setState(() => _error =
            '${error.message ?? 'No se pudo agregar el equipo.'} (${error.code})');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'No se pudo completar la conexión. Revisa tu red e inténtalo de nuevo.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _pairing = false;
        });
      }
    }
  }

  Future<void> _prepare() async {
    if (!(_form.currentState?.validate() ?? false) || !_reset) return;
    FocusScope.of(context).unfocus();
    await _run(() async {
      if (_mode != 'camera' && !await _permissions()) {
        if (mounted) {
          setState(() => _error =
              'Permite el acceso a la ubicación y a los dispositivos Wi-Fi cercanos para agregar el equipo.');
        }
        return;
      }
      await TuyaService.preparePairing(widget.homeId, mode: _mode);
      if (mounted) {
        setState(() {
          _prepared = true;
          _linkRequired = false;
          _accountChallenge = null;
          _preparedAt = DateTime.now();
        });
      }
    });
  }

  Future<void> _verifyPersonalAccount() async {
    await _run(() async {
      if (_accountChallenge == null ||
          _challengeUntil?.isAfter(DateTime.now()) != true) {
        _accountChallenge = await TuyaService.requestAccountVerification();
        _challengeUntil = DateTime.now().add(const Duration(minutes: 5));
      }
      if (!mounted) return;
      var enteredCode = '';
      String? codeError;
      String? code;
      code = await showDialog<String>(
          context: context,
          builder: (dialogContext) => StatefulBuilder(
              builder: (context, setDialogState) => AlertDialog(
                    title: const Text('Confirma el correo de tu hogar'),
                    content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              'Enviamos un código a ${_accountChallenge!['maskedEmail']}. Así puedes usar correos distintos en Novanet y en Hogar inteligente.'),
                          const SizedBox(height: 16),
                          TextField(
                              onChanged: (value) => enteredCode = value,
                              autofocus: true,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(6)
                              ],
                              decoration: InputDecoration(
                                  labelText: 'Código de seis dígitos',
                                  errorText: codeError)),
                        ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Cancelar')),
                      FilledButton(
                          onPressed: () {
                            if (enteredCode.length == 6) {
                              Navigator.pop(dialogContext, enteredCode);
                            } else {
                              setDialogState(() =>
                                  codeError = 'Introduce los seis dígitos.');
                            }
                          },
                          child: const Text('Verificar'))
                    ],
                  )));
      if (code == null || !mounted) return;
      await TuyaService.confirmAccountVerification(_accountChallenge!, code);
      await TuyaService.preparePairing(widget.homeId, mode: _mode);
      if (mounted) {
        setState(() {
          _linkRequired = false;
          _accountChallenge = null;
          _prepared = true;
          _preparedAt = DateTime.now();
        });
      }
    });
  }

  Future<void> _start() async {
    if (!_prepared ||
        _preparedAt == null ||
        DateTime.now().difference(_preparedAt!).inSeconds >= 150) {
      setState(() {
        _prepared = false;
        _error =
            'La preparación venció. Conecta el teléfono a internet y prepara de nuevo la conexión.';
      });
      return;
    }
    await _run(() async {
      setState(() {
        _pairing = true;
        _qr = null;
      });
      try {
        final device = await TuyaService.startPairing(
            homeId: widget.homeId,
            ssid: _ssid.text,
            password: _password.text,
            mode: _mode);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                '${TuyaText.spanish(device['name'], fallback: 'Dispositivo')} agregado al hogar.')));
        Navigator.of(context).pop(device['homeId']);
      } finally {
        if (mounted) setState(() => _prepared = false);
      }
    });
  }

  Future<void> _cancel() async {
    try {
      await TuyaService.cancelPairing();
    } catch (_) {
      if (mounted) {
        setState(() =>
            _error = 'No se pudo detener la búsqueda. Inténtalo de nuevo.');
      }
    }
  }

  @override
  void dispose() {
    _events?.cancel();
    TuyaService.cancelPairing().catchError((Object _) {});
    _ssid.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TuyaPage(children: [
        const Icon(Icons.add_to_home_screen_outlined, size: 48),
        const SizedBox(height: 12),
        const Text('Agregar dispositivo',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Gilroy Heavy', fontSize: 24)),
        const SizedBox(height: 12),
        const Text(
            'El equipo quedará a nombre de Novanet y lo usarás desde tu cuenta mediante acceso compartido. Su protección frente a una nueva vinculación depende del fabricante.',
            textAlign: TextAlign.center),
        const SizedBox(height: 20),
        if (!_prepared && !_pairing) ...[
          DropdownButtonFormField<String>(
            value: _mode,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Método de conexión'),
            items: const [
              DropdownMenuItem(
                  value: 'ap', child: Text('Wi-Fi · punto de acceso (AP)')),
              DropdownMenuItem(
                  value: 'ez', child: Text('Wi-Fi · parpadeo rápido (EZ)')),
              DropdownMenuItem(
                  value: 'camera', child: Text('Cámara Wi-Fi · código QR'))
            ],
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) setState(() => _mode = value);
                  },
          ),
          const SizedBox(height: 16),
          const Text(
              'Conecta el teléfono a la red Wi-Fi de 2.4 GHz que usará el equipo. Si el dispositivo ya está vinculado a otra cuenta, revisa su manual antes de volver a configurarlo.'),
          const SizedBox(height: 16),
          Form(
              key: _form,
              child: Column(children: [
                TextFormField(
                    controller: _ssid,
                    enabled: !_busy,
                    readOnly: !_manualSsid,
                    onTap: _manualSsid ? null : _chooseWifi,
                    autocorrect: false,
                    decoration: InputDecoration(
                        labelText: 'Red Wi-Fi',
                        hintText: 'Selecciona tu red de 2.4 GHz',
                        prefixIcon: const Icon(Icons.wifi),
                        suffixIcon: IconButton(
                            tooltip: 'Buscar redes Wi-Fi',
                            onPressed: _busy ? null : _chooseWifi,
                            icon: const Icon(Icons.expand_more))),
                    validator: (value) => value?.trim().isNotEmpty == true
                        ? null
                        : 'Selecciona tu red Wi-Fi de 2.4 GHz.'),
                const SizedBox(height: 16),
                TextFormField(
                    controller: _password,
                    enabled: !_busy,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                        labelText: 'Contraseña de esa red Wi-Fi',
                        prefixIcon: Icon(Icons.lock_outline))),
              ])),
          const SizedBox(height: 12),
          CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _reset,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(_mode == 'ap'
                  ? 'El equipo está en modo AP (parpadeo lento), según su manual.'
                  : _mode == 'ez'
                      ? 'El equipo está en modo EZ (parpadeo rápido), según su manual.'
                      : 'La cámara está lista para leer un código QR, según su manual.'),
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _reset = value ?? false)),
          ElevatedButton(
              onPressed: _busy || !_reset ? null : _prepare,
              child: const Text('Preparar conexión')),
          const SizedBox(height: 12),
          const Text(
              'Para sensores Zigbee se necesita un concentrador compatible. Los equipos Bluetooth requieren su propio método de búsqueda.',
              textAlign: TextAlign.center),
        ],
        if (_linkRequired) ...[
          const SizedBox(height: 12),
          const Text(
              'Confirma el correo de Hogar inteligente para asociar ambas cuentas. No cambia ninguna contraseña.'),
          OutlinedButton.icon(
              onPressed: _busy ? null : _verifyPersonalAccount,
              icon: const Icon(Icons.mark_email_read_outlined),
              label: Text(_accountChallenge == null
                  ? 'Enviar código de verificación'
                  : 'Introducir código recibido')),
        ],
        if (_prepared && !_pairing) ...[
          Text(_mode == 'ap'
              ? 'Abre los ajustes Wi-Fi y conecta el teléfono al punto de acceso del equipo (por ejemplo SmartLife-…). Después regresa aquí y pulsa Buscar y agregar.'
              : _mode == 'camera'
                  ? 'Mantén el teléfono conectado a internet. Al iniciar se mostrará un código QR: acércalo a la lente de la cámara hasta que confirme la lectura.'
                  : 'Mantén el teléfono en la misma red de 2.4 GHz y el equipo con parpadeo rápido. Después pulsa Buscar y agregar.'),
          const SizedBox(height: 16),
          if (_mode == 'ap')
            OutlinedButton.icon(
                onPressed:
                    _busy ? null : () => _run(TuyaService.openWifiSettings),
                icon: const Icon(Icons.wifi),
                label: const Text('Abrir ajustes Wi-Fi')),
          ElevatedButton(
              onPressed: _busy ? null : _start,
              child: const Text('Buscar y agregar')),
          TextButton(
              onPressed: _busy
                  ? null
                  : () async {
                      await _cancel();
                      if (mounted) {
                        setState(() {
                          _prepared = false;
                          _qr = null;
                        });
                      }
                    },
              child: const Text('Cambiar configuración')),
        ],
        if (_pairing) ...[
          const SizedBox(height: 16),
          if (_qr != null) ...[
            Center(
                child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(12),
                    child: QrImageView(
                        data: _qr!, size: 230, backgroundColor: Colors.white))),
            const SizedBox(height: 12),
            const Text(
                'Muestra este código a la cámara. Contiene los datos de tu red; no lo compartas.',
                textAlign: TextAlign.center),
          ],
          const Text(
              'Buscando y conectando el equipo… Puede tardar hasta dos minutos.',
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(
              onPressed: _cancel, child: const Text('Cancelar búsqueda')),
        ],
        if (_busy)
          const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator())),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(_error!, style: const TextStyle(color: Colors.red))),
      ]);
}
