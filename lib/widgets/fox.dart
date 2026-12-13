import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:math' as math;
import 'package:flutter/material.dart';

// Keep the approved illustration at its native resolution for every scene.
ui.Image? _sheet;
Future<void>? _pending;
Future<void> loadFoxArt() => _pending ??= _decode();
// CanvasKit software rendering may sample only one texel on minification.
// Supply two mip levels of the same premultiplied pixels for small scenes.
ui.Image? _half, _quarter;
Future<ui.Image> _rgba(Uint8List bytes, int w, int h) {
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(bytes, w, h, ui.PixelFormat.rgba8888, done.complete);
  return done.future;
}

Uint8List _mip(Uint8List source, int w, int h) {
  final target = Uint8List(w * h);
  final row = w * 4;
  int dst = 0;
  for (int y = 0; y < h; y += 2) {
    for (int x = 0; x < row; x += 8) {
      final idx = y * row + x;
      for (int i = idx; i < idx + 4; i++) {
        target[dst++] =
            (source[i] +
                source[i + 4] +
                source[i + row] +
                source[i + row + 4] +
                2) >>
            2;
      }
    }
  }
  return target;
}

ui.Image? _artFor(double pixels) {
  if (pixels <= 225 && _quarter != null) return _quarter;
  if (pixels <= 450 && _half != null) return _half;
  return _sheet;
}

Future<void> _buildMips(Uint8List bytes, int w, int h) async {
  if (w % 4 != 0 || h % 4 != 0) return;
  final reduced = _mip(bytes, w, h);
  _half = await _rgba(reduced, w ~/ 2, h ~/ 2);
  _quarter = await _rgba(_mip(reduced, w ~/ 2, h ~/ 2), w ~/ 4, h ~/ 4);
}

Future<void> _decode() async {
  // Standalone builds ship the original pixels already decoded. The painter
  // and its animation rig are identical to those in the normal web build.
  if (const bool.fromEnvironment('BUNDLED_PIXELS')) {
    final data = await rootBundle.load('guides.rgba');
    final w = data.getUint32(0), h = data.getUint32(4);
    if (data.lengthInBytes != 8 + 4 * w * h) {
      throw const FormatException('guides.rgba');
    }
    final bytes = data.buffer.asUint8List(data.offsetInBytes + 8, 4 * w * h);
    _sheet = await _rgba(bytes, w, h);
    await _buildMips(bytes, w, h);
    return;
  }
  final bytes = await rootBundle.load('assets/images/guides.png');
  final codec = await ui.instantiateImageCodec(
    bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
  );
  try {
    final art = (await codec.getNextFrame()).image;
    _sheet = art;
    if (!kIsWeb) return;
    final raw = await art.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (raw != null) {
      await _buildMips(
        raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes),
        art.width,
        art.height,
      );
    }
  } finally {
    codec.dispose();
  }
}

final showFox = ValueNotifier<bool>(true);

enum FoxAction {
  welcome,
  choice,
  birth,
  time,
  pillar,
  listen,
  consider,
  answer,
  reply,
}

/// The plume curls from the left haunch under the front paws and up behind
/// the ribbon. The three torsion springs transfer angular motion outwards.
/// Sample at a fixed step, independent of frame scheduling or playback speed.
class Plume {
  static final samples = _integrate();
  static List<List<double>> _integrate() {
    const dt = 1 / 180;
    final x = [0.0, 0.0, 0.0], v = [0.0, 0.0, 0.0];
    return List.generate(365, (frame) {
      final t = frame * dt;
      final target =
          -.139 * math.exp(-math.pow((t - .26) / .15, 2)) +
          .027 * math.exp(-math.pow((t - .76) / .14, 2));
      final drives = [target, -1.78 * x[0], .72 * x[1]];
      for (int i = 0; i < 3; i++) {
        final w = [17.0, 12.0, 9.8][i];
        v[i] += dt * (w * w * (drives[i] - x[i]) - 1.46 * w * v[i]);
        x[i] += dt * v[i];
      }
      return x.toList();
    });
  }

