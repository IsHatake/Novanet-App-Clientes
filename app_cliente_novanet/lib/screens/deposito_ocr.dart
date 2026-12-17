import 'package:google_ml_kit/google_ml_kit.dart';

/// ML Kit puede separar etiquetas y valores en bloques distintos.
List<String> receiptRows(RecognizedText receipt) {
  final lines = receipt.blocks.expand((block) => block.lines).toList();
  if (lines.isEmpty) {
    return receipt.text.trim().isEmpty ? [] : receipt.text.split('\n');
  }
  if (lines.any((line) => line.boundingBox.isEmpty)) {
    return lines.map((line) => line.text).toList();
  }
  lines.sort(
      (a, b) => a.boundingBox.center.dy.compareTo(b.boundingBox.center.dy));
  final rows = <List<TextLine>>[];
  for (final line in lines) {
    final box = line.boundingBox;
    if (rows.isEmpty ||
        box.center.dy >= rows.last.first.boundingBox.bottom ||
        box.top >= rows.last.first.boundingBox.center.dy) {
      rows.add([]);
    }
    rows.last.add(line);
  }
  return rows.map((row) {
    row.sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left));
    return row.map((line) => line.text).join(' ');
  }).toList();
}

const _currency = r'(?:lps?|l|hnl|lempiras?)\.?';
final _money =
    RegExp('^($_currency)?' r'\s*(\d+(?:[.,]\d+)*)\s*' '($_currency)?' r'$');
final _local = RegExp(r'^(?:\d+|\d{1,3}(?:,\d{3})+)(?:\.\d{2})?$');
final _alternate = RegExp(r'^(?:\d+|\d{1,3}(?:\.\d{3})+)(?:,\d{2})?$');

double? _parseMoney(String text, {bool requireCurrency = false}) {
  final match = _money.firstMatch(text.trim());
  if (match == null) return null;
  if (requireCurrency && match[1] == null && match[3] == null) return null;
  final digits = match[2]!;
  String normalized;
  if (_local.hasMatch(digits)) {
    normalized = digits.replaceAll(',', '');
  } else if (_alternate.hasMatch(digits)) {
    normalized = digits.replaceAll('.', '').replaceAll(',', '.');
  } else {
    return null;
  }
  final value = double.tryParse(normalized);
  return value != null && value >= 1 && value <= 50000 ? value : null;
}

final _principal = RegExp(
    r'^(?:(?:monto|importe|valor|cantidad)(?: (?:total|neto))?'
    r'(?: (?:del? |de la |a )?(?:dep[oó]sito|pago|transferencia|abono|transferir|pagar|depositar|'
    r'transferid[oa]|depositad[oa]|enviad[oa]|recibid[oa]|pagad[oa]|abonad[oa]))?'
    r'|total (?:transferido|depositado|enviado|abonado))\b\s*:?\s*');
final _general = RegExp(
    r'^(?:total(?: a pagar| pagado| del pago)?|pago|transferencia|dep[oó]sito|abono)\b\s*:?\s*');
final _excluded = RegExp(
    r'\b(?:saldo|disponible|comisi[oó]n|cargo|costo|tarifa|impuesto|isv|tasa|'
    r'cambio|descuento|subtotal|referencia|cuenta|fecha|hora|autorizaci[oó]n|'
    r'tel[eé]fono|identidad|transacci[oó]n|operaci[oó]n|usd|d[oó]lares?)\b|\$');
final _currencyOnly = RegExp('^$_currency' r'$');

/// Prioriza el dinero transferido sobre el total que puede incluir cargos.
/// Devuelve todos los empates para que el usuario confirme el monto.
Map<double, String> depositAmounts(List<String> rows, {bool manual = false}) {
  final principal = <double, String>{};
  final totals = <double, String>{};
  final isolated = <double, String>{};
  final texts = rows
      .map((row) => row.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' '))
      .toList();
  for (var i = 0; i < texts.length; i++) {
    final text = texts[i];
    if (_excluded.hasMatch(text)) continue;
    final specific = _principal.firstMatch(text);
    final label = specific ?? _general.firstMatch(text);
    if (label == null) {
      if (!manual && i > 0 && _excluded.hasMatch(texts[i - 1])) continue;
      final value = _parseMoney(text, requireCurrency: !manual);
      if (value != null) isolated[value] = rows[i];
      continue;
    }
    var amount = text.substring(label.end);
    var source = rows[i];
    if ((amount.isEmpty || _currencyOnly.hasMatch(amount)) &&
        i + 1 < texts.length) {
      amount += texts[i + 1];
      source += '\n' + rows[i + 1];
    }
    final value = _parseMoney(amount);
    if (value != null) {
      final target = specific != null && !specific[0]!.contains('monto total')
          ? principal
          : totals;
      target[value] = source;
    }
  }
  if (principal.isNotEmpty) return principal;
  if (totals.isNotEmpty) return totals;
  return isolated;
}
