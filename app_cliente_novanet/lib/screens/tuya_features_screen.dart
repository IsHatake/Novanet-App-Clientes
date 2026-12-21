import '../models/tuya_text.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/tuya_point.dart';
import '../service/tuya_service.dart';
import '../widgets/tuya_page.dart';
import '../widgets/tuya_alert_photo.dart';

String _errorText(Object e) => e is PlatformException
    ? e.message ?? 'No se pudo completar la operación.'
    : e is FormatException
        ? e.message
        : 'No se pudo conectar. Inténtalo de nuevo.';

Future<bool> _confirm(BuildContext context, String title, String message,
        {String action = 'Eliminar'}) async =>
    await showDialog<bool>(
        context: context,
        builder: (c) =>
            AlertDialog(title: Text(title), content: Text(message), actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Cancelar')),
              TextButton(
                  onPressed: () => Navigator.pop(c, true), child: Text(action)),
            ])) ==
    true;

Widget featureTile(BuildContext context, IconData icon, String title,
        String subtitle, Widget Function() screen) =>
    Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            child: ListTile(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              leading: Icon(icon),
              title: Text(title),
              subtitle: Text(subtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => screen())),
            )));

/// Cloud features share the selected household and its existing account session.
class TuyaRoutinesScreen extends StatefulWidget {
  const TuyaRoutinesScreen(
      {Key? key, required this.homeId, required this.devices})
      : super(key: key);
  final int homeId;
  final List<Map<String, dynamic>> devices;
  @override
  State<TuyaRoutinesScreen> createState() => _TuyaRoutinesScreenState();
}

class _TuyaRoutinesScreenState extends State<TuyaRoutinesScreen> {
  List<Map<String, dynamic>> _scenes = [];
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = _errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() => _run(() async {
        final list = await TuyaService.featureList(
            'listScenes', {'homeId': widget.homeId});
        if (mounted) setState(() => _scenes = list);
      });
  Future<void> _sceneAction(Map<String, dynamic> scene, String action) async {
    if (action == 'delete' &&
        !await _confirm(context, 'Eliminar rutina',
            'Se eliminará “${scene['name']}” de este hogar.')) {
      return;
    }
    await _run(() async {
      await TuyaService.featureAction('sceneAction',
          {'homeId': widget.homeId, 'sceneId': scene['id'], 'action': action});
      final list = await TuyaService.featureList(
          'listScenes', {'homeId': widget.homeId});
      if (mounted) {
        setState(() => _scenes = list);
        if (action == 'run') {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Tuya recibió la solicitud de ejecución.')));
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) =>
      TuyaPage(panel: false, title: 'Escenas y automatizaciones', children: [
        const Text('Tu hogar, a tu manera',
            style: TextStyle(fontSize: 24, fontFamily: 'Gilroy Heavy')),
        const SizedBox(height: 8),
        const Text(
            'Ejecuta varias acciones con un toque o cuando cambie un dispositivo.'),
        const SizedBox(height: 20),
        ElevatedButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    final saved = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                            builder: (_) => _RoutineEditor(
                                homeId: widget.homeId,
                                devices: widget.devices)));
                    if (saved == true && mounted) _load();
                  },
            icon: const Icon(Icons.add),
            label: const Text('Crear rutina')),
        TextButton.icon(
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Actualizar')),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Colors.red)),
        if (!_busy && _scenes.isEmpty && _error == null)
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child:
                  Text('Todavía no tienes rutinas. Crea tu primera escena.')),
        for (final scene in _scenes)
          Card(
              child: ListTile(
            leading: Icon(scene['automatic'] == true
                ? Icons.auto_awesome_outlined
                : Icons.touch_app_outlined),
            title: Text('${scene['name']}'),
            subtitle: Text(scene['automatic'] == true
                ? 'Automatización'
                : 'Escena con un toque'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (scene['automatic'] == true)
                Switch(
                    value: scene['enabled'] == true,
                    onChanged: _busy
                        ? null
                        : (v) => _sceneAction(scene, v ? 'enable' : 'disable'))
              else
                IconButton(
                    tooltip: 'Ejecutar escena',
                    onPressed: _busy ? null : () => _sceneAction(scene, 'run'),
                    icon: const Icon(Icons.play_arrow)),
              IconButton(
                  tooltip: 'Eliminar rutina',
                  onPressed: _busy ? null : () => _sceneAction(scene, 'delete'),
                  icon: const Icon(Icons.delete_outline)),
            ]),
          )),
      ]);
}