  static double at(double seconds, int i) {
    final f = (seconds * 180).clamp(0.0, 363.0);
    final a = f.floor();
    return ui.lerpDouble(samples[a][i], samples[a + 1][i], f - a)!;
  }
}

class FoxPose {
  final List<double> values;
  const FoxPose(this.values);
  double get head => values[0];
  double get ear => values[1];
  double get blink => values[2];
  double get look => values[3];
  double get root => values[4];
  double get bend => values[5];
  double get tip => values[6];
  double get breath => values[7];
  double get shine => values[8];
  double get farEar => values[9];
  double get lookY => values[10];

  static FoxPose sample(
    FoxAction action,
    int gaze,
    double phase, {
    FoxPose? from,
  }) {
    // Attention, strength, lag before the sweep, blink onset, head incline.
    final (direction, power, lag, blinkAt, tilt) = switch (action) {
      FoxAction.welcome => (-.25, .78, .19, .38, .081),
      FoxAction.choice => (.45, .47, .03, .17, .057),
      FoxAction.birth => (-.8, 1.04, .06, .34, .121),
      FoxAction.time => (.85, .68, .1, .52, .087),
      FoxAction.pillar => ((gaze - 1.5) / 1.5, .82, .18, .41, .112),
      FoxAction.listen => (-.45, .34, .25, .64, -.042),
      FoxAction.consider => ((gaze - 1.5) / 2, .57, .23, .54, .068),
      FoxAction.answer => (.22, 1.09, .14, .27, .116),
      FoxAction.reply => (.56, .74, .12, .36, .09),
    };
    final t = phase * 1.88;
    double smooth(double f) {
      final u = f.clamp(0.0, 1.0);
      return u * u * (3 - 2 * u);
    }

    double pulse(double center, double spread) =>
        math.exp(-math.pow((t - center) / spread, 2));
    // Release the gaze before the head comes to rest. Near and far ears
    // have individual bases, attack times and return springs.
    final attending =
        action == FoxAction.listen || action == FoxAction.consider;
    final lifting = action == FoxAction.answer || action == FoxAction.birth;
    final start = attending
        ? .105
        : action == FoxAction.choice
        ? .098
        : .19;
    final envelope = smooth(t / .095) * smooth((1.88 - t) / .28);
    final earGain = attending
        ? 1.0
        : lifting
        ? .79
        : .66;
    final near =
        earGain *
            (.17 * pulse(start, .088) - .056 * pulse(start + .171, .107)) +
        (attending ? .08 : .025) * pulse(1.18, .126);
    final far =
        (.101 * pulse(start + .116, .113) - .042 * pulse(start + .302, .139)) *
            earGain +
        (action == FoxAction.listen ? .065 * pulse(1.36, .11) : 0);
    final closeTime = attending ? .123 : .087;
    final hold = action == FoxAction.listen ? .116 : .032;
    final blinkAmount =
        smooth((t - blinkAt) / closeTime) *
        (1 -
            smooth(
              (t - blinkAt - closeTime - hold) / (attending ? .202 : .146),
            ));
    final attend = smooth((t - .035) / .142) * (1 - smooth((t - 1.16) / .408));
    final ahead = action == FoxAction.pillar ? (1.5 - gaze) * .022 : 0.0;
    final tailTime =
        (t - lag) *
        (attending
            ? .9
            : lifting
            ? 1.07
            : 1);
    final result = [
      envelope *
          ((ahead - tilt) * pulse(blinkAt + .145, .252) +
              .015 * pulse(blinkAt + .63, .266)),
      envelope * near,
      blinkAmount,
      direction * attend * (1 - .26 * smooth((t - .4) / .27)),
      for (int i = 0; i < 3; i++) envelope * power * Plume.at(tailTime, i),
      envelope * math.sin(phase * math.pi),
      power * envelope * pulse(.72 + lag, .19),
      envelope * far,
      attend *
          (action == FoxAction.pillar
              ? 1.0
              : attending
              ? -.52
              : .38),
    ];
    if (from != null && t < .18) {
      for (int i = 0; i < result.length; i++) {
        result[i] = ui.lerpDouble(from.values[i], result[i], smooth(t / .18))!;
      }
    }
    return FoxPose(result);
  }
}

