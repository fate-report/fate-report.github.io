import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../content/copy.dart';
import '../services/app_state.dart';
import 'input_screen.dart';

/// 첫 화면 (F1) — B 보름밤 한지.
/// 달 → 토끼 → 글 → 칩 → 버튼 순서로 나타나고, 토끼는 달과 함께 천천히 떠 있다.
/// 칩을 고르면 토끼가 폴짝 반응한다.

class _C {
  static const paper = Color(0xFFF4EEE2);
  static const paperDeep = Color(0xFFEBE2D1);
  static const ink = Color(0xFF1E2547);
  static const inkSoft = Color(0xFF6B6577);
  static const night = Color(0xFF232B52);
  static const moonCore = Color(0xFFFFF6D8);
  static const moonEdge = Color(0xFFF0D594);
  static const gold = Color(0xFFC9A45C);
  static const chip = Color(0xFFEAE1CF);
}

class _Q {
  final AnalysisCategory category;
  final String label;
  const _Q(this.category, this.label);
}

const _questions = <_Q>[
  _Q(AnalysisCategory.compatibility, '그 사람과 궁합'),
  _Q(AnalysisCategory.love, '그 사람 속마음'),
  _Q(AnalysisCategory.pattern, '반복되는 고민'),
  _Q(AnalysisCategory.basic, '타고난 나'),
];