/// Only simple, labeled DP values are offered; motor, reset and vendor payloads
/// require dedicated controls and cannot be scheduled through this editor.
bool _simplePoint(TuyaPoint p, {bool condition = false}) =>
    (p.boolean || p.type == 'enum' && p.range.isNotEmpty) &&
    (condition ? p.mode != 'wo' : p.writable) &&
    !RegExp(r'ptz|restart|format|reset|unlock|initiative|vcall')
        .hasMatch(p.code) &&
    !RegExp(r'恢复出厂|重置|格式化|开锁').hasMatch(p.name) &&
    !RegExp(r'[\u3400-\u9fff]').hasMatch(p.label);

Future<Map<String, dynamic>?> _chooseAction(
        BuildContext context, List<Map<String, dynamic>> devices,
        {bool condition = false, bool scene = true}) =>
    Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
            builder: (_) => _PointPicker(
                devices: devices, condition: condition, scene: scene)));

class _PointPicker extends StatefulWidget {
  const _PointPicker(
      {required this.devices, required this.condition, required this.scene});
  final List<Map<String, dynamic>> devices;
  final bool condition, scene;
  @override
  State<_PointPicker> createState() => _PointPickerState();
}

class _PointPickerState extends State<_PointPicker> {
  String? _device;
  List<TuyaPoint> _points = [];
  TuyaPoint? _point;
  dynamic _value;
  bool _busy = false;
  String? _error;
  int _request = 0;
  Future<void> _select(String id) async {
    final request = ++_request;
    setState(() {
      _device = id;
      _points = [];
      _point = null;
      _value = null;
      _busy = true;
      _error = null;
    });
    try {
      final detail = await TuyaService.deviceDetail(id);
      final ids = widget.scene
          ? await TuyaService.sceneOptions(id, widget.condition)
          : null;
      final points = (detail['points'] as List? ?? [])
          .map((p) => TuyaPoint(Map<String, dynamic>.from(p as Map)))
          .where((p) =>
              _simplePoint(p, condition: widget.condition) &&
              (ids == null || ids.contains(p.id)))
          .toList();
      if (mounted && request == _request) setState(() => _points = points);
    } catch (e) {
      if (mounted && request == _request) {
        setState(() => _error = _errorText(e));
      }
    } finally {
      if (mounted && request == _request) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => TuyaPage(
          panel: false,
          title: widget.condition ? 'Elegir condición' : 'Elegir acción',
          children: [
            const Text('Dispositivo'),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
                value: _device,
                isExpanded: true,
                decoration:
                    const InputDecoration(labelText: 'Seleccionar dispositivo'),
                items: widget.devices
                    .map((d) => DropdownMenuItem(
                        value: '${d['id']}',
                        child: Text(
                            TuyaText.spanish(d['name'],
                                fallback: 'Dispositivo'),
                            overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: _busy
                    ? null
                    : (id) {
                        if (id != null) _select(id);
                      }),
            const SizedBox(height: 20),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
            if (_device != null && !_busy && _error == null && _points.isEmpty)
              const Text(
                  'Este dispositivo no publica funciones compatibles para esta selección.'),
            if (_points.isNotEmpty)
              DropdownButtonFormField<TuyaPoint>(
                  value: _point,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Función'),
                  items: _points
                      .map((p) =>
                          DropdownMenuItem(value: p, child: Text(p.label)))
                      .toList(),
                  onChanged: (p) => setState(() {
                        _point = p;
                        _value = null;
                      })),
            const SizedBox(height: 16),
            if (_point != null)
              DropdownButtonFormField<dynamic>(
                  value: _value,
                  isExpanded: true,
                  decoration: InputDecoration(
                      labelText: widget.condition
                          ? 'Cuando el estado sea'
                          : 'Cambiar a'),
                  items:
                      (_point!.boolean ? <dynamic>[true, false] : _point!.range)
                          .map((v) => DropdownMenuItem<dynamic>(
                              value: v, child: Text(_point!.display(v))))
                          .toList(),
                  onChanged: (v) => setState(() => _value = v)),
            const SizedBox(height: 24),
            ElevatedButton(
                onPressed: _point == null || _value == null || _busy
                    ? null
                    : () {
                        final name = widget.devices
                            .firstWhere((d) => '${d['id']}' == _device)['name'];
                        Navigator.pop(context, <String, dynamic>{
                          'deviceId': _device,
                          'pointId': _point!.id,
                          'value': _value,
                          'label':
                              '${TuyaText.spanish(name)} · ${_point!.label}: ${_point!.display(_value)}'
                        });
                      },
                child: const Text('Usar selección')),
          ]);
}

class _RoutineEditor extends StatefulWidget {
  const _RoutineEditor({required this.homeId, required this.devices});
  final int homeId;
  final List<Map<String, dynamic>> devices;
  @override
  State<_RoutineEditor> createState() => _RoutineEditorState();
}

class _RoutineEditorState extends State<_RoutineEditor> {
  final _name = TextEditingController();
  final List<Map<String, dynamic>> _actions = [];
  Map<String, dynamic>? _condition;
  bool _automatic = false, _busy = false;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TuyaPage(panel: false, title: 'Nueva rutina', children: [
        TextField(
            controller: _name,
            maxLength: 50,
            decoration: const InputDecoration(
                labelText: 'Nombre de la rutina',
                hintText: 'Por ejemplo: Al salir de casa')),
        SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ejecutar automáticamente'),
            subtitle: const Text('Se activa al cambiar un dispositivo'),
            value: _automatic,
            onChanged: _busy
                ? null
                : (v) => setState(() {
                      _automatic = v;
                      _condition = null;
                      _actions.clear();
                    })),
        if (_automatic)
          OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      final c = await _chooseAction(context, widget.devices,
                          condition: true);
                      if (c != null && mounted) {
                        setState(() {
                          _condition = c;
                          _actions.removeWhere(
                              (a) => a['deviceId'] == c['deviceId']);
                        });
                      }
                    },
              icon: const Icon(Icons.sensors),
              label: Text(_condition?['label'] as String? ??
                  'Cuando… Elegir condición')),
        const SizedBox(height: 16),
        const Text('Entonces',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        for (final a in _actions)
          ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${a['label']}'),
              trailing: IconButton(
                  tooltip: 'Quitar acción',
                  onPressed:
                      _busy ? null : () => setState(() => _actions.remove(a)),
                  icon: const Icon(Icons.close))),
        OutlinedButton.icon(
            onPressed: _busy || _actions.length >= 20
                ? null
                : () async {
                    final a = await _chooseAction(
                        context,
                        widget.devices
                            .where((d) =>
                                !_automatic ||
                                d['id'] != _condition?['deviceId'])
                            .toList());
                    if (a != null && mounted) {
                      setState(() {
                        _actions.removeWhere((v) =>
                            v['deviceId'] == a['deviceId'] &&
                            v['pointId'] == a['pointId']);
                        _actions.add(a);
                      });
                    }
                  },
            icon: const Icon(Icons.add),
            label: const Text('Agregar acción')),
        const SizedBox(height: 20),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Colors.red)),
        ElevatedButton(
            onPressed: _busy
                ? null
                : () async {
                    if (_name.text.trim().isEmpty ||
                        _actions.isEmpty ||
                        _automatic && _condition == null) {
                      setState(() => _error =
                          'Escribe un nombre y completa las condiciones y acciones.');
                      return;
                    }
                    setState(() {
                      _busy = true;
                      _error = null;
                    });
                    try {
                      await TuyaService.featureAction('createScene', {
                        'homeId': widget.homeId,
                        'name': _name.text.trim(),
                        'condition': _automatic ? _condition : null,
                        'actions': _actions
                      });
                      if (mounted) Navigator.pop(context, true);
                    } catch (e) {
                      if (mounted) setState(() => _error = _errorText(e));
                    } finally {
                      if (mounted) setState(() => _busy = false);
                    }
                  },
            child: const Text('Guardar rutina')),
      ]);
}

