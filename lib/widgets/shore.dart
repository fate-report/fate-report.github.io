import 'dart:math' as math;
import 'package:flutter/material.dart';

// Each opening shares the same shoreline, lit from a different angle.
class Shore extends CustomPainter {
  final int season;
  const Shore(this.season);
  @override
  bool shouldRepaint(Shore old) => old.season != season;
  @override
  void paint(Canvas canvas, Size size) {
    final night = season == 3;
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final rng = math.Random(937);
    final wash = Paint();
    final metal = night ? const Color(0xffedc98c) : const Color(0xffb2884a);
    final tint = [0xfff1d8b4, 0xffc6dad9, 0xfff1cebd, 0xff496478][season];
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: const Alignment(1, .52),
          colors: night
              ? const [Color(0xff12253c), Color(0xff1e354e), Color(0xff547183)]
              : [const Color(0xfffffcf6), const Color(0xfffaf5ea), Color(tint)],
          stops: const [0, .46, 1],
        ).createShader(rect),
    );
    final center = Offset(w * .799, h * .465);
    final radius = math.min(w * .145, h * .364);
    canvas.drawCircle(
      center,
      radius * 1.65,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xfaffdaa1), Color(0x00ffebbc)],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 1.65)),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: night
              ? const [Color(0xffffedbd), Color(0xffbd8c55)]
              : const [Color(0xfffff4cf), Color(0xffe0a668)],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = .7;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius + 4),
      -3.23,
      3.48,
      false,
      pen..color = metal,
    );
    canvas.translate(0, h);
    canvas.scale(w / 360, 1);
    void ridge(List<double> heights, Color color, double grain) {
      final path = Path()..moveTo(0, 0);
      var rough = 0.0;
      for (int i = 0; i <= 360; i++) {
        final x = i * (heights.length - 1) / 360;
        final a = x.floor(), frac = x - a;
        final base =
            heights[a] * (1 - frac) +
            heights[math.min(a + 1, heights.length - 1)] * frac;
        rough = rough * .81 + (rng.nextDouble() - .5) * grain;
        final y = -base + rough;
        path.lineTo(i.toDouble(), y);
        if (i % 3 == 0) {
          canvas.drawLine(
            Offset(i.toDouble(), y),
            Offset(i - 4, y + rng.nextDouble() * 14),
            pen..color = color.withValues(alpha: .12),
          );
        }
      }
      path.lineTo(360, 0);
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color, color.withValues(alpha: .08)],
          ).createShader(path.getBounds()),
      );
    }

    ridge(
      [
        18,
        28,
        15,
        10,
        14,
        12,
        17,
        15,
        21,
        26,
        35,
        32,
        48,
        57,
        52,
        63,
        58,
        76,
        62,
        68,
        38,
        45,
        75,
        60,
        96,
      ],
      Color(night ? 0x996a889c : 0x88769798),
      2.6,
    );
    ridge(
      [
        11,
        20,
        17,
        12,
        5,
        8,
        7,
        10,
        10,
        8,
        14,
        22,
        19,
        29,
        34,
        29,
        47,
        37,
        35,
        33,
        48,
        58,
        66,
        78,
        70,
      ],
      Color(night ? 0xe7214158 : 0xaa496a77),
      2.1,
    );
    for (int j = 0; j < 24; j++) {
      final x = rng.nextDouble() * 360;
      final y = -(rng.nextDouble() * 12 + 4);
      canvas.drawLine(
        Offset(x, y),
        Offset(x + 5 + rng.nextDouble() * 27, y),
        pen..color = metal.withValues(alpha: .56),
      );
    }
    // Low clouds cross the distant ridges.
    for (int i = 0; i < 9; i++) {
      final x = 151 + rng.nextDouble() * 180, y = -25 - rng.nextDouble() * 37;
      final cloud = Rect.fromLTWH(x, y, 39 + rng.nextDouble() * 39, 1.5);
      canvas.drawOval(cloud, wash..color = Colors.white.withValues(alpha: .43));
    }
    for (final (x, y, k) in [
      (204.0, -h + 30, .61),
      (218.0, -h + 22, .91),
      (228.0, -h + 32, .48),
    ]) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(k);
      canvas.drawPath(
        Path()
          ..moveTo(-8, -3)
          ..quadraticBezierTo(-3, -3, 0, 0)
          ..quadraticBezierTo(1, -5, 8, -6)
          ..quadraticBezierTo(3, -4, 0, 2)
          ..quadraticBezierTo(-4, -2, -8, -3),
        wash..color = night ? const Color(0xfff4d797) : const Color(0xff5a6a72),
      );
      canvas.restore();
    }
    final bank = Path()
      ..moveTo(130, 1)
      ..quadraticBezierTo(178, -4, 212, -14)
      ..quadraticBezierTo(238, -25, 270, -22)
      ..quadraticBezierTo(323, -17, 360, -35)
      ..lineTo(360, 1);
    canvas.drawPath(bank, wash..color = Color(night ? 0xff11263b : 0xff365062));
    canvas.drawPath(bank, pen..color = metal);
    for (int i = 0; i < 68; i++) {
      final x = 181 + rng.nextDouble() * 177;
      final y = -rng.nextDouble() * math.min(15, (x - 176) * .18);
      canvas.drawLine(
        Offset(x, y),
        Offset(x + rng.nextDouble() * 7, y - 1),
        pen..color = metal.withValues(alpha: .42),
      );
    }
    for (final (x, y, dir) in [
      (232.0, -17.0, -1.0),
      (219.0, -13.0, -1.0),
      (346.0, -26.0, 1.0),
      (356.0, -29.0, -1.0),
    ]) {
      for (int i = 0; i < 10; i++) {
        final dx = dir * (rng.nextDouble() * 23 - 4),
            dy = -rng.nextDouble() * 31 - 6;
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(x + dx * .24, y + dy * .65, x + dx, y + dy),
          pen..color = i.isEven ? metal : const Color(0xff495e63),
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x + dx, y + dy),
            width: 1.9,
            height: 3.4,
          ),
          wash
            ..color = i.isEven
                ? const Color(0xffdbb16f)
                : const Color(0xffbb8053),
        );
      }
    }
    canvas.restore();
  }
}

