import 'package:app_cliente_novanet/models/tuya_point.dart';
import 'package:app_cliente_novanet/models/tuya_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Alarm labels observed on the phone are translated', () {
    const labels = {
      '主机信息': 'Información de la central',
      '按铃': 'Hacer sonar el timbre',
      '恢复出厂设置': 'Restablecer de fábrica',
      '防区属性': 'Tipo de zona de seguridad',
      '消音': 'Silenciar alarma',
      '子设备品类': 'Categoría del accesorio',
      '主电源状态': 'Alimentación eléctrica',
      '告警信息': 'Información de alertas',
      '子设备类别': 'Tipo de accesorio',
      '告警推送': 'Notificaciones de alerta',
      '子设备管理': 'Administrar accesorios',
      '延时报警': 'Retraso de la alarma',
      '子设备状态': 'Estado del accesorio',
      '倒计时提示音': 'Sonido de cuenta regresiva',
      '主机模式': 'Modo de la alarma',
      '延时布防': 'Retraso para activar la alarma',
      '报警时长': 'Duración de la alarma',
      '报警声开关': 'Sonido de alarma',
      '警笛伴音': 'Aviso sonoro de la sirena',
      '主机语言': 'Idioma de la central',
      '主机状态': 'Estado de la central',
    };
    for (final entry in labels.entries) {
      expect(TuyaPoint({'id': '1', 'name': entry.key}).label, entry.value);
    }
    expect(TuyaText.spanish('Multifunction alarm'), 'Alarma multifunción');
    expect(TuyaPoint({'id': '1'}).display('disarmed'), 'Desarmada');
    expect(TuyaPoint({'id': '1'}).display('normal'), 'Normal');
  });
  test('Device presentation translates known English and Chinese names', () {
    expect(TuyaText.spanish('Smart Camera'), 'Cámara inteligente');
    expect(TuyaText.spanish('智能摄像机'), 'Cámara inteligente');
    expect(TuyaText.spanish('Cámara de María'), 'Cámara de María');
    expect(TuyaText.spanish('Nexxt NHC-IP20'), 'Nexxt NHC-IP20');
  });

  test('Display translation preserves values sent to the SDK', () {
    final point = TuyaPoint({
      'id': '12',
      'code': 'motion_sensitivity',
      'name': '灵敏度',
      'mode': 'rw',
      'property': {
        'type': 'enum',
        'range': ['low', 'high']
      },
    });
    expect(point.label, 'Sensibilidad de movimiento');
    expect(point.display('high'), 'Alta');
    expect(point.range, ['low', 'high']);
    expect(point.code, 'motion_sensitivity');
    expect(point.id, '12');
    expect(point.display('关闭'), 'Desactivado');
  });
}