class TuyaSchedulesScreen extends StatefulWidget {
  const TuyaSchedulesScreen({Key? key, required this.device}) : super(key: key);
  final Map<String, dynamic> device;
  @override
  State<TuyaSchedulesScreen> createState() => _TuyaSchedulesScreenState();
}

class _TuyaSchedulesScreenState extends State<TuyaSchedulesScreen> {
  List<Map<String, dynamic>> _timers = [];
  bool _busy = false;
  String? _error;
  String get _id => '${widget.device['id']}';
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = _errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _fetch() async {
    final list = await TuyaService.featureList('listTimers', {'deviceId': _id});
    if (mounted) setState(() => _timers = list);
  }

  Future<void> _load() => _run(_fetch);
  Future<void> _edit([Map<String, dynamic>? timer]) async {
    final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) =>
                _ScheduleEditor(device: widget.device, timer: timer)));
    if (saved == true && mounted) _load();
  }

  String _repeat(String loops) {
    if (loops == '0000000') return 'Una vez';
    if (loops == '1111111') return 'Todos los días';
    const days = ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb'];
    return [
      for (var i = 0; i < 7 && i < loops.length; i++)
        if (loops[i] == '1') days[i]
    ].join(', ');
  }

  Future<void> _action(Map<String, dynamic> timer, String action) async {
    if (action == 'delete' &&
        !await _confirm(context, 'Eliminar horario',
            'Este horario dejará de ejecutarse.')) {
      return;
    }
    await _run(() async {
      await TuyaService.featureAction('timerAction',
          {'deviceId': _id, 'timerId': timer['id'], 'action': action});
      await _fetch();
    });
  }

  @override
  Widget build(BuildContext context) =>
      TuyaPage(panel: false, title: 'Horarios y temporizadores', children: [
        Text(TuyaText.spanish(widget.device['name'], fallback: 'Dispositivo'),
            style: const TextStyle(fontSize: 22, fontFamily: 'Gilroy Heavy')),
        const SizedBox(height: 8),
        const Text(
            'Los horarios se guardan en Tuya. El dispositivo necesita conexión para recibir y ejecutar los cambios.'),
        const SizedBox(height: 16),
        ElevatedButton.icon(
            onPressed: _busy ? null : () => _edit(),
            icon: const Icon(Icons.add_alarm),
            label: const Text('Agregar horario')),
        TextButton.icon(
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Actualizar')),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Colors.red)),
        if (!_busy && _timers.isEmpty && _error == null)
          const Padding(
              padding: EdgeInsets.all(20),
              child: Text('Todavía no hay horarios creados en Novanet.')),
        for (final timer in _timers)
          Card(
              child: Column(children: [
            SwitchListTile(
                value: timer['enabled'] == true,
                onChanged: _busy
                    ? null
                    : (v) => _action(timer, v ? 'enable' : 'disable'),
                title: Text('${timer['time']} · ${timer['name'] ?? 'Horario'}'),
                subtitle: Text(_repeat('${timer['loops']}'))),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(
                  onPressed: _busy ? null : () => _edit(timer),
                  child: const Text('Editar')),
              TextButton(
                  onPressed: _busy ? null : () => _action(timer, 'delete'),
                  child: const Text('Eliminar')),
            ]),
          ])),
        const SizedBox(height: 20),
        _Countdown(deviceId: _id),
      ]);
}