class FoxScene extends StatefulWidget {
  final String cue;
  final double size;
  final int gaze;
  final bool night, listening, reading;
  final FoxAction? action;
  final int take;
  const FoxScene(
    this.cue, {
    super.key,
    this.size = 130,
    this.gaze = 2,
    this.night = false,
    this.listening = false,
    this.reading = false,
    this.action,
    this.take = 0,
  });
  FoxAction get intent =>
      action ??
      (listening
          ? FoxAction.listen
          : reading
          ? FoxAction.pillar
          : FoxAction.welcome);
  @override
  State<FoxScene> createState() => _SceneState();
}

class _SceneState extends State<FoxScene> with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1880),
  );
  bool? still;
  FoxPose? previous;
  FoxPose pose(FoxScene scene) =>
      FoxPose.sample(scene.intent, scene.gaze, motion.value, from: previous);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (disabled == still) return;
    still = disabled;
    previous = null;
    if (disabled) {
      motion.value = 1;
    } else {
      motion.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(FoxScene old) {
    super.didUpdateWidget(old);
    if (still == true) return;
    if (old.cue != widget.cue ||
        old.gaze != widget.gaze ||
        old.intent != widget.intent ||
        old.take != widget.take) {
      previous = pose(old);
      motion.forward(from: 0);
    }
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: FutureBuilder<void>(
        future: loadFoxArt(),
        builder: (context, snapshot) => AnimatedBuilder(
          animation: motion,
          builder: (context, child) => CustomPaint(
            size: Size(widget.size, widget.size * .88),
            painter: _Fox(
              motion.value,
              pose(widget),
              widget.night,
              _artFor(widget.size * MediaQuery.devicePixelRatioOf(context)),
            ),
          ),
        ),
      ),
    ),
  );
}

// CanvasKit re-applies the first path's fill rule to MakeFromOp.
// Nested cut-outs must stay holes regardless of contour winding.
Path _mask(PathOperation op, Path a, Path b) =>
    Path.combine(op, a, b)..fillType = PathFillType.evenOdd;

