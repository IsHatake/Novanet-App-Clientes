import '../models/tuya_text.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/tuya_point.dart';
import '../service/tuya_service.dart';
import '../widgets/tuya_page.dart';
import '../widgets/tuya_camera_player.dart';
import 'tuya_pairing_screen.dart';
import 'tuya_features_screen.dart';
import 'tuya_gallery_screen.dart';

String _failure(Object error) => error is PlatformException
    ? '${error.message ?? 'No se pudo completar la operación.'} (${error.code})'
    : 'No se pudo conectar. Revisa tu conexión e inténtalo de nuevo.';

Future<String?> _askName(BuildContext context, String title,
    [String initial = '']) async {
  final controller = TextEditingController(text: initial);
  final form = GlobalKey<FormState>();
  final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
            title: Text(title),
            content: Form(
                key: form,
                child: TextFormField(
                  controller: controller,
                  autofocus: true,
                  maxLength: 50,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  validator: (value) => value?.trim().isNotEmpty == true
                      ? null
                      : 'Introduce un nombre.',
                )),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar')),
              TextButton(
                  onPressed: () {
                    if (form.currentState!.validate()) {
                      Navigator.pop(context, controller.text.trim());
                    }
                  },
                  child: const Text('Guardar'))
            ],
          ));
  // A dialog can still be animating when its future completes.
  await Future<void>.delayed(const Duration(milliseconds: 250));
  controller.dispose();
  return result;
}

class TuyaDevicesScreen extends StatefulWidget {
  const TuyaDevicesScreen(
      {Key? key,
      required this.user,
      required this.onLogout,
      required this.onSessionExpired})
      : super(key: key);
  final Map<String, String> user;
  final Future<void> Function() onLogout;
  final VoidCallback onSessionExpired;
  @override
  State<TuyaDevicesScreen> createState() => _TuyaDevicesScreenState();
}

