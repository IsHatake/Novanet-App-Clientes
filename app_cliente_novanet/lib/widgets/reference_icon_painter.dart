import 'package:flutter/material.dart';

class ReferenceIconPainter extends CustomPainter {
  final List<dynamic> geometry;
  final Color color;
  static final _paths = <String, Path>{};
  const ReferenceIconPainter(this.geometry, this.color);
  static Path _parse(String data) {
    final tokens = RegExp(r'[MmLlQqZz]|[-+]?(?:\d*\.\d+|\d+)')
        .allMatches(data)
        .map((m) => m.group(0)!)
        .toList();
    final path = Path();
    double x = 0, y = 0, startX = 0, startY = 0;
    var i = 0;
    var command = '';
    double number() => double.parse(tokens[i++]);
    while (i < tokens.length) {
      if (RegExp(r'^[A-Za-z]$').hasMatch(tokens[i])) command = tokens[i++];
      final relative = command == command.toLowerCase();
      switch (command.toLowerCase()) {
        case 'm':
          final dx = number(), dy = number();
          x = relative ? x + dx : dx;
          y = relative ? y + dy : dy;
          path.moveTo(x, y);
          startX = x;
          startY = y;
          command = relative ? 'l' : 'L';
          break;
        case 'l':
          final dx = number(), dy = number();
          x = relative ? x + dx : dx;
          y = relative ? y + dy : dy;
          path.lineTo(x, y);
          break;
        case 'q':
          final cx = number(), cy = number(), dx = number(), dy = number();
          path.quadraticBezierTo(relative ? x + cx : cx, relative ? y + cy : cy,
              relative ? x + dx : dx, relative ? y + dy : dy);
          x = relative ? x + dx : dx;
          y = relative ? y + dy : dy;
          break;
        case 'z':
          path.close();
          x = startX;
          y = startY;
          command = '';
          break;
        default:
          throw FormatException('Unsupported reference icon command: $command');
      }
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _paths.putIfAbsent(
        geometry[2] as String, () => _parse(geometry[2] as String));
    canvas.save();
    canvas.scale(
        size.width / (geometry[0] as num), size.height / (geometry[1] as num));
    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ReferenceIconPainter oldDelegate) =>
      geometry != oldDelegate.geometry || color != oldDelegate.color;
}