class _Fox extends CustomPainter {
  final double phase;
  final FoxPose pose;
  final bool night;
  final ui.Image? image;
  const _Fox(this.phase, this.pose, this.night, this.image);
  @override
  bool shouldRepaint(_Fox old) =>
      phase != old.phase ||
      image != old.image ||
      night != old.night ||
      pose != old.pose;
  @override
  void paint(Canvas c, Size size) {
    final art = image;
    if (art == null) return;
    final t = phase * 1.88;
    double pulse(double x, double w) => math.exp(-math.pow((t - x) / w, 2));
    final closing = pose.blink;
    final breath = pose.breath;
    final nod = pose.shine;
    c.translate(size.width / 2, size.height * .99);
    c.scale(size.height / 790);
    c.translate(-332, -718);
    final gold = Paint()
      ..color = const Color(0xffc1934a)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    if (!night) {
      const halo = Rect.fromLTWH(34, 38, 615, 615);
      c.drawOval(
        halo,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x68efcb81), Color(0x04eed8af)],
          ).createShader(halo),
      );
      c.drawArc(halo.inflate(17), 3.14, 3.22, false, gold);
    }
    c.drawOval(
      const Rect.fromLTWH(35, 675, 571, 53),
      Paint()
        ..color = const Color(0x372d241b)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    void light(double x, double y, double amount) {
      c.drawCircle(
        Offset(x, y),
        amount * 3,
        Paint()
          ..shader =
              const RadialGradient(
                colors: [Color(0xdfffda79), Color(0x00fff1bd)],
              ).createShader(
                Rect.fromCircle(center: Offset(x, y), radius: amount * 3),
              ),
      );
      c.drawPath(
        Path()
          ..moveTo(x, y - amount)
          ..quadraticBezierTo(x, y, x + amount * .66, y)
          ..quadraticBezierTo(x, y, x, y + amount)
          ..quadraticBezierTo(x, y, x - amount * .66, y)
          ..quadraticBezierTo(x, y, x, y - amount),
        Paint()..color = night ? Colors.white : const Color(0xffc58931),
      );
    }

    light(128, 245, 16 + 11 * breath);
    light(573, 150, 23 + 12 * nod);
    light(616, 197, 11);
    // Rigid illustration pieces rotate at their bases. Keep the paws and ribbon independent of the curl.
    final paint = Paint()..filterQuality = FilterQuality.medium;
    void sheet() {
      c.drawImageRect(
        art,
        Rect.fromLTWH(0, 0, art.width * .31, art.height.toDouble()),
        const Rect.fromLTWH(0, 0, 667, 724),
        paint,
      );
    }

    final head = Path()
      ..moveTo(154, -18)
      ..lineTo(535, -18)
      ..lineTo(535, 268)
      ..lineTo(480, 279)
      ..lineTo(452, 309)
      ..lineTo(417, 312)
      ..lineTo(361, 285)
      ..lineTo(341, 265)
      ..lineTo(292, 302)
      ..lineTo(206, 302)
      ..close();
    // Coordinates follow the two ink contours of the original sheet.
    // The far ear sits behind the skull, the near one in front.
    final farEar = Path()
      ..moveTo(172, 16)
      ..lineTo(272, 17)
      ..lineTo(301, 108)
      ..quadraticBezierTo(258, 139, 252, 175)
      ..lineTo(178, 159)
      ..close();
    final ear = Path()
      ..moveTo(277, -16)
      ..lineTo(464, -16)
      ..lineTo(449, 111)
      ..quadraticBezierTo(403, 163, 312, 113)
      ..lineTo(276, 64)
      ..close();
    // The return of the plume wraps behind the bow. All coordinates are
    // in the artist's drawing space. The left haunch and feet stay planted.
    final curl = Path()
      ..moveTo(312, 562)
      ..cubicTo(389, 586, 406, 652, 461, 634)
      ..quadraticBezierTo(494, 592, 496, 533)
      ..lineTo(494, 445)
      ..lineTo(650, 445)
      ..lineTo(682, 730)
      ..lineTo(312, 730)
      ..close();
    final ribbons = Path()
      ..moveTo(483, 466)
      ..lineTo(497, 466)
      ..lineTo(506, 540)
      ..lineTo(478, 517)
      ..close()
      ..moveTo(502, 420)
      ..lineTo(600, 420)
      ..lineTo(586, 469)
      ..lineTo(558, 537)
      ..lineTo(530, 470)
      ..close();
    final moving = _mask(PathOperation.difference, curl, ribbons);
    final torso = _mask(
      PathOperation.difference,
      Path()..addRect(const Rect.fromLTWH(-30, -50, 740, 810)),
      head,
    );
    if (phase == 0 || phase == 1) {
      sheet();
      light(408, 361, 5);
      return;
    }
    {
      // Occluded fur, only exposed in the gap behind the far hind leg.
      c.save();
      c.clipPath(moving);
      c.save();
      c.clipRect(const Rect.fromLTRB(300, 551, 430, 625));
      sheet();
      c.restore();
      c.drawOval(
        const Rect.fromLTRB(340, 502, 531, 658),
        Paint()..color = const Color(0xffead6be),
      );
      c.clipPath(
        Path()
          ..moveTo(483, 505)
          ..quadraticBezierTo(518, 493, 552, 516)
          ..lineTo(534, 586)
          ..lineTo(466, 643)
          ..lineTo(436, 641)
          ..close(),
      );
      c.translate(-15, -47);
      sheet();
      c.restore();
      void joint(double x, double y, double angle) {
        c.translate(x, y);
        c.rotate(angle);
        c.translate(-x, -y);
      }

      c.save();
      joint(316, 698, pose.root);
      // Use the turn beneath the paws for the second joint. The end
      // follows the turn with its own damped spring.
      c.save();
      c.clipPath(
        _mask(
          PathOperation.union,
          curl,
          Path()..addRect(const Rect.fromLTRB(297, 569, 318, 730)),
        ),
      );
      c.clipRect(const Rect.fromLTRB(297, 539, 446, 739));
      sheet();
      c.restore();
      // Clip each side of the join in its parent coordinate frame, so
      // the two ink outlines cannot cross when the child rotates.
      c.clipRect(const Rect.fromLTRB(444, 395, 720, 760));
      joint(445, 690, pose.bend);
      void plumeSection(Rect bounds) {
        c.save();
        c.clipRect(bounds);
        c.clipPath(curl);
        c.clipRect(const Rect.fromLTRB(416, 437, 635, 740));
        // The fur below the ribbon supplies the small patch normally
        // hidden by the bow. Keep the outside contour and both paws still.
        c.save();
        c.clipPath(
          Path()
            ..moveTo(489, 486)
            ..quadraticBezierTo(542, 488, 574, 528)
            ..lineTo(561, 557)
            ..lineTo(483, 553)
            ..close(),
        );
        c.translate(0, -64);
        sheet();
        c.restore();
        c.clipPath(
          Path()
            ..moveTo(410, 564)
            ..lineTo(509, 549)
            ..lineTo(503, 465)
            ..lineTo(522, 468)
            ..lineTo(552, 543)
            ..lineTo(565, 541)
            ..lineTo(585, 509)
            ..lineTo(636, 508)
            ..lineTo(638, 742)
            ..lineTo(410, 742)
            ..close(),
        );
        sheet();
        c.restore();
      }

      plumeSection(const Rect.fromLTRB(410, 597, 655, 740));
      c.clipRect(const Rect.fromLTRB(410, 405, 675, 599));
      joint(540, 598, pose.tip);
      plumeSection(const Rect.fromLTRB(453, 418, 655, 626));
      c.restore();
    }
    // Extend neck fur under the knot, below both foreground pieces.
    c.save();
    c.clipPath(
      Path()
        ..moveTo(332, 248)
        ..lineTo(474, 243)
        ..quadraticBezierTo(491, 275, 474, 303)
        ..lineTo(405, 318)
        ..lineTo(349, 288)
        ..close(),
    );
    c.translate(3, 24);
    sheet();
    c.restore();
    c.save();
    c.clipPath(_mask(PathOperation.difference, torso, moving));
    sheet();
    c.restore();
    c.save();
    c.translate(411, 284);
    c.rotate(pose.head);
    c.translate(-411, -284 - 4 * breath);
    void rotateEar(Path piece, Offset hinge, double angle) {
      c.save();
      c.translate(hinge.dx, hinge.dy);
      c.rotate(angle);
      c.translate(-hinge.dx, -hinge.dy);
      c.clipPath(piece);
      sheet();
      c.restore();
    }

    // Both bases overlap at the temple, with a small amount of underfur
    // behind them for the frame where the tips move apart.
    c.save();
    c.clipPath(
      Path()
        ..moveTo(264, 94)
        ..lineTo(302, 99)
        ..lineTo(326, 144)
        ..lineTo(261, 143)
        ..close(),
    );
    c.translate(0, -33);
    sheet();
    c.restore();
    rotateEar(farEar, const Offset(261, 143), pose.farEar);
    c.save();
    c.clipPath(head);
    c.clipPath(_mask(PathOperation.difference, head, farEar));
    c.clipPath(_mask(PathOperation.difference, head, ear));
    sheet();
    c.restore();
    // Fill only the seam under the swiveling ear. Never cover the
    // stationary fur below it, or the ink where the two ears meet.
    c.save();
    c.clipPath(ear);
    c.clipPath(
      Path()
        ..moveTo(294, 110)
        ..quadraticBezierTo(378, 64, 429, 123)
        ..lineTo(421, 157)
        ..lineTo(311, 149)
        ..close(),
    );
    c.translate(0, -15);
    sheet();
    c.restore();
    rotateEar(ear, const Offset(355, 112), pose.ear);
    // Slide the original iris within the eye socket. Lids occlude the
    // iris from either edge, with a faster downstroke than the reopening.
    if (pose.look.abs() > .01 || pose.lookY.abs() > .01) {
      c.save();
      c.clipPath(
        Path()
          ..moveTo(309, 223)
          ..quadraticBezierTo(310, 202, 340, 201)
          ..quadraticBezierTo(333, 221, 309, 223)
          ..close(),
      );
      c.translate(pose.look * 4.2, 1.75 * pose.lookY - 1.45 * pose.look);
      sheet();
      c.restore();
    }
    if (closing > .001) {
      // The two lids meet on a single curved lash. Borrow the adjacent
      // cheek texture so the closed eye keeps the pencil grain.
      final top = ui.lerpDouble(180, 226, closing)!;
      final lower = ui.lerpDouble(251, 226, closing)!;
      final end = ui.lerpDouble(183, 199, closing)!;
      c.save();
      c.clipPath(
        Path()
          ..moveTo(300, 236)
          ..quadraticBezierTo(293, 186, 360, 184)
          ..quadraticBezierTo(354, 232, 300, 236)
          ..close(),
      );
      final lids = Path()
        ..moveTo(302, 230)
        ..quadraticBezierTo(331, top, 354, end)
        ..lineTo(370, 165)
        ..lineTo(280, 170)
        ..lineTo(285, 240)
        ..close()
        ..moveTo(302, 230)
        ..quadraticBezierTo(331, lower, 354, 216 - closing * 17)
        ..lineTo(362, 249)
        ..lineTo(293, 249)
        ..close();
      c.save();
      c.clipPath(lids);
      c.translate(-55, -10);
      sheet();
      c.restore();
      c.drawPath(
        Path()
          ..moveTo(302, 230)
          ..quadraticBezierTo(331, top, 354, end)
          ..quadraticBezierTo(331, top + 8, 305, 230)
          ..close(),
        Paint()
          ..color = const Color(
            0xff512f27,
          ).withValues(alpha: (closing * 3).clamp(0, 1)),
      );
      c.restore();
      // Only a sliver of the far eye is visible beside the bridge.
      c.save();
      c.clipPath(
        Path()
          ..moveTo(261, 218)
          ..quadraticBezierTo(273, 219, 273, 238)
          ..lineTo(269, 231)
          ..close(),
      );
      c.drawRect(
        Rect.fromLTWH(260, 214, 17, 24 * closing),
        Paint()..color = const Color(0xffe4c6ae),
      );
      c.drawLine(
        Offset(261, 218 + closing * 3),
        Offset(272, 224 + closing * 10),
        Paint()
          ..strokeWidth = 2
          ..color = const Color(0xff4e3028).withValues(alpha: closing),
      );
      c.restore();
    }
    c.restore();
    light(408, 361, 5 + 16 * pose.shine);
    for (final (i, p) in const [
      Offset(116, 512),
      Offset(210, 586),
      Offset(343, 654),
    ].indexed) {
      final k = .72 * pulse(1.03 + i * .175, .115);
      if (k > .01) {
        light(p.dx, p.dy, 21 * k);
      }
    }
  }
}

/// Replay only on the dedicated reading surfaces. The home thumbnail
/// stays inside the existing navigation button.
class ReplayFox extends StatefulWidget {
  final FoxScene scene;
  const ReplayFox(this.scene, {super.key});
  @override
  State<ReplayFox> createState() => _ReplayFoxState();
}

class _ReplayFoxState extends State<ReplayFox> {
  int take = 0;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.scene;
    return Semantics(
      button: true,
      label: '백여우 움직임 다시 보기',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => take++),
          child: FoxScene(
            widget.scene.cue,
            size: widget.scene.size,
            night: widget.scene.night,
            gaze: widget.scene.gaze,
            action: widget.scene.intent,
            take: take,
          ),
        ),
      ),
    );
  }
}
