// Renders the app's launcher icon images from the same cardamom pod drawing used in the
// header (lib/ui/widgets/cardamom_art.dart), so the icon and the in-app logo match.
//
// Usage (from the project folder), then regenerate the platform icons:
//   flutter test tool/render_icon_test.dart
//   dart run flutter_launcher_icons
//
// Writes assets/icon/icon.png (full icon on the green background, for the web and older
// Android) and assets/icon/icon-foreground.png (transparent, for Android adaptive icons).

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:elakka_today/ui/widgets/cardamom_art.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = 1024.0;
const _background = Color(0xFF2F6B3A); // matches adaptive_icon_background in pubspec.yaml

Future<void> _write(String path, void Function(Canvas canvas) draw) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder, const Rect.fromLTWH(0, 0, _size, _size)));
  final image = await recorder.endRecording().toImage(_size.toInt(), _size.toInt());
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

/// The pod with a soft shadow, filling [scale] of the canvas height.
void _pod(Canvas canvas, double scale) {
  const center = Offset(_size / 2, _size / 2);
  final length = _size * scale;
  canvas.drawOval(
    Rect.fromCenter(center: center + Offset(length * 0.06, length * 0.08), width: length * 0.46, height: length * 0.95),
    Paint()
      ..color = const Color(0x33000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, length * 0.03),
  );
  paintPod(canvas, center, length, -math.pi / 7);
}

void main() {
  test('render launcher icon images', () async {
    // Full icon: rounded green square with the pod.
    await _write('assets/icon/icon.png', (canvas) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, _size, _size), const Radius.circular(_size * 0.22)),
        Paint()..color = _background,
      );
      _pod(canvas, 0.72);
    });
    // Adaptive foreground: launchers crop to the middle ~66%, so keep the pod inside it.
    await _write('assets/icon/icon-foreground.png', (canvas) => _pod(canvas, 0.52));
    expect(File('assets/icon/icon.png').lengthSync(), greaterThan(1000));
  });
}
