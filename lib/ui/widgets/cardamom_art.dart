import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../theme.dart';

// Hand-drawn artwork: the cardamom pod logo and the loading animation (a bee flying to a
// cardamom flower). Colours follow the website's cardamom splash (#9ccc65 pod, #5e8f32 ridges).

const _podLight = Color(0xFFB5DC7E);
const _podMid = Color(0xFF9CCC65);
const _podDark = Color(0xFF5E8F32);
const _ridge = Color(0xFF6F9F3C);
const _leaf = Color(0xFF3F8A4B);
const _leafLight = Color(0xFF5FA864);

/// Draws one cardamom pod centred at [center], [length] long, tilted by [angle] radians.
void paintPod(Canvas canvas, Offset center, double length, double angle) {
  canvas
    ..save()
    ..translate(center.dx, center.dy)
    ..rotate(angle);
  // Body: a plump, egg-like pod (blunt at both ends), slightly fuller towards the base,
  // with a short beak at the tip and a stalk at the base, like a dried cardamom pod.
  final h = length * 0.44; // half the body length; the beak and stalk add the rest
  final w = length * 0.27; // half the widest width
  final body = Path()
    ..moveTo(0, -h)
    ..cubicTo(w * 0.62, -h, w, -h * 0.45, w, h * 0.12)
    ..cubicTo(w, h * 0.68, w * 0.55, h, 0, h)
    ..cubicTo(-w * 0.55, h, -w, h * 0.68, -w, h * 0.12)
    ..cubicTo(-w, -h * 0.45, -w * 0.62, -h, 0, -h)
    ..close();
  final rect = Rect.fromCenter(center: Offset.zero, width: w * 2, height: h * 2);
  canvas.drawPath(
    body,
    Paint()
      ..shader = const RadialGradient(center: Alignment(-0.35, -0.4), radius: 0.95, colors: [_podLight, _podMid, Color(0xFF79AD45)], stops: [0, 0.55, 1])
          .createShader(rect),
  );
  // Ridges: cardamom pods are three-sided, so show a centre seam and two side ridges.
  final ridgePaint = Paint()
    ..color = _ridge.withValues(alpha: 0.8)
    ..style = PaintingStyle.stroke
    ..strokeWidth = length * 0.022
    ..strokeCap = StrokeCap.round;
  for (final side in [-1.0, 0.0, 1.0]) {
    canvas.drawPath(
      Path()
        ..moveTo(side * w * 0.12, -h * 0.86)
        ..cubicTo(side * w * 0.62, -h * 0.4, side * w * 0.62, h * 0.45, side * w * 0.14, h * 0.88),
      ridgePaint,
    );
  }
  final outline = Paint()
    ..color = _podDark
    ..style = PaintingStyle.stroke
    ..strokeWidth = length * 0.032
    ..strokeJoin = StrokeJoin.round;
  canvas
    ..drawPath(body, outline)
    // Shine on the upper left.
    ..drawOval(
      Rect.fromCenter(center: Offset(-w * 0.45, -h * 0.28), width: w * 0.22, height: h * 0.6),
      Paint()..color = Colors.white.withValues(alpha: 0.38),
    )
    // Short beak at the tip.
    ..drawPath(
      Path()
        ..moveTo(-w * 0.2, -h * 0.95)
        ..quadraticBezierTo(-w * 0.04, -h - length * 0.02, 0, -h - length * 0.055)
        ..quadraticBezierTo(w * 0.04, -h - length * 0.02, w * 0.2, -h * 0.95)
        ..close(),
      Paint()..color = _podDark,
    )
    // Stalk at the base.
    ..drawLine(
      Offset(0, h * 0.98),
      Offset(0, h + length * 0.1),
      Paint()
        ..color = _podDark
        ..strokeWidth = length * 0.055
        ..strokeCap = StrokeCap.round,
    )
    ..restore();
}

/// The app's cardamom pod logo.
class CardamomIcon extends StatelessWidget {
  const CardamomIcon({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _LogoPainter()));
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    paintPod(canvas, Offset(size.width / 2, size.height / 2 - s * 0.03), s * 0.86, -0.45);
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}

/// Loading screen: a bee flies in and settles on a cardamom flower, on a loop.
/// With [once], it flies in a single time and stays on the flower (the start-up splash).
class BeeSplash extends StatefulWidget {
  const BeeSplash({super.key, this.once = false, this.startAfter});

  final bool once;

  /// With [once]: start flying when this completes (when the splash is actually on screen).
  final Future<void>? startAfter;

  @override
  State<BeeSplash> createState() => _BeeSplashState();
}