TextStyle _sans(double size,
        {FontWeight w = FontWeight.w400,
        Color color = _C.ink,
        double height = 1.4,
        double ls = 0}) =>
    GoogleFonts.notoSansKr(
        fontSize: size,
        fontWeight: w,
        color: color,
        height: height,
        letterSpacing: ls);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  late final AnimationController _float =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  late final AnimationController _hop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  int? _picked;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.of(context).disableAnimations;
    if (reduce) {
      _intro.value = 1;
      _float.stop();
    } else if (!_intro.isAnimating && _intro.value == 0) {
      _intro.forward();
      _float.repeat();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _float.dispose();
    _hop.dispose();
    super.dispose();
  }

  void _pick(int i) {
    setState(() => _picked = i);
    if (!MediaQuery.of(context).disableAnimations) _hop.forward(from: 0);
  }

  void _start() {
    final i = _picked;
    if (i == null) return;
    final cat = _questions[i].category;
    context.read<AppState>().selectCategory(cat);
    Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (_, __, ___) => InputScreen(category: cat),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOutCubic),
        child: child,
      ),
    ));
  }

  /// 0~1 구간 [a,b]에서 0→1로 가는 곡선 값
  Animation<double> _seg(double a, double b, [Curve c = Curves.easeOutCubic]) =>
      CurvedAnimation(parent: _intro, curve: Interval(a, b, curve: c));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _C.paper,
      body: Stack(
        children: [
          const Positioned.fill(child: _PaperTexture()),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: LayoutBuilder(builder: (context, box) {
                  final h = box.maxHeight;
                  final sceneH = (h * 0.52).clamp(300.0, 460.0);
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: h),
                      child: Column(
                        children: [
                          SizedBox(height: sceneH, child: _scene(sceneH)),
                          _text(),
                          const SizedBox(height: 26),
                          _chips(),
                          const SizedBox(height: 28),
                          _button(),
                          const SizedBox(height: 14),
                          _fadeUp(
                            _seg(0.75, 1),
                            Text('사주 풀이는 참고용이에요. 결정은 스스로 내려 주세요.',
                                style: _sans(11.5, color: _C.inkSoft.withValues(alpha: 0.7))),
                          ),
                          const SizedBox(height: 18),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────── 달밤 장면 ─────────
  Widget _scene(double sceneH) {
    final night = _seg(0.0, 0.45);
    final moon = _seg(0.05, 0.5);
    final rabbit = _seg(0.2, 0.62, Curves.easeOutBack);
    final moonD = sceneH * 0.6;
    final rabbitH = sceneH * 0.66;

    return AnimatedBuilder(
      animation: Listenable.merge([_intro, _float, _hop]),
      builder: (context, _) {
        final t = _float.value * 2 * math.pi;
        final bob = math.sin(t) * 5; // 토끼: 천천히 떠 있기
        final moonBob = math.sin(t + 0.9) * 2.5; // 달: 토끼보다 살짝 늦게
        // 폴짝: 위로 떴다가 내려오며 살짝 눌림
        final hv = _hop.value;
        final jump = -math.sin(hv * math.pi) * 16;
        final squash = hv < 0.15
            ? 1 - (hv / 0.15) * 0.05
            : hv > 0.82
                ? 1 - math.sin((hv - 0.82) / 0.18 * math.pi) * 0.04
                : 1 + math.sin((hv - 0.15) / 0.67 * math.pi) * 0.03;

        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // 밤하늘 먹 번짐
            Positioned(
              left: -40, right: -40, top: -50, bottom: -10,
              child: Opacity(
                opacity: night.value,
                child: Transform.scale(
                  scale: 0.94 + 0.06 * night.value,
                  child: const _NightWash(),
                ),
              ),
            ),
            // 별
            Positioned.fill(
              child: Opacity(
                opacity: night.value,
                child: CustomPaint(painter: _StarsPainter(_float.value)),
              ),
            ),
            // 보름달
            Positioned(
              top: sceneH * 0.1 + moonBob,
              child: Opacity(
                opacity: moon.value,
                child: Transform.scale(
                  scale: 0.9 + 0.1 * moon.value,
                  child: _Moon(size: moonD),
                ),
              ),
            ),
            // 바닥 그림자 (토끼가 뜨면 작아짐)
            Positioned(
              bottom: sceneH * 0.035,
              child: Opacity(
                opacity: rabbit.value.clamp(0.0, 1.0) * 0.9,
                child: Transform.scale(
                  scaleX: 1 - (-(bob + jump)) / 90,
                  child: Container(
                    width: rabbitH * 0.5,
                    height: 16,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(40),
                      gradient: RadialGradient(colors: [
                        _C.ink.withValues(alpha: 0.18),
                        _C.ink.withValues(alpha: 0),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
            // 토끼
            Positioned(
              bottom: sceneH * 0.05,
              child: Opacity(
                opacity: rabbit.value.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, (1 - rabbit.value) * 28 + bob + jump),
                  child: Transform(
                    alignment: Alignment.bottomCenter,
                    transform: Matrix4.diagonal3Values(2 - squash, squash, 1),
                    child: Image.asset(
                      'assets/images/rabbit/rabbit_c.png',
                      height: rabbitH,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ───────── 글 ─────────
  Widget _text() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        children: [
          _fadeUp(
            _seg(0.38, 0.72),
            Text('오늘 마음에 걸린 거\n있어요?',
                textAlign: TextAlign.center,
                style: _sans(28, w: FontWeight.w700, height: 1.32, ls: -0.6)),
          ),
          const SizedBox(height: 12),
          _fadeUp(
            _seg(0.46, 0.78),
            Text('내 사주로 빚은 한 줄 답을 건네 드려요',
                textAlign: TextAlign.center,
                style: _sans(15, color: _C.inkSoft)),
          ),
        ],
      ),
    );
  }

  // ───────── 질문 칩 ─────────
  Widget _chips() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 10,
        children: List.generate(_questions.length, (i) {
          final a = i * 0.05;
          return _fadeUp(
            _seg(0.55 + a, 0.85 + a.clamp(0, 0.15)),
            _Chip(
              label: _questions[i].label,
              selected: _picked == i,
              onTap: () => _pick(i),
            ),
          );
        }),
      ),
    );
  }

  // ───────── 시작 버튼 ─────────
  Widget _button() {
    final on = _picked != null;
    return _fadeUp(
      _seg(0.7, 1),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: _Pressable(
          onTap: on ? _start : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            height: 56,
            decoration: BoxDecoration(
              color: on ? _C.ink : _C.ink.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(28),
              boxShadow: on
                  ? [
                      BoxShadow(
                          color: _C.ink.withValues(alpha: 0.22),
                          blurRadius: 18,
                          offset: const Offset(0, 8))
                    ]
                  : const [],
            ),
            alignment: Alignment.center,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                on ? '시작하기' : '질문을 골라 주세요',
                key: ValueKey(on),
                style: _sans(16.5,
                    w: FontWeight.w600,
                    color: on ? Colors.white : _C.ink.withValues(alpha: 0.55)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fadeUp(Animation<double> a, Widget child) {
    return AnimatedBuilder(
      animation: a,
      builder: (_, c) => Opacity(
        opacity: a.value.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, (1 - a.value) * 14), child: c),
      ),
      child: child,
    );
  }
}

// ───────── 부품 ─────────

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Chip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: _Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? _C.ink : _C.chip,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
                color: selected ? _C.ink : _C.gold.withValues(alpha: 0.22)),
          ),
          child: Text(label,
              style: _sans(15,
                  w: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? Colors.white : _C.ink.withValues(alpha: 0.82))),
        ),
      ),
    );
  }
}

/// 누르면 살짝 작아졌다 돌아온다.
class _Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _Pressable({required this.child, this.onTap});
  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.95 : 1,
          duration: Duration(milliseconds: _down ? 90 : 220),
          curve: _down ? Curves.easeOut : Curves.easeOutBack,
          child: widget.child,
        ),
      ),
    );
  }
}