class _TuyaDevicesScreenState extends State<TuyaDevicesScreen>
    with WidgetsBindingObserver {
  List<Map<String, dynamic>> _homes = [], _devices = [];
  int? _home;
  bool _busy = false;
  String _search = '';
  String _group = 'Todos';
  String? _error;
  StreamSubscription<Map<String, dynamic>>? _events;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _events =
        TuyaService.deviceEvents.listen(_onEvent, onError: (Object error) {
      if (mounted) setState(() => _error = _failure(error));
    });
    _refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) _refresh();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!mounted || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (error is PlatformException && error.code == 'TUYA_SESSION_REQUIRED') {
        widget.onSessionExpired();
      } else if (mounted) {
        setState(() => _error = _failure(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() => _run(() async {
        final homes = await TuyaService.listHomes();
        final selected = homes.any((home) => home['id'] == _home)
            ? _home
            : homes.isNotEmpty
                ? (homes.first['id'] as num).toInt()
                : null;
        final devices = selected == null
            ? <Map<String, dynamic>>[]
            : await TuyaService.listDevices(selected);
        if (mounted) {
          setState(() {
            _homes = homes;
            _home = selected;
            _devices = devices;
          });
        }
      });
  Future<void> _onEvent(Map<String, dynamic> event) async {
    final id = event['deviceId'];
    if (id == null || !mounted) return;
    if (event['type'] == 'removed') {
      setState(() => _devices.removeWhere((d) => d['id'] == id));
      return;
    }
    if (event['type'] == 'device' && _devices.any((d) => d['id'] == id)) {
      try {
        final updated = await TuyaService.deviceDetail('$id');
        if (mounted) {
          setState(() => _devices =
              _devices.map((d) => d['id'] == id ? updated : d).toList());
        }
      } catch (_) {
        /* A removal or home change can invalidate an in-flight event. */
      }
    }
  }

  Future<void> _createHome(BuildContext context) async {
    final name = await _askName(context, 'Crear hogar');
    if (name == null || !mounted) return;
    await _run(() async {
      final home = await TuyaService.createHome(name);
      final devices =
          await TuyaService.listDevices((home['id'] as num).toInt());
      if (mounted) {
        setState(() {
          _homes.add(home);
          _home = (home['id'] as num).toInt();
          _devices = devices;
        });
      }
    });
  }

  Future<void> _openDevice(String id) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TuyaDeviceScreen(deviceId: id)));
    if (mounted) await _refresh();
  }

  Future<void> _addDevice() async {
    final assignedHome = await Navigator.of(context).push<int>(
        MaterialPageRoute<int>(
            builder: (_) => TuyaPairingScreen(homeId: _home ?? 0)));
    if (mounted && assignedHome != null) setState(() => _home = assignedHome);
    if (mounted) await _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _events?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = ['Todos', ..._devices.map(_deviceGroup).toSet()];
    final selectedGroup = groups.contains(_group) ? _group : 'Todos';
    final filtered = _devices
        .where((device) =>
            TuyaText.spanish(device['name'], fallback: 'Dispositivo')
                .toLowerCase()
                .contains(_search.toLowerCase()) &&
            (selectedGroup == 'Todos' || _deviceGroup(device) == selectedGroup))
        .toList();
    final onlineCount = _devices.where((d) => d['online'] == true).length;
    return TuyaPage(panel: false, children: [
      Builder(builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        final muted = scheme.onSurface.withOpacity(0.7);
        final onlineColor = scheme.brightness == Brightness.dark
            ? const Color(0xFF65D9A9)
            : const Color(0xFF238A63);
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Mis dispositivos',
                  style: TextStyle(fontFamily: 'Gilroy Heavy', fontSize: 28)),
              const SizedBox(height: 6),
              Text('Controla y organiza tus equipos.',
                  style: TextStyle(color: muted, fontSize: 14)),
              const SizedBox(height: 20),
              if (_homes.isNotEmpty)
                Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(20)),
                    child: Row(children: [
                      Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                              color: scheme.primary.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(14)),
                          child: const Icon(Icons.home_outlined, size: 24)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            DropdownButtonHideUnderline(
                                child: DropdownButton<int>(
                                    value: _home,
                                    isExpanded: true,
                                    isDense: true,
                                    style: TextStyle(
                                        color: scheme.onSurface,
                                        fontFamily: 'Gilroy Heavy',
                                        fontSize: 16),
                                    items: _homes
                                        .map((home) => DropdownMenuItem(
                                            value: (home['id'] as num).toInt(),
                                            child: Text('${home['name']}',
                                                overflow:
                                                    TextOverflow.ellipsis)))
                                        .toList(),
                                    onChanged: _busy
                                        ? null
                                        : (id) {
                                            if (id != null) {
                                              _run(() async {
                                                final devices =
                                                    await TuyaService
                                                        .listDevices(id);
                                                if (mounted) {
                                                  setState(() {
                                                    _home = id;
                                                    _devices = devices;
                                                    _group = 'Todos';
                                                  });
                                                }
                                              });
                                            }
                                          })),
                            const SizedBox(height: 6),
                            Text(
                                '${_devices.length} ${_devices.length == 1 ? 'equipo' : 'equipos'} · $onlineCount en línea',
                                style: TextStyle(fontSize: 13, color: muted)),
                          ])),
                    ])),
              if (_homes.isNotEmpty)
                Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                        onPressed: _busy ? null : () => _createHome(context),
                        icon: const Icon(Icons.add_home_outlined, size: 18),
                        label: const Text('Crear hogar'))),
              if (_homes.isEmpty && !_busy) ...[
                const SizedBox(height: 24),
                const Icon(Icons.home_outlined, size: 52),
                const SizedBox(height: 16),
                const Text(
                    'Agrega tu primer dispositivo. Prepararemos un hogar de Novanet con acceso compartido para tu cuenta.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                    onPressed: _addDevice,
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text('Agregar dispositivo')),
              ],
              if (_home != null) ...[
                featureTile(
                    context,
                    Icons.auto_awesome_outlined,
                    'Escenas y automatizaciones',
                    'Acciones con un toque y rutinas del hogar',
                    () => TuyaRoutinesScreen(
                        homeId: _home!, devices: List.of(_devices))),
                const SizedBox(height: 8),
                TextField(
                    onChanged: (value) => setState(() => _search = value),
                    decoration: InputDecoration(
                        labelText: 'Buscar en mis dispositivos',
                        hintText: 'Buscar dispositivo',
                        prefixIcon: const Icon(Icons.search),
                        fillColor: scheme.surface)),
                const SizedBox(height: 16),
                SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final group in groups)
                        Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(group),
                              selected: selectedGroup == group,
                              selectedColor: scheme.onSurface,
                              backgroundColor: Colors.transparent,
                              labelStyle: TextStyle(
                                  fontSize: 13,
                                  color: selectedGroup == group
                                      ? scheme.surface
                                      : muted),
                              onSelected: (_) => setState(() => _group = group),
                            )),
                    ])),
                const SizedBox(height: 12),
                Row(children: [
                  const Expanded(
                      child: Text('Tus equipos',
                          style: TextStyle(
                              fontFamily: 'Gilroy Heavy', fontSize: 18))),
                  TextButton(
                      onPressed: _busy ? null : _refresh,
                      child: const Text('Actualizar dispositivos')),
                ]),
                if (!_busy && _devices.isEmpty)
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                          'Aún no hay dispositivos en este hogar. Agrega uno para comenzar.',
                          textAlign: TextAlign.center)),
                if (!_busy && _devices.isNotEmpty && filtered.isEmpty)
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                          _search.isNotEmpty
                              ? 'No hay dispositivos con ese nombre.'
                              : 'No hay equipos de este tipo en este hogar.',
                          textAlign: TextAlign.center)),
                for (final device in filtered)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(24),
                          child: InkWell(
                              borderRadius: BorderRadius.circular(24),
                              onTap: _busy
                                  ? null
                                  : () => _openDevice('${device['id']}'),
                              child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(children: [
                                    Container(
                                        width: 48,
                                        height: 48,
                                        decoration: BoxDecoration(
                                            color: scheme.primary
                                                .withOpacity(0.14),
                                            borderRadius:
                                                BorderRadius.circular(16)),
                                        child: Icon(
                                            device['camera'] == true
                                                ? Icons.videocam_outlined
                                                : _deviceIcon(
                                                    '${device['category'] ?? ''}'),
                                            size: 26)),
                                    const SizedBox(width: 14),
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                          Text(
                                              TuyaText.spanish(device['name'],
                                                  fallback: 'Dispositivo'),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontFamily: 'Gilroy Heavy',
                                                  fontSize: 16)),
                                          const SizedBox(height: 6),
                                          Row(children: [
                                            Icon(Icons.circle,
                                                size: 6,
                                                color: device['online'] == true
                                                    ? onlineColor
                                                    : muted),
                                            const SizedBox(width: 6),
                                            Expanded(
                                                child: Text(
                                                    '${_deviceLabel(device)} · ${device['online'] == true ? 'En línea' : 'Sin conexión'}',
                                                    style: TextStyle(
                                                        fontSize: 13,
                                                        color:
                                                            device['online'] ==
                                                                    true
                                                                ? onlineColor
                                                                : muted))),
                                          ]),
                                        ])),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                        width: 20,
                                        child: Icon(Icons.chevron_right,
                                            color: muted, size: 20)),
                                  ]))))),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                    onPressed: _busy ? null : _addDevice,
                    style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18))),
                    icon: const Icon(Icons.add),
                    label: const Text('Agregar dispositivo')),
              ],
              if (_busy)
                const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator())),
              if (_error != null)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child:
                        Text(_error!, style: TextStyle(color: scheme.error))),
              if (_error != null && _homes.isEmpty)
                TextButton(
                    onPressed: _busy ? null : _refresh,
                    child: const Text('Reintentar')),
              const SizedBox(height: 16),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 12),
              Text('Cuenta del hogar',
                  style: TextStyle(fontSize: 13, color: muted)),
              const SizedBox(height: 4),
              ExpansionTile(
                  title: const Text('Identificador para soporte'),
                  children: [
                    SelectableText(widget.user['uid'] ?? 'No disponible'),
                    TextButton.icon(
                        onPressed: widget.user['uid'] == null
                            ? null
                            : () async {
                                await Clipboard.setData(
                                    ClipboardData(text: widget.user['uid']!));
                              },
                        icon: const Icon(Icons.copy),
                        label: const Text('Copiar identificador')),
                  ]),
              Text(widget.user['email'] ?? '',
                  style: const TextStyle(fontSize: 14)),
              const SizedBox(height: 12),
              OutlinedButton(
                  onPressed: _busy ? null : () => _run(widget.onLogout),
                  child: const Text('Cerrar sesión del hogar inteligente')),
            ]);
      })
    ]);
  }
}

