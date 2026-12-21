import 'dart:async';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/tuya_text.dart';
import '../service/tuya_service.dart';
import '../widgets/tuya_page.dart';

/// Detects temporary Wi-Fi hotspots broadcast by Tuya/SmartLife devices in AP
/// pairing mode so they can be surfaced as nearby devices instead of home Wi-Fi.
bool isTuyaDeviceHotspot(String ssid) {
  final value = ssid.trim();
  return RegExp(
    r'^(SmartLife|SL|TuyaSmart|Tuya)[-_][A-Za-z0-9]{4,}$',
    caseSensitive: false,
  ).hasMatch(value);
}

enum _PairingStep { discover, wifi, apConnect, connecting, success }

class _DiscoveredDevice {
  const _DiscoveredDevice({
    required this.id,
    required this.source,
    required this.name,
    this.uuid,
    this.icon,
    this.hotspotSsid,
    this.requiresWifi = true,
  });

  final String id;
  final String source; // 'ble' or 'ap'
  final String name;
  final String? uuid;
  final String? icon;
  final String? hotspotSsid;
  final bool requiresWifi;

  _DiscoveredDevice copyWith({String? name, String? icon}) => _DiscoveredDevice(
        id: id,
        source: source,
        name: name ?? this.name,
        uuid: uuid,
        icon: icon ?? this.icon,
        hotspotSsid: hotspotSsid,
        requiresWifi: requiresWifi,
      );
}

class TuyaPairingScreen extends StatefulWidget {
  const TuyaPairingScreen({Key? key, required this.homeId}) : super(key: key);
  final int homeId;

  @override
  State<TuyaPairingScreen> createState() => _TuyaPairingScreenState();
}

