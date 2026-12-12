import 'dart:math' as math;
import 'tuya_text.dart';

class TuyaPoint {
  TuyaPoint(Map<String, dynamic> data)
      : id = '${data['id']}',
        code = '${data['code'] ?? ''}',
        name = '${data['name'] ?? ''}',
        mode = '${data['mode'] ?? ''}',
        property = Map<String, dynamic>.from(data['property'] as Map? ?? {});

  final String id, code, name, mode;
  final Map<String, dynamic> property;
  String get type => '${property['type'] ?? ''}'.toLowerCase();
  int get scale => (property['scale'] as num?)?.toInt() ?? 0;
  int get min => (property['min'] as num?)?.toInt() ?? 0;
  int get max => (property['max'] as num?)?.toInt() ?? 0;
  int get step => math.max(1, (property['step'] as num?)?.toInt() ?? 1);
  List<String> get range =>
      (property['range'] as List? ?? []).map((e) => '$e').toList();
  bool get writable => mode == 'rw';
  bool get boolean => type == 'bool' || type == 'boolean';
  bool get numeric => type == 'value' || type == 'integer';
  bool get editable =>
      writable &&
      (boolean || type == 'enum' && range.isNotEmpty || numeric && max > min);

  String get label {
    const labels = {
      'switch': 'Encendido',
      'switch_led': 'Luz',
      'bright_value': 'Brillo',
      'bright_value_v2': 'Brillo',
      'temp_value': 'Temperatura de color',
      'temp_value_v2': 'Temperatura de color',
      'work_mode': 'Modo',
      'cur_power': 'Potencia',
      'cur_voltage': 'Voltaje',
      'cur_current': 'Corriente',
      'add_ele': 'Consumo acumulado',
      'battery_percentage': 'Batería',
      'battery_value': 'Batería',
      'doorcontact_state': 'Contacto de puerta',
      'pir': 'Movimiento',
      'temp_current': 'Temperatura',
      'humidity_value': 'Humedad',
      'child_lock': 'Bloqueo infantil',
      'countdown_1': 'Temporizador',
      'basic_private': 'Modo privado',
      'basic_flip': 'Invertir imagen',
      'basic_indicator': 'Luz indicadora',
      'basic_osd': 'Fecha y hora en la imagen',
      'basic_nightvision': 'Visión nocturna',
      'motion_switch': 'Detección de movimiento',
      'motion_tracking': 'Seguimiento de movimiento',
      'humanoid_filter': 'Detectar personas',
      'record_switch': 'Grabación en tarjeta',
      'record_mode': 'Modo de grabación',
      'motion_sensitivity': 'Sensibilidad de movimiento',
      'basic_wdr': 'Compensación de iluminación',
      'decibel_switch': 'Detección de sonido',
      'basic_device_volume': 'Volumen del altavoz',
      'decibel_sensitivity': 'Sensibilidad de sonido',
      'sd_status': 'Estado de la tarjeta',
      'sd_storge': 'Almacenamiento de la tarjeta',
      'sd_storage': 'Almacenamiento de la tarjeta',
      'sd_format': 'Formatear tarjeta',
      'sd_format_state': 'Estado del formateo',
      'ptz_control': 'Movimiento de la cámara',
      'ptz_stop': 'Detener movimiento',
      'initiative_message': 'Mensajes de la cámara',
      'pir_switch': 'Sensor de movimiento',
      'pir_sensitivity': 'Sensibilidad del sensor',
      'basic_anti_flicker': 'Antiparpadeo',
      'basic_bitrate': 'Calidad de imagen',
      'record_resolution': 'Resolución de grabación',
      'alarm_switch': 'Alarma',
      'tamper_alarm': 'Alerta de manipulación',
      'wireless_electricity': 'Batería',
      'wireless_powermode': 'Modo de alimentación',
    };
    if (labels.containsKey(code)) return labels[code]!;
    final switchNumber = RegExp(r'^switch_(\d+)$').firstMatch(code);
    if (switchNumber != null) return 'Interruptor ${switchNumber[1]}';
    return TuyaText.spanish(name.isNotEmpty ? name : code.replaceAll('_', ' '));
  }

  String display(dynamic value) {
    if (value == null) return 'Sin datos';
    if (value is bool) return value ? 'Activado' : 'Desactivado';
    const options = {
      'basic_nightvision': {
        '0': 'Automática',
        '1': 'Apagada',
        '2': 'Encendida'
      },
      'motion_sensitivity': {'0': 'Baja', '1': 'Media', '2': 'Alta'},
      'decibel_sensitivity': {'0': 'Baja', '1': 'Alta'},
      'record_mode': {'1': 'Al detectar movimiento', '2': 'Continua'},
    };
    final option = options[code]?['$value'];
    if (option != null) return option;
    if (numeric && value is num) {
      final unit = '${property['unit'] ?? ''}';
      final number =
          (value / math.pow(10, scale)).toStringAsFixed(scale.clamp(0, 6));
      return unit.isEmpty ? number : '$number $unit';
    }
    final text = TuyaText.spanish(value);
    return text.length > 100 ? '${text.substring(0, 100)}…' : text;
  }

  int parseDisplayValue(String text) {
    final value = double.tryParse(text.trim().replaceAll(',', '.'));
    if (value == null || !value.isFinite) {
      throw const FormatException('Introduce un número válido.');
    }
    final raw = value * math.pow(10, scale);
    final rounded = raw.round();
    if ((raw - rounded).abs() > 0.00001 ||
        rounded < min ||
        rounded > max ||
        (rounded - min) % step != 0) {
      throw FormatException(
          'Usa un valor entre ${display(min)} y ${display(max)}, en pasos de ${display(step)}.');
    }
    return rounded;
  }
}