class _BeeSplashState extends State<BeeSplash> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: Duration(milliseconds: widget.once ? 2600 : 3600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect "reduce motion": show the bee resting on the flower instead.
    if (MediaQuery.of(context).disableAnimations) {
      _controller
        ..stop()
        ..value = 0.8;
    } else if (widget.once) {
      // Fly in (0–0.6) and rest on the flower; never lift off.
      // Start once the first frame is on screen, so the flight isn't spent behind Android's
      // launch screen.
      (widget.startAfter ?? Future<void>.value()).then((_) {
        if (mounted && _controller.value == 0 && !_controller.isAnimating) _controller.animateTo(0.9);
      });
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      label: t('splash.loading'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 240,
            height: 190,
            child: AnimatedBuilder(animation: _controller, builder: (context, _) => CustomPaint(painter: _ScenePainter(_controller.value, dark: Theme.of(context).brightness == Brightness.dark))),
          ),
          const SizedBox(height: 10),
          Text(t('app.name'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: c.ink)),
          const SizedBox(height: 4),
          Text(t('splash.loading'), style: TextStyle(fontSize: 13, color: c.muted)),
        ],
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.t, {required this.dark});

  /// Loop position, 0–1.
  final double t;
  final bool dark;

  static const _flower = Offset(168, 82);

  /// The bee's flight: a curve from off-screen left to just above the flower.
  static Offset _flight(double p) {
    const p0 = Offset(-20, 40), p1 = Offset(50, -10), p2 = Offset(80, 150), p3 = Offset(160, 70);
    final u = 1 - p;
    return p0 * (u * u * u) + p1 * (3 * u * u * p) + p2 * (3 * u * p * p) + p3 * (p * p * p);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 240, size.height / 190);
    _paintPlant(canvas);

    // 0–0.6 flying in, 0.6–0.92 resting on the flower, 0.92–1 lifting off.
    const flyEnd = 0.6, restEnd = 0.92;
    Offset pos;
    double heading;
    if (t < flyEnd) {
      final p = Curves.easeOutCubic.transform(t / flyEnd);
      final wobble = math.sin(t * math.pi * 10) * 4 * (1 - p);
      pos = _flight(p) + Offset(0, wobble);
      final ahead = _flight((p + 0.02).clamp(0, 1));
      final now = _flight(p);
      heading = math.atan2(ahead.dy - now.dy, ahead.dx - now.dx);
      _paintTrail(canvas, p);
    } else if (t < restEnd) {
      final r = (t - flyEnd) / (restEnd - flyEnd);
      pos = const Offset(160, 70) + Offset(math.sin(r * math.pi * 4) * 1.5, math.sin(r * math.pi * 6) * 1.2);
      heading = 0.35;
    } else {
      final r = (t - restEnd) / (1 - restEnd);
      pos = const Offset(160, 70) + Offset(r * 70, -r * 60);
      heading = -0.7;
    }
    final flap = math.sin(t * math.pi * 2 * 22); // fast wing beat
    final opacity = t > restEnd ? (1 - (t - restEnd) / (1 - restEnd)).clamp(0.0, 1.0) : (t < 0.04 ? t / 0.04 : 1.0);
    _paintBee(canvas, pos, heading, flap, opacity);
  }

  void _paintTrail(Canvas canvas, double p) {
    final dot = Paint()..color = (dark ? Colors.white : const Color(0xFF8A919C)).withValues(alpha: 0.35);
    for (var i = 1; i <= 6; i++) {
      final q = p - i * 0.05;
      if (q <= 0) break;
      canvas.drawCircle(_flight(q), 1.6 - i * 0.18, dot);
    }
  }

  void _paintPlant(Canvas canvas) {
    final stemPaint = Paint()
      ..color = _leaf
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    // Flower stalk.
    canvas.drawPath(
      Path()
        ..moveTo(150, 190)
        ..quadraticBezierTo(150, 140, _flower.dx, _flower.dy + 10),
      stemPaint,
    );
    // Long cardamom leaves.
    void leaf(Offset base, Offset tip, double bulge) {
      final mid = Offset.lerp(base, tip, 0.5)!;
      final normal = Offset(-(tip.dy - base.dy), tip.dx - base.dx) / (tip - base).distance;
      canvas.drawPath(
        Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(mid.dx + normal.dx * bulge, mid.dy + normal.dy * bulge, tip.dx, tip.dy)
          ..quadraticBezierTo(mid.dx - normal.dx * bulge * 0.3, mid.dy - normal.dy * bulge * 0.3, base.dx, base.dy),
        Paint()..color = _leafLight.withValues(alpha: 0.85),
      );
      canvas.drawLine(base, tip, Paint()
        ..color = _leaf.withValues(alpha: 0.6)
        ..strokeWidth = 1);
    }

    leaf(const Offset(150, 186), const Offset(212, 130), 14);
    leaf(const Offset(148, 188), const Offset(96, 150), -12);
    // Pods clustered near the base, as cardamom grows.
    paintPod(canvas, const Offset(118, 170), 26, -0.9);
    paintPod(canvas, const Offset(134, 176), 24, -0.3);
    paintPod(canvas, const Offset(176, 174), 22, 0.6);
    _paintFlower(canvas);
  }

  void _paintFlower(Canvas canvas) {
    final f = _flower;
    // Three narrow petals behind.
    final petal = Paint()..color = const Color(0xFFF3F6EE);
    final petalEdge = Paint()
      ..color = const Color(0xFFCAD8BC)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (final a in [-2.3, -1.2, 0.0]) {
      canvas
        ..save()
        ..translate(f.dx, f.dy)
        ..rotate(a);
      final r = Rect.fromCenter(center: const Offset(0, -12), width: 9, height: 24);
      canvas
        ..drawOval(r, petal)
        ..drawOval(r, petalEdge)
        ..restore();
    }
    // The large lip (labellum): white with violet streaks, typical of cardamom flowers.
    final lip = Rect.fromCenter(center: f + const Offset(2, 8), width: 30, height: 26);
    canvas
      ..drawOval(lip, Paint()..color = Colors.white)
      ..drawOval(
        lip,
        Paint()
          ..color = const Color(0xFFD9C8E8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    final streak = Paint()
      ..color = const Color(0xFF8E44AD).withValues(alpha: 0.75)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    for (var i = -3; i <= 3; i++) {
      final angle = math.pi / 2 + i * 0.28;
      final start = f + const Offset(2, 2);
      canvas.drawLine(start, start + Offset(math.cos(angle), math.sin(angle)) * (9 - i.abs() * 0.8), streak);
    }
    // Yellow throat.
    canvas.drawCircle(f + const Offset(2, 1), 3.2, Paint()..color = const Color(0xFFF2C94C));
  }

  void _paintBee(Canvas canvas, Offset pos, double heading, double flap, double opacity) {
    canvas
      ..save()
      ..translate(pos.dx, pos.dy)
      ..rotate(heading);
    final alpha = opacity.clamp(0.0, 1.0);
    // Wings (behind the body), beating up and down.
    final wing = Paint()..color = (dark ? const Color(0xFFDDEBFF) : const Color(0xFFCFE3F7)).withValues(alpha: 0.75 * alpha);
    final wingEdge = Paint()
      ..color = const Color(0xFF9BB7D4).withValues(alpha: 0.8 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    final lift = 4 + flap * 4;
    for (final (dx, w, h) in [(-2.0, 9.0, 13.0), (3.0, 7.0, 10.0)]) {
      final r = Rect.fromCenter(center: Offset(dx, -6 - lift / 2), width: w, height: h * (0.75 + 0.25 * flap.abs()));
      canvas
        ..drawOval(r, wing)
        ..drawOval(r, wingEdge);
    }
    // Body with black stripes.
    final body = Rect.fromCenter(center: Offset.zero, width: 22, height: 14);
    canvas
      ..drawOval(body, Paint()..color = const Color(0xFFF6C343).withValues(alpha: alpha))
      ..save()
      ..clipPath(Path()..addOval(body));
    final stripe = Paint()..color = const Color(0xFF2B2F36).withValues(alpha: alpha);
    for (final x in [-5.0, 0.0, 5.0]) {
      canvas.drawRect(Rect.fromLTWH(x - 1.4, -8, 2.8, 16), stripe);
    }
    canvas
      ..restore()
      // Stinger, head and eye.
      ..drawPath(
        Path()
          ..moveTo(-11, -1.5)
          ..lineTo(-15, 0)
          ..lineTo(-11, 1.5)
          ..close(),
        stripe,
      )
      ..drawCircle(const Offset(12, 0), 5, stripe)
      ..drawCircle(const Offset(13.5, -1.5), 1.3, Paint()..color = Colors.white.withValues(alpha: alpha));
    // Antennae.
    final antenna = Paint()
      ..color = const Color(0xFF2B2F36).withValues(alpha: alpha)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    canvas
      ..drawPath(
        Path()
          ..moveTo(14, -4)
          ..quadraticBezierTo(18, -10, 21, -9),
        antenna,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.t != t || old.dark != dark;
}