class _ScheduleEditor extends StatefulWidget {
  const _ScheduleEditor({required this.device, this.timer});
  final Map<String, dynamic> device;
  final Map<String, dynamic>? timer;
  @override
  State<_ScheduleEditor> createState() => _ScheduleEditorState();
}

class _ScheduleEditorState extends State<_ScheduleEditor> {
  late final TextEditingController _name;
  TimeOfDay _time = const TimeOfDay(hour: 20, minute: 0);
  late List<bool> _days;
  Map<String, dynamic>? _action;
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: '${widget.timer?['name'] ?? ''}');
    final time = '${widget.timer?['time'] ?? ''}'.split(':');
    if (time.length == 2) {
      _time = TimeOfDay(
          hour: int.tryParse(time[0]) ?? 20,
          minute: int.tryParse(time[1]) ?? 0);
    }
    final loops = '${widget.timer?['loops'] ?? '0000000'}';
    _days = List.generate(7, (i) => loops.length == 7 && loops[i] == '1');
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TuyaPage(
          panel: false,
          title: widget.timer == null ? 'Nuevo horario' : 'Editar horario',
          children: [
            TextField(
                controller: _name,
                maxLength: 50,
                decoration:
                    const InputDecoration(labelText: 'Nombre del horario')),
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule),
                title: Text(_time.format(context)),
                trailing: const Icon(Icons.edit_outlined),
                onTap: _busy
                    ? null
                    : () async {
                        final time = await showTimePicker(
                            context: context, initialTime: _time);
                        if (time != null && mounted) {
                          setState(() => _time = time);
                        }
                      }),
            const Text('Repetir · sin días seleccionados se ejecuta una vez'),
            Wrap(spacing: 6, children: [
              for (final i in [1, 2, 3, 4, 5, 6, 0])
                FilterChip(
                    label: Text(
                        ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb'][i]),
                    selected: _days[i],
                    onSelected:
                        _busy ? null : (v) => setState(() => _days[i] = v))
            ]),
            const SizedBox(height: 16),
            OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () async {
                        final action = await _chooseAction(
                            context, [widget.device],
                            scene: false);
                        if (action != null && mounted) {
                          setState(() => _action = action);
                        }
                      },
                icon: const Icon(Icons.tune),
                label: Text(_action?['label'] as String? ??
                    'Elegir acción del horario')),
            const SizedBox(height: 20),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ElevatedButton(
                onPressed: _busy
                    ? null
                    : () async {
                        if (_name.text.trim().isEmpty || _action == null) {
                          setState(() =>
                              _error = 'Escribe un nombre y elige la acción.');
                          return;
                        }
                        setState(() {
                          _busy = true;
                          _error = null;
                        });
                        try {
                          await TuyaService.featureAction('saveTimer', {
                            ..._action!,
                            'deviceId': widget.device['id'],
                            'name': _name.text.trim(),
                            'time':
                                '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}',
                            'loops': _days.map((v) => v ? '1' : '0').join(),
                            if (widget.timer != null)
                              'timerId': widget.timer!['id']
                          });
                          if (mounted) Navigator.pop(context, true);
                        } catch (e) {
                          if (mounted) setState(() => _error = _errorText(e));
                        } finally {
                          if (mounted) setState(() => _busy = false);
                        }
                      },
                child: const Text('Guardar horario')),
          ]);
}