class _TuyaPairingScreenState extends State<TuyaPairingScreen>
    with SingleTickerProviderStateMixin {
  final _form = GlobalKey<FormState>();
  final _ssid = TextEditingController();
  final _password = TextEditingController();

  late final AnimationController _radarController;

  _PairingStep _step = _PairingStep.discover;
  String _mode = 'ez'; // 'combo', 'camera', 'ez', 'ap'
  _DiscoveredDevice? _selectedDevice;
  final List<_DiscoveredDevice> _discovered = [];
  List<Map<String, dynamic>> _cachedHomeNetworks = [];

  String? _qr;
  String? _error;
  String? _discoveryNotice;
  String _statusMessage = 'Preparando conexión segura…';
  String? _addedDeviceName;
  int? _addedHomeId;

  bool _scanning = false;
  bool _busy = false;
  bool _obscurePassword = true;
  bool _manualSsid = false;
  bool _prepared = false;
  DateTime? _preparedAt;
  bool _linkRequired = false;
  Map<String, dynamic>? _accountChallenge;
  DateTime? _challengeUntil;

  int _remainingSeconds = 120;
  Timer? _countdownTimer;
  Timer? _discoveryTimeout;
  StreamSubscription<Map<String, dynamic>>? _events;

  @override
  void initState() {
    super.initState();
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _events = TuyaService.deviceEvents.listen(
      _onNativeEvent,
      onError: (Object _) {
        if (mounted && _step == _PairingStep.connecting) {
          setState(() => _error =
              'Se interrumpió la búsqueda. Cancela e inténtalo de nuevo.');
        }
      },
    );
    _autoStartDiscoveryIfPermitted();
  }

  void _onNativeEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    final type = event['type'];
    if (type == 'pairingQr') {
      setState(() {
        _qr = event['qr'] as String?;
        _statusMessage = 'Muestra este código QR frente a la lente de la cámara.';
      });
    } else if (type == 'pairingProgress') {
      setState(() {
        _statusMessage = 'Dispositivo encontrado. Registrando en tu hogar…';
      });
    } else if (type == 'discoveredDevice') {
      final uuid = (event['uuid'] as String?)?.trim() ?? '';
      if (uuid.isEmpty) return;
      final incomingName = TuyaText.spanish(
        event['name'],
        fallback: 'Dispositivo inteligente',
      );
      final incomingIcon = event['icon'] as String?;
      final requiresWifi = event['requiresWifi'] != false;
      setState(() {
        final index = _discovered.indexWhere((d) => d.id == 'ble:$uuid');
        if (index >= 0) {
          final existing = _discovered[index];
          _discovered[index] = existing.copyWith(
            name: event['name'] != null ? incomingName : existing.name,
            icon: incomingIcon ?? existing.icon,
          );
        } else {
          _discovered.insert(
            0,
            _DiscoveredDevice(
              id: 'ble:$uuid',
              source: 'ble',
              name: incomingName,
              uuid: uuid,
              icon: incomingIcon,
              requiresWifi: requiresWifi,
            ),
          );
        }
      });
    }
  }

  Future<int> _androidSdkInt() async {
    try {
      final info = await DeviceInfoPlugin().androidInfo;
      return info.version.sdkInt;
    } catch (_) {
      return 30;
    }
  }

  Future<void> _autoStartDiscoveryIfPermitted() async {
    try {
      final location = await Permission.locationWhenInUse.status;
      if (!location.isGranted) {
        if (mounted) {
          setState(() => _discoveryNotice =
              'Activa los permisos de ubicación y Bluetooth para buscar equipos cercanos automáticamente.');
        }
        return;
      }
      await _startLocalDiscovery(requestPermissions: false);
    } catch (_) {
      // Permission status may be unavailable in test environments.
    }
  }

  Future<bool> _ensureDiscoveryPermissions({required bool request}) async {
    final sdkInt = await _androidSdkInt();
    final locationStatus = request
        ? await Permission.locationWhenInUse.request()
        : await Permission.locationWhenInUse.status;
    if (!locationStatus.isGranted) return false;
    if (sdkInt >= 31 && request) {
      await Permission.bluetoothScan.request();
      await Permission.bluetoothConnect.request();
    }
    if (sdkInt >= 33 && request) {
      await Permission.nearbyWifiDevices.request();
    }
    return true;
  }

  Future<bool> _ensurePairingPermissions() async {
    final sdkInt = await _androidSdkInt();
    final location = await Permission.locationWhenInUse.request();
    if (!location.isGranted) return false;
    if (sdkInt >= 33 &&
        !(await Permission.nearbyWifiDevices.request()).isGranted) {
      return false;
    }
    if (_mode == 'combo' && sdkInt >= 31) {
      final scan = await Permission.bluetoothScan.request();
      final connect = await Permission.bluetoothConnect.request();
      if (!scan.isGranted || !connect.isGranted) return false;
    }
    return true;
  }

  Future<void> _startLocalDiscovery({bool requestPermissions = true}) async {
    if (_scanning) return;
    setState(() {
      _error = null;
      _discoveryNotice = null;
    });

    final permitted =
        await _ensureDiscoveryPermissions(request: requestPermissions);
    if (!mounted) return;
    if (!permitted) {
      setState(() {
        _discoveryNotice =
            'Permite la ubicación y Bluetooth para buscar dispositivos cercanos automáticamente.';
      });
      return;
    }

    setState(() => _scanning = true);
    _radarController.repeat();
    _discoveryTimeout?.cancel();
    _discoveryTimeout = Timer(const Duration(seconds: 60), () {
      if (mounted && _scanning) _stopLocalDiscovery();
    });

    // 1. Start native BLE/Combo auto-discovery (best effort).
    try {
      final ble = await TuyaService.startLocalDiscovery(timeoutMs: 60000);
      if (mounted && ble['started'] != true) {
        final reason = ble['reason'];
        if (reason == 'BLE_DISABLED') {
          setState(() => _discoveryNotice =
              'Activa el Bluetooth del teléfono para detectar más equipos cercanos.');
        }
      }
    } catch (_) {
      // BLE may be unavailable; continue with Wi-Fi hotspot detection.
    }

    // 2. Scan nearby 2.4 GHz Wi-Fi networks to detect both Tuya AP hotspots
    //    and pre-fill the user's currently connected home network.
    try {
      final scan = await TuyaService.scanWifiNetworks();
      if (!mounted) return;
      _processWifiScan(scan);
    } on PlatformException catch (e) {
      if (mounted && _discoveryNotice == null && _discovered.isEmpty) {
        setState(() => _discoveryNotice = e.message);
      }
    } catch (_) {
      // Ignore Wi-Fi scan errors during passive local discovery.
    }
  }

  void _processWifiScan(Map<String, dynamic> scan, {bool autoFillSsid = true}) {
    final raw = (scan['networks'] as List? ?? [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
    final homeNetworks = <Map<String, dynamic>>[];
    for (final net in raw) {
      final ssid = '${net['ssid'] ?? ''}'.trim();
      if (ssid.isEmpty) continue;
      if (isTuyaDeviceHotspot(ssid)) {
        final id = 'ap:$ssid';
        if (!_discovered.any((d) => d.id == id)) {
          _discovered.add(_DiscoveredDevice(
            id: id,
            source: 'ap',
            name: 'Dispositivo Wi-Fi cercano',
            hotspotSsid: ssid,
          ));
        }
      } else {
        homeNetworks.add(net);
      }
    }
    _cachedHomeNetworks = homeNetworks;
    if (autoFillSsid && _ssid.text.trim().isEmpty && !_manualSsid) {
      final connected = homeNetworks.where((n) => n['connected'] == true);
      if (connected.isNotEmpty) {
        _ssid.text = '${connected.first['ssid']}';
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _stopLocalDiscovery() async {
    _discoveryTimeout?.cancel();
    _discoveryTimeout = null;
    if (_radarController.isAnimating) {
      _radarController.stop();
    }
    if (mounted && _scanning) {
      setState(() => _scanning = false);
    }
    try {
      await TuyaService.stopLocalDiscovery();
    } catch (_) {
      // Best-effort stop.
    }
  }

  void _selectDiscovered(_DiscoveredDevice device) {
    _stopLocalDiscovery();
    setState(() {
      _selectedDevice = device;
      _mode = device.source == 'ble' ? 'combo' : 'ap';
      _step = _PairingStep.wifi;
      _error = null;
      _prepared = false;
      _linkRequired = false;
    });
  }

  void _selectManualMode(String mode) {
    _stopLocalDiscovery();
    setState(() {
      _selectedDevice = null;
      _mode = mode;
      _step = _PairingStep.wifi;
      _error = null;
      _prepared = false;
      _linkRequired = false;
    });
  }

  Future<void> _chooseWifi() => _run(() async {
        if (!(await Permission.locationWhenInUse.request()).isGranted) {
          throw PlatformException(
            code: 'WIFI_PERMISSION',
            message:
                'Permite la ubicación precisa para encontrar redes Wi-Fi cercanas.',
          );
        }
        final scan = await TuyaService.scanWifiNetworks();
        if (!mounted) return;
        _processWifiScan(scan, autoFillSsid: false);
        final networks = _cachedHomeNetworks;
        final choice = await showModalBottomSheet<Map<String, dynamic>>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (sheetContext) => SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .7,
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Elige tu red Wi-Fi',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('Redes de 2.4 GHz para tu dispositivo'),
                ),
                if (scan['cached'] == true)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                    child: Text(
                      'Estas son las últimas redes detectadas. Si falta la tuya, cierra y vuelve a buscar.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                Expanded(
                  child: networks.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No encontramos redes de 2.4 GHz. Acércate al router y vuelve a buscar.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.builder(
                          itemCount: networks.length,
                          itemBuilder: (_, index) {
                            final network = networks[index];
                            return ListTile(
                              leading: const Icon(Icons.wifi),
                              title: Text(network['ssid'] as String),
                              subtitle: Text(
                                network['connected'] == true
                                    ? 'Conectada en este teléfono · 2.4 GHz'
                                    : '2.4 GHz',
                              ),
                              trailing: Icon(
                                network['secured'] == true
                                    ? Icons.lock_outline
                                    : Icons.lock_open_outlined,
                              ),
                              onTap: () =>
                                  Navigator.pop(sheetContext, network),
                            );
                          },
                        ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Abrir ajustes Wi-Fi'),
                  onTap: () => Navigator.pop(sheetContext, {'settings': true}),
                ),
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Escribir una red oculta'),
                  onTap: () => Navigator.pop(sheetContext, {'manual': true}),
                ),
              ],
            ),
          ),
        );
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
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _continueFromWifi() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    await _run(() async {
      if (_mode != 'camera' && !await _ensurePairingPermissions()) {
        if (mounted) {
          setState(() => _error =
              'Permite el acceso a la ubicación, Wi-Fi cercano y Bluetooth para agregar el equipo.');
        }
        return;
      }
      await TuyaService.preparePairing(widget.homeId, mode: _mode);
      if (!mounted) return;
      setState(() {
        _prepared = true;
        _linkRequired = false;
        _accountChallenge = null;
        _preparedAt = DateTime.now();
      });

      if (_mode == 'ap') {
        setState(() => _step = _PairingStep.apConnect);
        return;
      }

      // For combo, camera QR, and EZ, the phone stays on the internet so we
      // start pairing immediately without an extra manual step.
      await _executePairing();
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
      final code = await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Confirma el correo de tu hogar'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Enviamos un código a ${_accountChallenge!['maskedEmail']}. Así puedes usar correos distintos en Novanet y en Hogar inteligente.',
                ),
                const SizedBox(height: 16),
                TextField(
                  onChanged: (value) => enteredCode = value,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: InputDecoration(
                    labelText: 'Código de seis dígitos',
                    errorText: codeError,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () {
                  if (enteredCode.length == 6) {
                    Navigator.pop(dialogContext, enteredCode);
                  } else {
                    setDialogState(
                        () => codeError = 'Introduce los seis dígitos.');
                  }
                },
                child: const Text('Verificar'),
              ),
            ],
          ),
        ),
      );
      if (code == null || !mounted) return;
      await TuyaService.confirmAccountVerification(_accountChallenge!, code);
      await TuyaService.preparePairing(widget.homeId, mode: _mode);
      if (!mounted) return;
      setState(() {
        _linkRequired = false;
        _accountChallenge = null;
        _prepared = true;
        _preparedAt = DateTime.now();
      });
      if (_mode == 'ap') {
        setState(() => _step = _PairingStep.apConnect);
      } else {
        await _executePairing();
      }
    });
  }

  Future<void> _startApPairing() async {
    if (!_prepared ||
        _preparedAt == null ||
        DateTime.now().difference(_preparedAt!).inSeconds >= 150) {
      setState(() {
        _prepared = false;
        _step = _PairingStep.wifi;
        _error =
            'La preparación venció. Conecta el teléfono a tu Wi-Fi con internet e inténtalo de nuevo.';
      });
      return;
    }
    await _run(_executePairing);
  }

  Future<void> _executePairing() async {
    _startCountdown();
    setState(() {
      _step = _PairingStep.connecting;
      _qr = null;
      _error = null;
      _statusMessage = _mode == 'camera'
          ? 'Generando código QR de conexión…'
          : _mode == 'combo'
              ? 'Conectando por Bluetooth y enviando tu red Wi-Fi…'
              : 'Buscando el dispositivo y enviando tu red Wi-Fi…';
    });
    try {
      final device = await TuyaService.startPairing(
        homeId: widget.homeId,
        ssid: _ssid.text.trim(),
        password: _password.text,
        mode: _mode,
        deviceUuid: _selectedDevice?.uuid,
      );
      _stopCountdown();
      if (!mounted) return;
      final name = TuyaText.spanish(device['name'], fallback: 'Dispositivo');
      setState(() {
        _addedDeviceName = name;
        _addedHomeId = (device['homeId'] as num?)?.toInt();
        _step = _PairingStep.success;
      });
    } on PlatformException catch (error) {
      _stopCountdown();
      if (mounted) {
        setState(() {
          _step = _PairingStep.wifi;
          if (error.code != 'PAIRING_CANCELLED') {
            _error =
                '${error.message ?? 'No se pudo agregar el equipo.'} (${error.code})';
          }
        });
      }
    } catch (_) {
      _stopCountdown();
      if (mounted) {
        setState(() {
          _step = _PairingStep.wifi;
          _error =
              'No se pudo completar la conexión. Revisa tu red e inténtalo de nuevo.';
        });
      }
    } finally {
      if (mounted) setState(() => _prepared = false);
    }
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _remainingSeconds = 120;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
      }
    });
  }

  void _stopCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  Future<void> _cancelPairing() async {
    _stopCountdown();
    try {
      await TuyaService.cancelPairing();
    } catch (_) {
      if (mounted) {
        setState(() =>
            _error = 'No se pudo detener la búsqueda. Inténtalo de nuevo.');
      }
    }
    if (mounted) {
      setState(() {
        _step = _PairingStep.wifi;
        _prepared = false;
        _qr = null;
      });
    }
  }

  String _formatCountdown(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  String _modeTitle() {
    if (_selectedDevice != null) return _selectedDevice!.name;
    switch (_mode) {
      case 'camera':
        return 'Cámara Wi-Fi (código QR)';
      case 'ap':
        return 'Dispositivo Wi-Fi (modo AP)';
      case 'combo':
        return 'Dispositivo cercano (Bluetooth)';
      default:
        return 'Dispositivo Wi-Fi (rápido)';
    }
  }

  IconData _modeIcon() {
    if (_selectedDevice?.source == 'ble') return Icons.bluetooth_connected;
    switch (_mode) {
      case 'camera':
        return Icons.videocam_outlined;
      case 'ap':
        return Icons.wifi_tethering_outlined;
      default:
        return Icons.wifi;
    }
  }

  String _modeHint() {
    switch (_mode) {
      case 'camera':
        return 'Enciende la cámara y espera a escuchar el tono o ver la luz parpadear.';
      case 'ap':
        return _selectedDevice?.hotspotSsid != null
            ? 'Usaremos el punto de acceso ${_selectedDevice!.hotspotSsid} en el siguiente paso.'
            : 'Asegúrate de que la luz del equipo parpadee lento (modo punto de acceso).';
      case 'combo':
        return 'Mantén el teléfono cerca del dispositivo mientras enviamos tu red Wi-Fi.';
      default:
        return 'Asegúrate de que la luz del equipo parpadee rápido. Si no, mantén presionado su botón de reinicio 5 segundos.';
    }
  }

  @override
  void dispose() {
    _stopCountdown();
    _discoveryTimeout?.cancel();
    _radarController.dispose();
    _events?.cancel();
    TuyaService.stopLocalDiscovery().catchError((Object _) {});
    TuyaService.cancelPairing().catchError((Object _) {});
    _ssid.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TuyaPage(
      panel: false,
      title: 'Agregar dispositivo',
      children: [
        Builder(builder: (context) {
          final scheme = Theme.of(context).colorScheme;
          final muted = scheme.onSurface.withOpacity(0.7);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_step == _PairingStep.discover)
                _buildDiscoverStep(scheme, muted),
              if (_step == _PairingStep.wifi) _buildWifiStep(scheme, muted),
              if (_step == _PairingStep.apConnect)
                _buildApConnectStep(scheme, muted),
              if (_step == _PairingStep.connecting)
                _buildConnectingStep(scheme, muted),
              if (_step == _PairingStep.success)
                _buildSuccessStep(scheme, muted),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.error.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_outline, color: scheme.error, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(color: scheme.error, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        }),
      ],
    );
  }

  Widget _buildDiscoverStep(ColorScheme scheme, Color muted) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Local discovery radar card (Tuya Smart / Smart Life style)
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  AnimatedBuilder(
                    animation: _radarController,
                    builder: (_, __) {
                      final pulse = _scanning ? _radarController.value : 0.0;
                      return SizedBox(
                        width: 56,
                        height: 56,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (_scanning)
                              Container(
                                width: 36 + (20 * pulse),
                                height: 36 + (20 * pulse),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: scheme.primary
                                      .withOpacity((1 - pulse) * 0.28),
                                ),
                              ),
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: scheme.primary.withOpacity(0.16),
                              ),
                              child: Icon(
                                _scanning
                                    ? Icons.radar
                                    : Icons.bluetooth_searching,
                                color: scheme.primary,
                                size: 24,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _scanning
                              ? 'Buscando dispositivos cercanos…'
                              : _discovered.isNotEmpty
                                  ? 'Dispositivos encontrados'
                                  : 'Buscar dispositivos locales',
                          style: const TextStyle(
                            fontFamily: 'Gilroy Heavy',
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Enciende tu equipo en modo vinculación y acércalo al teléfono.',
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_discoveryNotice != null) ...[
                const SizedBox(height: 12),
                Text(
                  _discoveryNotice!,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
              const SizedBox(height: 14),
              if (_discovered.isNotEmpty) ...[
                for (final device in _discovered)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: scheme.surface,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: device.icon != null
                                ? Image.network(
                                    device.icon!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Icon(
                                      device.source == 'ble'
                                          ? Icons.bluetooth
                                          : Icons.wifi_tethering,
                                      size: 22,
                                    ),
                                  )
                                : Icon(
                                    device.source == 'ble'
                                        ? Icons.bluetooth
                                        : Icons.wifi_tethering,
                                    size: 22,
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  device.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Gilroy Heavy',
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  device.source == 'ble'
                                      ? 'Bluetooth · Listo para vincular'
                                      : 'Red local · ${device.hotspotSsid}',
                                  style: TextStyle(fontSize: 12, color: muted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () => _selectDiscovered(device),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(86, 38),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Agregar',
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _scanning
                          ? _stopLocalDiscovery
                          : () => _startLocalDiscovery(requestPermissions: true),
                      icon: Icon(
                        _scanning ? Icons.stop_circle_outlined : Icons.search,
                        size: 18,
                      ),
                      label: Text(
                        _scanning
                            ? 'Detener búsqueda'
                            : 'Buscar dispositivos cercanos',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Agregar manualmente',
          style: TextStyle(fontFamily: 'Gilroy Heavy', fontSize: 18),
        ),
        const SizedBox(height: 6),
        Text(
          'Si tu equipo no aparece arriba, elige su tipo:',
          style: TextStyle(fontSize: 13, color: muted),
        ),
        const SizedBox(height: 14),
        _manualOptionCard(
          scheme: scheme,
          muted: muted,
          icon: Icons.videocam_outlined,
          title: 'Cámara Wi-Fi',
          subtitle: 'Escanea un código QR desde la lente de la cámara',
          onTap: () => _selectManualMode('camera'),
        ),
        const SizedBox(height: 10),
        _manualOptionCard(
          scheme: scheme,
          muted: muted,
          icon: Icons.lightbulb_outline,
          title: 'Enchufes, luces y sensores Wi-Fi',
          subtitle: 'Conexión rápida cuando la luz parpadea rápido',
          onTap: () => _selectManualMode('ez'),
        ),
        const SizedBox(height: 10),
        _manualOptionCard(
          scheme: scheme,
          muted: muted,
          icon: Icons.wifi_tethering_outlined,
          title: 'Modo compatible (punto de acceso)',
          subtitle: 'Conéctate a la red temporal del equipo (parpadeo lento)',
          onTap: () => _selectManualMode('ap'),
        ),
        const SizedBox(height: 20),
        Text(
          'El equipo quedará a nombre de Novanet con acceso compartido para tu cuenta.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: muted),
        ),
      ],
    );
  }

  Widget _manualOptionCard({
    required ColorScheme scheme,
    required Color muted,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: scheme.primary.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Gilroy Heavy',
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: muted, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWifiStep(ColorScheme scheme, Color muted) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy
                ? null
                : () => setState(() {
                      _step = _PairingStep.discover;
                      _error = null;
                      _linkRequired = false;
                    }),
            icon: const Icon(Icons.arrow_back, size: 18),
            label: const Text('Cambiar dispositivo'),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: scheme.primary.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(_modeIcon(), size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _modeTitle(),
                          style: const TextStyle(
                            fontFamily: 'Gilroy Heavy',
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Paso 1 · Red Wi-Fi de 2.4 GHz',
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, size: 18, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _modeHint(),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Form(
                key: _form,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _ssid,
                      enabled: !_busy,
                      readOnly: !_manualSsid,
                      onTap: _manualSsid ? null : _chooseWifi,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: 'Red Wi-Fi (2.4 GHz)',
                        hintText: 'Toca para elegir tu red Wi-Fi',
                        prefixIcon: const Icon(Icons.wifi),
                        suffixIcon: IconButton(
                          tooltip: 'Buscar redes Wi-Fi',
                          onPressed: _busy ? null : _chooseWifi,
                          icon: const Icon(Icons.expand_more),
                        ),
                      ),
                      validator: (value) => value?.trim().isNotEmpty == true
                          ? null
                          : 'Selecciona tu red Wi-Fi de 2.4 GHz.',
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      enabled: !_busy,
                      obscureText: _obscurePassword,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: InputDecoration(
                        labelText: 'Contraseña de Wi-Fi',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Mostrar contraseña'
                              : 'Ocultar contraseña',
                          onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword),
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _busy ? null : _continueFromWifi,
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.black,
                        ),
                      )
                    : Text(_mode == 'ap' ? 'Continuar' : 'Siguiente'),
              ),
            ],
          ),
        ),
        if (_linkRequired) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Confirma el correo de Hogar inteligente para asociar ambas cuentas. No cambia ninguna contraseña.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _verifyPersonalAccount,
                  icon: const Icon(Icons.mark_email_read_outlined),
                  label: Text(
                    _accountChallenge == null
                        ? 'Enviar código de verificación'
                        : 'Introducir código recibido',
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildApConnectStep(ColorScheme scheme, Color muted) {
    final targetHotspot = _selectedDevice?.hotspotSsid ?? 'SmartLife-XXXX';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.wifi_tethering, size: 48, color: scheme.primary),
          const SizedBox(height: 12),
          const Text(
            'Conéctate a la red del equipo',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Gilroy Heavy', fontSize: 20),
          ),
          const SizedBox(height: 8),
          Text(
            'Abre los ajustes Wi-Fi de tu teléfono, conéctate a "$targetHotspot" (puede indicar sin internet) y regresa aquí.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: muted),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _run(TuyaService.openWifiSettings),
            icon: const Icon(Icons.wifi),
            label: const Text('Abrir ajustes Wi-Fi'),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _busy ? null : _startApPairing,
            child: const Text('Ya me conecté, vincular'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy ? null : _cancelPairing,
            child: const Text('Cambiar red Wi-Fi'),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectingStep(ColorScheme scheme, Color muted) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_qr != null) ...[
            const Text(
              'Escanea el código con tu cámara',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Gilroy Heavy', fontSize: 20),
            ),
            const SizedBox(height: 8),
            Text(
              'Coloca la pantalla a 15–20 cm frente a la lente hasta escuchar un pitido.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: muted),
            ),
            const SizedBox(height: 16),
            Center(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: QrImageView(
                  data: _qr!,
                  size: 230,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Contiene los datos de tu red Wi-Fi; no compartas este código.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: muted),
            ),
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
          ] else ...[
            const SizedBox(height: 8),
            Center(
              child: SizedBox(
                width: 92,
                height: 92,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 92,
                      height: 92,
                      child: CircularProgressIndicator(
                        strokeWidth: 5,
                        color: scheme.primary,
                      ),
                    ),
                    Text(
                      _formatCountdown(_remainingSeconds),
                      style: const TextStyle(
                        fontFamily: 'Gilroy Heavy',
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Agregando dispositivo…',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Gilroy Heavy', fontSize: 20),
            ),
            const SizedBox(height: 8),
            Text(
              _statusMessage,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: muted),
            ),
            const SizedBox(height: 8),
            Text(
              'Mantén el teléfono cerca del equipo y no cierres esta pantalla.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ],
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: _cancelPairing,
            child: const Text('Cancelar búsqueda'),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessStep(ColorScheme scheme, Color muted) {
    final successColor = scheme.brightness == Brightness.dark
        ? const Color(0xFF65D9A9)
        : const Color(0xFF238A63);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.check_circle, size: 64, color: successColor),
          const SizedBox(height: 16),
          const Text(
            '¡Dispositivo agregado!',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Gilroy Heavy', fontSize: 22),
          ),
          const SizedBox(height: 8),
          Text(
            '${_addedDeviceName ?? 'Tu equipo'} ya está vinculado a tu hogar inteligente.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: muted),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(_addedHomeId),
            child: const Text('Finalizar'),
          ),
        ],
      ),
    );
  }
}
