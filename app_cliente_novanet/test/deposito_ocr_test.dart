import 'package:app_cliente_novanet/screens/deposito_ocr.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_ml_kit/google_ml_kit.dart';
import 'dart:ui';

void main() {
  test('Prefiere el depósito sin cargos ni saldo', () {
    expect(
        depositAmounts([
          'Monto de la transferencia: HNL 500',
          'Comisión L 5',
          'Monto total L 505'
        ]).keys,
        [500]);
    expect(
        depositAmounts([
          'Referencia: 1542',
          'Monto transferido: L. 1,250.50',
          'Comisión L 12.00',
          'Saldo disponible L 300.00',
          'Total L 1,262.50'
        ]).keys,
        [1250.50]);
  });

  test('Lee cifras completas con ambos formatos y sin duplicados', () {
    expect(
        depositAmounts([
          'Valor del depósito:',
          'HNL 1.250,50',
          'Monto LPS1,250.50',
          'Importe 1250,50 lempiras'
        ]).keys,
        [1250.50]);
    expect(depositAmounts(['1.250,50'], manual: true).keys, [1250.50]);
    expect(depositAmounts(['L 750.00']).keys, [750]);
    expect(depositAmounts(['Monto: 1250,50']).keys, [1250.50]);
  });

  test('Ignora fechas, cuentas, referencias, comisiones y valores dañados', () {
    for (final row in [
      '16/12/2026',
      '12:30',
      '2026',
      'Referencia 3456',
      'Cuenta 1234',
      'Saldo L 125.00',
      'Monto comisión L 5.00',
      'Monto USD 50.00',
      'Monto 50,000.01',
      'Monto L 1,23.45',
      'Monto 0',
      'Monto 1200-1234',
      'Total 15%',
      'Monto 2026/12/16'
    ]) {
      expect(depositAmounts([row]), isEmpty, reason: row);
    }
    expect(depositAmounts(['Comisión:', 'L 10.00']), isEmpty);
  });

  test('Mantiene las alternativas cuando hay dos montos distintos', () {
    expect(depositAmounts(['Monto 500', 'Monto 500.01']).keys, [500, 500.01]);
  });

  test('Asocia columnas de ML Kit por posición', () {
    TextLine line(String text, double x, double y) => TextLine(
        text: text,
        elements: [],
        boundingBox: Rect.fromLTWH(x, y, 90, 18),
        recognizedLanguages: [],
        cornerPoints: [],
        confidence: null,
        angle: null);
    final receipt = RecognizedText(text: '', blocks: [
      for (final lines in [
        [line('Saldo', 0, 0), line('Monto', 0, 30)],
        [line('L 400', 110, 2), line('L 900', 110, 32)]
      ])
        TextBlock(
            text: '',
            lines: lines,
            boundingBox: Rect.zero,
            recognizedLanguages: [],
            cornerPoints: [])
    ]);
    expect(depositAmounts(receiptRows(receipt)).keys, [900]);
  });
}