String _deviceGroup(Map<String, dynamic> device) {
  final category = '${device['category'] ?? ''}';
  if (device['camera'] == true || ['sp', 'ipc', 'camera'].contains(category)) {
    return 'Cámaras';
  }
  if (['cz', 'pc'].contains(category)) return 'Enchufes';
  if (['dj', 'dd', 'fwd'].contains(category)) return 'Luces';
  if (['mcs', 'pir', 'sensor', 'wsdcg', 'ywbj', 'rqbj', 'cg', 'ms', 'sj']
      .contains(category)) {
    return 'Sensores';
  }
  return 'Otros';
}

String _deviceLabel(Map<String, dynamic> device) => const {
      'Cámaras': 'Cámara',
      'Enchufes': 'Enchufe',
      'Luces': 'Luz',
      'Sensores': 'Sensor',
      'Otros': 'Dispositivo',
    }[_deviceGroup(device)]!;

IconData _deviceIcon(String category) {
  if (['sp', 'ipc', 'camera'].contains(category)) {
    return Icons.videocam_outlined;
  }
  if (['cz', 'pc'].contains(category)) return Icons.power_outlined;
  if (['dj', 'dd', 'fwd'].contains(category)) return Icons.lightbulb_outline;
  return Icons.sensors_outlined;
}