class _Moon extends StatelessWidget {
  final double size;
  const _Moon({required this.size});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(
            center: Alignment(-0.25, -0.3),
            radius: 0.9,
            colors: [_C.moonCore, Color(0xFFF8E6B0), _C.moonEdge],
            stops: [0, 0.6, 1],
          ),
          boxShadow: [
            BoxShadow(color: _C.moonEdge.withValues(alpha: 0.55), blurRadius: 60, spreadRadius: 6),
            BoxShadow(color: _C.moonCore.withValues(alpha: 0.35), blurRadius: 120, spreadRadius: 20),
          ],
        ),
        child: CustomPaint(painter: _MoonTexture()),
      ),
    );
  }
}

class _MoonTexture extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = math.Random(7);
    final c = s.center(Offset.zero);
    final R = s.width / 2;
    final p = Paint()..color = const Color(0xFFD4B06A).withValues(alpha: 0.10);
    for (var i = 0; i < 9; i++) {
      final ang = r.nextDouble() * 2 * math.pi;
      final dist = math.sqrt(r.nextDouble()) * R * 0.78;
      final rad = R * (0.03 + r.nextDouble() * 0.07);
      canvas.drawCircle(c + Offset(math.cos(ang), math.sin(ang)) * dist, rad, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// 한지 위에 먹이 번진 듯한 밤하늘 (겹친 번짐 여러 개 + 흐림)
class _NightWash extends StatelessWidget {
  const _NightWash();
  @override
  Widget build(BuildContext context) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
      child: CustomPaint(painter: _InkPainter()),
    );
  }
}

class _InkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height * 0.36);
    final base = math.min(s.width, s.height);
    // 가운데 진한 먹
    canvas.drawCircle(c, base * 0.44, Paint()..color = _C.night);
    // 가장자리 번짐: 크기·진하기가 다른 원을 흩뿌림
    final r = math.Random(11);
    for (var i = 0; i < 26; i++) {
      final a = i / 26 * 2 * math.pi + r.nextDouble() * 0.2;
      final d = base * (0.38 + r.nextDouble() * 0.07);
      final rad = base * (0.06 + r.nextDouble() * 0.07);
      canvas.drawCircle(
          c + Offset(math.cos(a) * d, math.sin(a) * d * 1.05),
          rad,
          Paint()..color = _C.night.withValues(alpha: 0.55 + r.nextDouble() * 0.4));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _StarsPainter extends CustomPainter {
  final double t;
  _StarsPainter(this.t);
  static const _stars = [
    [0.18, 0.22, 1.0], [0.82, 0.16, 1.6], [0.88, 0.42, 0.9], [0.12, 0.5, 1.4],
    [0.74, 0.08, 0.8], [0.26, 0.1, 0.9], [0.9, 0.62, 1.1], [0.08, 0.32, 0.8],
  ];
  @override
  void paint(Canvas canvas, Size s) {
    for (var i = 0; i < _stars.length; i++) {
      final st = _stars[i];
      final tw = 0.55 + 0.45 * math.sin(t * 2 * math.pi + i * 1.7);
      final p = Paint()..color = const Color(0xFFF3DFA6).withValues(alpha: tw);
      final o = Offset(st[0] * s.width, st[1] * s.height);
      if (st[2] > 1.3) {
        // 반짝이는 십자 별
        final l = 6.0 * st[2];
        final path = Path()
          ..moveTo(o.dx, o.dy - l)
          ..quadraticBezierTo(o.dx, o.dy, o.dx + l * 0.7, o.dy)
          ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + l)
          ..quadraticBezierTo(o.dx, o.dy, o.dx - l * 0.7, o.dy)
          ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - l);
        canvas.drawPath(path, p);
      } else {
        canvas.drawCircle(o, 1.6 * st[2], p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _StarsPainter old) => old.t != t;
}

/// 한지 결: 아주 옅은 점과 섬유
class _PaperTexture extends StatelessWidget {
  const _PaperTexture();
  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _PaperPainter()));
}

class _PaperPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = math.Random(3);
    final dot = Paint();
    final n = (s.width * s.height / 90).round();
    for (var i = 0; i < n; i++) {
      dot.color = (r.nextBool() ? _C.paperDeep : Colors.white)
          .withValues(alpha: 0.35 + r.nextDouble() * 0.4);
      canvas.drawCircle(
          Offset(r.nextDouble() * s.width, r.nextDouble() * s.height), 0.6 + r.nextDouble() * 0.6, dot);
    }
    final fiber = Paint()
      ..color = const Color(0xFFD9CDB5).withValues(alpha: 0.25)
      ..strokeWidth = 0.6
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < n ~/ 60; i++) {
      final o = Offset(r.nextDouble() * s.width, r.nextDouble() * s.height);
      final a = r.nextDouble() * math.pi;
      final l = 6 + r.nextDouble() * 14;
      canvas.drawLine(o, o + Offset(math.cos(a), math.sin(a)) * l, fiber);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