class Leaf extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const Leaf({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xfffffbf2), Color(0xfffffefa)],
        stops: [0, .19],
      ),
      border: Border(top: BorderSide(color: Color(0xffbf965e), width: 1.3)),
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(17)),
      boxShadow: [
        BoxShadow(
          color: Color(0x0e423120),
          blurRadius: 11,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: child,
  );
}

// Repeated contour lines of the shore, engraved on the tab and action.
class Etching extends CustomPainter {
  final bool vertical;
  final bool pressed;
  const Etching({this.vertical = false, this.pressed = false});
  @override
  bool shouldRepaint(Etching old) =>
      vertical != old.vertical || pressed != old.pressed;
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = Color(pressed ? 0xcaf4d391 : 0x89ecc791);
    if (vertical) {
      c.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(4, 4, w - 8, h - 8),
          topLeft: Radius.circular(w / 2),
          topRight: Radius.circular(w / 2),
          bottomLeft: const Radius.circular(6),
          bottomRight: const Radius.circular(6),
        ),
        pen,
      );
      for (int j = 0; j < 3; j++) {
        final y = h - 8 - j * 2.0;
        c.drawPath(
          Path()
            ..moveTo(6, y - 5)
            ..quadraticBezierTo(w * .4, y + 3, w * .68, y - 2)
            ..quadraticBezierTo(w * .8, y - 5, w - 6, y - 4),
          pen..color = const Color(0x69f9d995),
        );
      }
      return;
    }
    if (w < 180) return;
    for (int i = 0; i < 2; i++) {
      c.save();
      if (i == 1) {
        c.translate(w, h);
        c.rotate(math.pi);
      }
      final width = w * .17;
      for (int j = 0; j < 5; j++) {
        final d = j * 3.7;
        c.drawPath(
          Path()
            ..moveTo(0, h * .33 + d)
            ..cubicTo(
              width * .26,
              h * .32 + d,
              width * .33,
              h - 3,
              width,
              h + 2,
            ),
          pen,
        );
      }
      c.restore();
    }
  }
}