class TuyaDeviceScreen extends StatefulWidget {
  const TuyaDeviceScreen({Key? key, required this.deviceId}) : super(key: key);
  final String deviceId;
  @override
  State<TuyaDeviceScreen> createState() => _TuyaDeviceScreenState();
}

class _TuyaDeviceScreenState extends State<TuyaDeviceScreen> {
  Map<String, dynamic>? _device;
  String? _error;
  bool _busy = true;
  bool _leaving = false;
  bool _loadingDetail = false;
  Set<String>? _restrictions;
  Timer? _policyRefresh;
  bool _readingPolicy = false;
  bool _blocked(String action) =>
      _restrictions == null ||
      _restrictions!.contains('all') ||
      _restrictions!.contains(action);
  Timer? _detailRefresh;
  void _leave() {
    if (mounted && !_leaving) {
      _leaving = true;
      Navigator.of(context).pop();
    }
  }

  StreamSubscription<Map<String, dynamic>>? _events;
  @override
  void initState() {
    super.initState();
    _events = TuyaService.deviceEvents.listen((event) {
      if (event['deviceId'] != widget.deviceId || !mounted) return;
      if (event['type'] == 'removed') {
        _leave();
      } else if (event['type'] == 'device' && !_busy) {
        _detailRefresh ??= Timer(const Duration(milliseconds: 250), () {
          _detailRefresh = null;
          if (mounted && !_busy) _load();
        });
      }
    }, onError: (Object error) {
      if (mounted) setState(() => _error = _failure(error));
    });
    _load();
    _loadPolicy();
    _policyRefresh =
        Timer.periodic(const Duration(seconds: 15), (_) => _loadPolicy());
  }

  Future<void> _loadPolicy() async {
    if (_readingPolicy) return;
    _readingPolicy = true;
    try {
      final value = await TuyaService.devicePolicy(widget.deviceId);
      final wasSuspended = _restrictions?.contains('all') == true;
      if (mounted) {
        setState(() => _restrictions = value);
        if (wasSuspended && !value.contains('all')) await _load();
      }
    } catch (_) {
      if (mounted) setState(() => _restrictions = null);
    } finally {
      _readingPolicy = false;
    }
  }