class _Countdown extends StatefulWidget {
  const _Countdown({required this.deviceId});
  final String deviceId;
  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  List<TuyaPoint> _points = [];
  final _minutes = TextEditingController();
  bool _busy = false;
  String? _message;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await TuyaService.deviceDetail(widget.deviceId);
      if (mounted) {
        setState(() => _points = (d['points'] as List? ?? [])
            .map((p) => TuyaPoint(Map<String, dynamic>.from(p as Map)))
            .where((p) =>
                RegExp(r'^countdown(_\d+)?$').hasMatch(p.code) &&
                p.numeric &&
                p.writable &&
                p.scale == 0 &&
                ['s', '秒', ''].contains('${p.property['unit'] ?? ''}'))
            .toList());
      }
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'No se pudo consultar la cuenta regresiva.');
      }
    }
  }

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _set(TuyaPoint p, bool cancel) async {
    final minutes = int.tryParse(_minutes.text.trim());
    final value = cancel ? 0 : (minutes ?? 0) * 60;
    if ((!cancel && (minutes == null || minutes <= 0)) ||
        value < p.min ||
        value > p.max ||
        (value - p.min) % p.step != 0) {
      setState(() => _message =
          'Usa minutos enteros entre ${(p.min / 60).ceil().clamp(1, 999999)} y ${p.max ~/ 60}, según el equipo.');
      return;
    }
    setState(() => _busy = true);
    try {
      await TuyaService.setDeviceValue(widget.deviceId, p.id, value);
      if (mounted) {
        setState(() => _message = cancel
            ? 'Temporizador cancelado.'
            : 'Temporizador enviado al dispositivo.');
      }
    } catch (e) {
      if (mounted) setState(() => _message = _errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Cuenta regresiva',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        if (_points.isEmpty)
          const Text(
              'Este dispositivo no publica un temporizador de cuenta regresiva compatible.'),
        if (_points.isNotEmpty) ...[
          const Text(
              'Se ejecutará la acción de temporizador definida por el fabricante.'),
          TextField(
              controller: _minutes,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Minutos')),
          for (final p in _points)
            Wrap(spacing: 8, children: [
              TextButton(
                  onPressed: _busy ? null : () => _set(p, false),
                  child: Text(_points.length == 1
                      ? 'Iniciar temporizador'
                      : 'Iniciar ${p.label}')),
              TextButton(
                  onPressed: _busy ? null : () => _set(p, true),
                  child: const Text('Cancelar temporizador')),
            ]),
        ],
        if (_message != null) Text(_message!),
      ]);
}

class TuyaSecurityScreen extends StatefulWidget {
  const TuyaSecurityScreen({Key? key, required this.device}) : super(key: key);
  final Map<String, dynamic> device;
  @override
  State<TuyaSecurityScreen> createState() => _TuyaSecurityScreenState();
}

class _TuyaSecurityScreenState extends State<TuyaSecurityScreen> {
  DateTime _day = DateUtils.dateOnly(DateTime.now());
  List<Map<String, dynamic>> _alerts = [];
  List<TuyaPoint> _points = [];
  Map<String, dynamic> _values = {};
  bool _busy = false, _more = false;
  String? _error;
  String get _id => '${widget.device['id']}';
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!more) {
        final d = await TuyaService.deviceDetail(_id);
        _points = (d['points'] as List? ?? [])
            .map((p) => TuyaPoint(Map<String, dynamic>.from(p as Map)))
            .where((p) =>
                ['motion_switch', 'decibel_switch', 'humanoid_filter']
                    .contains(p.code) &&
                p.boolean &&
                p.writable)
            .toList();
        _values = Map<String, dynamic>.from(d['values'] as Map? ?? {});
      }
      final next = DateTime(_day.year, _day.month, _day.day + 1);
      final alerts = await TuyaService.featureList('securityAlerts', {
        'deviceId': _id,
        'start': _day.millisecondsSinceEpoch ~/ 1000,
        'end': next.millisecondsSinceEpoch ~/ 1000 - 1,
        'offset': more ? _alerts.length : 0
      });
      if (mounted) {
        setState(() {
          if (!more) _alerts = [];
          _alerts.addAll(alerts);
          _more = alerts.length == 30;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = _errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _label(String code) =>
      const {
        'ipc_motion': 'Movimiento detectado',
        'ipc_human': 'Persona detectada',
        'ipc_bang': 'Sonido detectado',
        'ipc_doorbell': 'Llamada al timbre',
        'ipc_low_battery': 'Batería baja',
        'ipc_antibreak': 'Alerta de manipulación',
        'ipc_baby_cry': 'Llanto detectado',
        'ipc_cat': 'Mascota detectada',
        'ipc_car': 'Vehículo detectado',
        'ipc_linger': 'Permanencia detectada',
        'ipc_passby': 'Paso detectado',
      }[code] ??
      'Alerta del dispositivo';
  String _time(dynamic raw) {
    final n = raw is num ? raw.toInt() : int.tryParse('$raw') ?? 0;
    if (n <= 0) return 'Hora no disponible';
    final t =
        DateTime.fromMillisecondsSinceEpoch(n < 100000000000 ? n * 1000 : n)
            .toLocal();
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => TuyaPage(
          panel: false,
          lazy: true,
          title: 'Alertas de seguridad',
          children: [
            Text(
                TuyaText.spanish(widget.device['name'],
                    fallback: 'Dispositivo'),
                style:
                    const TextStyle(fontSize: 22, fontFamily: 'Gilroy Heavy')),
            const SizedBox(height: 12),
            for (final p in _points)
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(p.label),
                  value: _values[p.id] == true,
                  onChanged: _busy
                      ? null
                      : (v) async {
                          setState(() {
                            _busy = true;
                            _error = null;
                          });
                          try {
                            await TuyaService.setDeviceValue(_id, p.id, v);
                            if (mounted) setState(() => _values[p.id] = v);
                          } catch (e) {
                            if (mounted) setState(() => _error = _errorText(e));
                          } finally {
                            if (mounted) setState(() => _busy = false);
                          }
                        }),
            const SizedBox(height: 12),
            const Text('Historial de eventos',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_month),
                title: Text('${_day.day}/${_day.month}/${_day.year}'),
                trailing: const Icon(Icons.expand_more),
                onTap: _busy
                    ? null
                    : () async {
                        final day = await showDatePicker(
                            context: context,
                            initialDate: _day,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now());
                        if (day != null && mounted) {
                          setState(() {
                            _day = day;
                            _alerts = [];
                          });
                          _load();
                        }
                      }),
            const Text(
                'Aquí puedes revisar el historial de detecciones. Los avisos automáticos con la app cerrada aún no están activados.'),
            TextButton.icon(
                onPressed: _busy ? null : () => _load(),
                icon: const Icon(Icons.refresh),
                label: const Text('Actualizar historial')),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
            if (!_busy && _alerts.isEmpty && _error == null)
              const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('Sin alertas para este día.')),
            for (final a in _alerts)
              TuyaAlertPhotoCard(
                  key: ValueKey(a),
                  deviceId: _id,
                  alertId: '${a['id']}',
                  count: (a['imageCount'] as num?)?.toInt() ?? 0,
                  title: _label('${a['code']}'),
                  time: _time(a['time'])),
            if (_more)
              TextButton(
                  onPressed: _busy ? null : () => _load(more: true),
                  child: const Text('Ver más alertas')),
          ]);
}

class TuyaFirmwareScreen extends StatefulWidget {
  const TuyaFirmwareScreen({Key? key, required this.device}) : super(key: key);
  final Map<String, dynamic> device;
  @override
  State<TuyaFirmwareScreen> createState() => _TuyaFirmwareScreenState();
}

class _TuyaFirmwareScreenState extends State<TuyaFirmwareScreen> {
  List<Map<String, dynamic>> _versions = [];
  bool _busy = false, _updating = false;
  int? _progress;
  String? _error, _message;
  StreamSubscription<Map<String, dynamic>>? _events;
  String get _id => '${widget.device['id']}';
  @override
  void initState() {
    super.initState();
    _events = TuyaService.deviceEvents.listen((e) {
      if (!mounted || e['event'] != 'firmware' || e['deviceId'] != _id) return;
      setState(() {
        _updating = e['state'] == 'updating';
        _progress = (e['progress'] as num?)?.toInt();
        _message =
            e['state'] == 'complete' ? 'Actualización completada.' : null;
        _error = e['state'] == 'error'
            ? 'La actualización no se completó. Consulta de nuevo el estado antes de reintentar.'
            : null;
      });
      if (e['state'] == 'complete') _load();
    }, onError: (Object e) {
      if (mounted) setState(() => _error = _errorText(e));
    });
    _load();
  }

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final list =
          await TuyaService.featureList('firmwareInfo', {'deviceId': _id});
      if (mounted) {
        setState(() {
          _versions = list;
          _updating = list.any((v) => [2, 5, 13, 14].contains(v['status']));
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = _errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _update() async {
    if (!await _confirm(context, 'Actualizar dispositivo',
        'El dispositivo puede reiniciarse. Mantén su alimentación y conexión hasta que finalice la actualización.',
        action: 'Actualizar ahora')) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await TuyaService.featureAction(
          'updateFirmware', {'deviceId': _id, 'confirmed': true});
      if (mounted) {
        setState(() {
          _updating = true;
          _message = 'Actualización solicitada. Esperando al dispositivo…';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = _errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      TuyaPage(panel: false, title: 'Actualizar firmware', children: [
        const Icon(Icons.system_update_outlined, size: 48),
        const SizedBox(height: 12),
        Text(TuyaText.spanish(widget.device['name'], fallback: 'Dispositivo'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontFamily: 'Gilroy Heavy')),
        const SizedBox(height: 20),
        if (_busy) const LinearProgressIndicator(),
        for (final v in _versions)
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            'Versión instalada: ${v['current'] ?? 'No disponible'}'),
                        if (v['available'] == true)
                          Text('Nueva versión: ${v['version']}'),
                        if ('${v['description'] ?? ''}'.isNotEmpty)
                          Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text('${v['description']}')),
                        if ('${v['remind'] ?? ''}'.isNotEmpty)
                          Text('${v['remind']}'),
                      ]))),
        if (!_busy && !_updating && _error == null)
          Text(_versions.isEmpty
              ? 'Tuya no devolvió información de firmware para este equipo.'
              : _versions.any((v) => v['available'] == true)
                  ? 'Hay una actualización disponible.'
                  : 'No hay nuevas actualizaciones disponibles.'),
        if (_updating) ...[
          const SizedBox(height: 16),
          LinearProgressIndicator(
              value: _progress == null ? null : _progress!.clamp(0, 100) / 100),
          Text(_progress == null
              ? 'Actualizando…'
              : 'Actualizando · $_progress%'),
        ],
        if (_message != null) Text(_message!),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Colors.red)),
        const SizedBox(height: 20),
        if (_versions.any((v) => v['available'] == true))
          ElevatedButton.icon(
              onPressed: _busy || _updating ? null : _update,
              icon: const Icon(Icons.download_outlined),
              label: const Text('Actualizar firmware')),
        TextButton.icon(
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Buscar actualizaciones')),
      ]);
}