  Future<void> _load() async {
    if (_loadingDetail) return;
    _loadingDetail = true;
    try {
      final device = await TuyaService.deviceDetail(widget.deviceId);
      if (mounted) {
        setState(() {
          _device = device;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = _failure(error));
    } finally {
      _loadingDetail = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) await _load();
    } catch (error) {
      if (mounted) setState(() => _error = _failure(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editNumber(
      BuildContext context, TuyaPoint point, dynamic current) async {
    final factor = point.scale;
    final controller = TextEditingController(
        text: current is num
            ? (current / _power10(factor)).toStringAsFixed(factor.clamp(0, 6))
            : '');
    final form = GlobalKey<FormState>();
    final value = await showDialog<int>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(point.label),
              content: Form(
                  key: form,
                  child: TextFormField(
                    controller: controller,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration: InputDecoration(
                        labelText: 'Valor',
                        helperText:
                            '${point.display(point.min)} – ${point.display(point.max)}'),
                    validator: (text) {
                      try {
                        point.parseDisplayValue(text ?? '');
                        return null;
                      } on FormatException catch (e) {
                        return e.message;
                      }
                    },
                  )),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar')),
                TextButton(
                    onPressed: () {
                      if (form.currentState!.validate()) {
                        Navigator.pop(
                            context, point.parseDisplayValue(controller.text));
                      }
                    },
                    child: const Text('Aplicar'))
              ],
            ));
    await Future<void>.delayed(const Duration(milliseconds: 250));
    controller.dispose();
    if (value != null && mounted) {
      await _run(
          () => TuyaService.setDeviceValue(widget.deviceId, point.id, value));
    }
  }

  @override
  void dispose() {
    _detailRefresh?.cancel();
    _policyRefresh?.cancel();
    _events?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final device = _device;
    final values = Map<String, dynamic>.from(device?['values'] as Map? ?? {});
    final points = (device?['points'] as List? ?? [])
        .map((e) => TuyaPoint(Map<String, dynamic>.from(e as Map)))
        .toList();
    final online = device?['online'] == true;
    final camera = device?['camera'] == true ||
        ['sp', 'ipc', 'camera'].contains('${device?['category'] ?? ''}');
    const cameraSettings = {
      'basic_private',
      'basic_nightvision',
      'basic_flip',
      'basic_indicator',
      'basic_osd',
      'motion_switch',
      'motion_tracking',
      'humanoid_filter',
      'motion_sensitivity',
      'record_switch',
      'record_mode',
      'decibel_switch',
      'decibel_sensitivity',
      'basic_device_volume',
    };
    final settings =
        points.where((point) => cameraSettings.contains(point.code));
    Widget control(TuyaPoint point) => device?['shared'] == true &&
            RegExp(r'reset|restore|factory|format|恢复出厂|重置|格式化',
                    caseSensitive: false)
                .hasMatch('${point.code} ${point.name}')
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Builder(builder: (context) {
              final value = values[point.id];
              final enabled =
                  online && !_busy && point.editable && !_blocked('control');
              if (point.boolean && point.writable) {
                return SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(point.label),
                  subtitle: Text(point.display(value)),
                  value: value == true,
                  onChanged: enabled
                      ? (value) => _run(() => TuyaService.setDeviceValue(
                          widget.deviceId, point.id, value))
                      : null,
                );
              }
              if (point.type == 'enum' && point.editable) {
                return DropdownButtonFormField<String>(
                  value: point.range.contains('$value') ? '$value' : null,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: point.label),
                  items: point.range
                      .map((v) => DropdownMenuItem(
                          value: v, child: Text(point.display(v))))
                      .toList(),
                  onChanged: enabled
                      ? (value) {
                          if (value != null) {
                            _run(() => TuyaService.setDeviceValue(
                                widget.deviceId, point.id, value));
                          }
                        }
                      : null,
                );
              }
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(point.label),
                subtitle: Text(point.display(value)),
                trailing: point.numeric && point.editable
                    ? const Icon(Icons.edit_outlined)
                    : null,
                onTap: enabled && point.numeric
                    ? () => _editNumber(context, point, value)
                    : null,
              );
            }));
    final management = <Widget>[
      TextButton.icon(
          onPressed: _busy ? null : _load,
          icon: const Icon(Icons.refresh),
          label: const Text('Actualizar estado')),
      Builder(
          builder: (context) => OutlinedButton.icon(
                onPressed: _busy ||
                        device == null ||
                        device['shared'] == true ||
                        _blocked('management')
                    ? null
                    : () async {
                        final name = await _askName(
                            context, 'Cambiar nombre', '${device['name']}');
                        if (name != null && mounted) {
                          await _run(() async {
                            await TuyaService.renameDevice(
                                widget.deviceId, name);
                            if (mounted) {
                              setState(() => _device!['name'] = name);
                            }
                          });
                        }
                      },
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Cambiar nombre'),
              )),
      Builder(
          builder: (context) => TextButton.icon(
                onPressed: _busy ||
                        device == null ||
                        device['shared'] == true ||
                        _blocked('management')
                    ? null
                    : () async {
                        final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                                  title: const Text('Quitar dispositivo'),
                                  content: Text(
                                      '¿Quieres desvincular ${device['name']} de esta cuenta? Para usarlo de nuevo tendrás que agregarlo otra vez.'),
                                  actions: [
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Cancelar')),
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('Quitar dispositivo'))
                                  ],
                                ));
                        if (confirmed == true && mounted) {
                          await _run(() async {
                            await TuyaService.removeDevice(widget.deviceId);
                            _leave();
                          });
                        }
                      },
                icon: const Icon(Icons.link_off),
                label: const Text('Quitar dispositivo'),
              )),
    ];
    return TuyaPage(
        panel: !camera,
        title: camera
            ? TuyaText.spanish(device?['name'], fallback: 'Cámara')
            : 'Hogar inteligente',
        children: [
          if (camera) ...[
            Row(children: [
              Icon(Icons.circle,
                  size: 7,
                  color: online ? const Color(0xFF238A63) : Colors.grey),
              const SizedBox(width: 7),
              Text(online ? 'En línea' : 'Sin conexión',
                  style: const TextStyle(fontSize: 13)),
            ]),
            const SizedBox(height: 16),
          ] else ...[
            Icon(_deviceIcon('${device?['category'] ?? ''}'), size: 48),
            const SizedBox(height: 12),
            Text(TuyaText.spanish(device?['name'], fallback: 'Dispositivo'),
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontFamily: 'Gilroy Heavy', fontSize: 24)),
            const SizedBox(height: 8),
            Text(
                online
                    ? 'En línea'
                    : 'Sin conexión · se muestra el último estado',
                textAlign: TextAlign.center),
            const SizedBox(height: 20),
          ],
          if (camera && !_blocked('video'))
            TuyaCameraPlayer(
                deviceId: widget.deviceId, online: online, points: points),
          if (device?['shared'] == true)
            const Text(
                'Tienes acceso compartido. La vinculación pertenece a la cuenta propietaria.'),
          if (device != null && !_blocked('all')) ...[
            const SizedBox(height: 16),
            if (camera)
              featureTile(
                  context,
                  Icons.photo_library_outlined,
                  'Capturas del teléfono',
                  'Ver archivos guardados en este teléfono',
                  () => const TuyaGalleryScreen()),
            if (camera)
              featureTile(
                  context,
                  Icons.shield_outlined,
                  'Alertas y fotos de la cámara',
                  'Fotos guardadas al detectar actividad',
                  () => TuyaSecurityScreen(device: device)),
            featureTile(
                context,
                Icons.schedule,
                'Horarios y temporizadores',
                'Programa acciones para este equipo',
                () => TuyaSchedulesScreen(device: device)),
            featureTile(
                context,
                Icons.system_update_outlined,
                'Actualizar firmware',
                'Versiones y actualizaciones disponibles',
                () => TuyaFirmwareScreen(device: device)),
          ],
          if (_restrictions == null || _restrictions!.isNotEmpty)
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_restrictions == null
                        ? 'No se pudo verificar el acceso. Los controles permanecerán bloqueados hasta confirmar la conexión.'
                        : 'Novanet ha restringido funciones de este equipo. Contacta con atención al cliente para solicitar su reactivación.'))),
          if (camera && !_blocked('all') && settings.isNotEmpty)
            Builder(
                builder: (context) => Material(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    child: ExpansionTile(
                      shape: const Border(),
                      collapsedShape: const Border(),
                      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                      leading: const Icon(Icons.tune),
                      title: const Text('Ajustes de la cámara'),
                      childrenPadding:
                          const EdgeInsets.symmetric(horizontal: 16),
                      children: settings.map(control).toList(),
                    ))),
          if (!camera && !_blocked('all')) ...points.map(control),
          if (device != null && points.isEmpty)
            const Text(
                'Este dispositivo no ha publicado funciones disponibles. Actualiza su estado para intentarlo de nuevo.'),
          if (_busy) const Center(child: CircularProgressIndicator()),
          if (_error != null)
            Padding(
                padding: const EdgeInsets.all(8),
                child:
                    Text(_error!, style: const TextStyle(color: Colors.red))),
          if (camera)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Administrar dispositivo'),
              children: management,
            )
          else
            ...management,
        ]);
  }
}

double _power10(int exponent) {
  double n = 1;
  for (int i = 0; i < exponent; i++) {
    n *= 10;
  }
  return n;
}
