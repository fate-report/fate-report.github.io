import 'shore.dart';
import 'fox.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

const brass = Color(0xff92642c);
const rim = Color(0xffe7dece);
const parchment = Color(0xfffaf7ef);

class MoonMark extends StatelessWidget {
  final int index;
  final double size;
  final Color color;
  const MoonMark(this.index, {super.key, this.size = 42, this.color = brass});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _Mark(index, color));
}

class _Mark extends CustomPainter {
  final int index;
  final Color color;
  const _Mark(this.index, this.color);
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 48);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeCap = StrokeCap.round;
    final f = Paint()..color = color;
    void circle(double x, double y, double r) =>
        c.drawCircle(Offset(x, y), r, p);
    void line(double x, double y, double a, double b) =>
        c.drawLine(Offset(x, y), Offset(a, b), p);
    void star(double x, double y) {
      c.drawPath(
        Path()
          ..moveTo(x, y - 5)
          ..quadraticBezierTo(x + 1, y - 1, x + 4, y)
          ..quadraticBezierTo(x + 1, y + 1, x, y + 5)
          ..quadraticBezierTo(x - 1, y + 1, x - 4, y)
          ..quadraticBezierTo(x - 1, y - 1, x, y - 5)
          ..close(),
        f,
      );
    }

    if (index == 0) {
      circle(24, 23, 16);
      star(24, 9);
      for (int i = 0; i < 4; i++) {
        double x = 13 + i * 7;
        line(x, i == 2 ? 16 : 20, x, i == 2 ? 32 : 29);
        line(x - 1.5, 25, x + 1.5, 25);
      }
    } else if (index == 1) {
      circle(17, 25, 12);
      circle(31, 25, 12);
      star(24, 9);
      star(24, 40);
    } else if (index == 2) {
      for (final a in [-1, 1]) {
        c.save();
        c.translate(24, 34);
        c.scale(a.toDouble(), 1);
        c.drawPath(
          Path()
            ..moveTo(0, 0)
            ..quadraticBezierTo(8, -19, 18, -18)
            ..quadraticBezierTo(18, -2, 0, 0)
            ..quadraticBezierTo(12, 6, 20, -6),
          p,
        );
        c.restore();
      }
      c.drawPath(
        Path()
          ..moveTo(18, 22)
          ..quadraticBezierTo(18, 15, 24, 7)
          ..quadraticBezierTo(30, 15, 30, 22),
        p,
      );
      star(24, 23);
    } else if (index == 3) {
      for (int j = 0; j < 3; j++) {
        double y = 23 + j * 6;
        c.drawPath(
          Path()
            ..moveTo(5, y)
            ..cubicTo(16, y - 10, 28, y + 10, 43, y - 2),
          p,
        );
      }
      circle(29, 12, 6);
    } else {
      circle(24, 22, 17);
      circle(24, 22, 12);
      c.drawCircle(const Offset(24, 22), 7, f);
      line(2, 33, 46, 33);
      line(9, 37, 39, 37);
      line(16, 41, 32, 41);
    }
  }

  @override
  bool shouldRepaint(_Mark old) => index != old.index || color != old.color;
}

class Chapter extends StatelessWidget {
  final String title;
  final String? subtitle;
  final int index;
  const Chapter(this.title, this.index, {this.subtitle, super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 19),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTheme.serif(size: 24, letterSpacing: -.9, height: 1.4),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            style: AppTheme.sans(
              size: 13.5,
              color: AppColors.mutedForeground,
              height: 1.55,
            ),
          ),
        ],
      ],
    ),
  );
}

class ProcessHeader extends StatelessWidget {
  final int current;
  final String title;
  final VoidCallback back;
  const ProcessHeader(this.title, this.current, this.back, {super.key});
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(7, 4, 15, 6),
        child: Row(
          children: [
            IconButton(
              onPressed: back,
              tooltip: '이전',
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            ),
            Expanded(
              child: Text(
                title,
                style: AppTheme.sans(
                  size: 15,
                  weight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: showFox,
              builder: (context, show, _) => IconButton(
                tooltip: show ? '그림 없이 읽기' : '백여우 보기',
                onPressed: () => showFox.value = !show,
                icon: show
                    ? const MoonMark(4, size: 30)
                    : const Icon(
                        Icons.visibility_off_outlined,
                        size: 21,
                        color: brass,
                      ),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 10),
        child: Row(
          children: [
            for (int i = 0; i < 3; i++) ...[
              if (i > 0)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    height: 1,
                    color: i <= current ? AppColors.gold : rim,
                  ),
                ),
              AnimatedContainer(
                duration: Duration(
                  milliseconds: MediaQuery.disableAnimationsOf(context)
                      ? 0
                      : 220,
                ),
                width: 21,
                height: 21,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i == current
                      ? AppColors.primary
                      : i < current
                      ? brass
                      : Colors.transparent,
                  border: Border.all(
                    color: i > current
                        ? const Color(0xffc4b8a3)
                        : Colors.transparent,
                  ),
                ),
                alignment: Alignment.center,
                child: i < current
                    ? const Icon(Icons.check, size: 13, color: Colors.white)
                    : Text(
                        '${i + 1}',
                        style: AppTheme.sans(
                          size: 11,
                          weight: FontWeight.w700,
                          height: 1,
                          color: i == current
                              ? Colors.white
                              : AppColors.mutedForeground,
                        ),
                      ),
              ),
              const SizedBox(width: 5),
              Text(
                ['기본정보', '명식 확인', '질문'][i],
                style: AppTheme.sans(
                  size: 12.5,
                  weight: i == current ? FontWeight.w700 : FontWeight.w500,
                  color: i == current
                      ? AppColors.primary
                      : AppColors.mutedForeground,
                ),
              ),
            ],
          ],
        ),
      ),
    ],
  );
}

class NightArt extends StatelessWidget {
  final double height;
  const NightArt({super.key, required this.height});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: height,
    child: ColoredBox(
      color: AppColors.primary,
      child: Image.asset(
        'assets/images/moon.png',
        fit: BoxFit.cover,
        alignment: const Alignment(.3, -.52),
        excludeFromSemantics: true,
      ),
    ),
  );
}

class StudioSurface extends StatelessWidget {
  final Widget child;
  const StudioSurface(this.child, {super.key});
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < 920) return child;
    return ColoredBox(
      color: const Color(0xffe9e4db),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1360),
          child: Row(
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/images/moon.png',
                      fit: BoxFit.cover,
                      alignment: const Alignment(.64, 0),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x00000000),
                            Color(0x09142338),
                            Color(0xe6142239),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 38,
                      bottom: 60,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const MoonMark(
                            4,
                            color: AppColors.goldLight,
                            size: 46,
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'F A T E   R E P O R T',
                            style: AppTheme.sans(
                              size: 13,
                              color: AppColors.goldLight,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '네 기둥에 담긴\n나의 사주 이야기',
                            style: AppTheme.serif(
                              size: 32,
                              color: Colors.white,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 540,
                child: ColoredBox(color: AppColors.background, child: child),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GuideNote extends StatelessWidget {
  final String note;
  final String? title;
  final int gaze;
  final bool listening, reading;
  final int? season;
  final FoxAction? action;
  final int event;
  const GuideNote(
    this.note, {
    super.key,
    this.title,
    this.gaze = 2,
    this.listening = false,
    this.reading = false,
    this.season,
    this.action,
    this.event = 0,
  });
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: showFox,
    builder: (ctx, show, _) => LayoutBuilder(
      builder: (context, c) {
        final artWidth = (c.maxWidth * .436).clamp(112.0, 174.0);

        final scaled = MediaQuery.textScalerOf(context).scale(14) > 16;
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              if (show)
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: Shore(
                        season ??
                            (listening
                                ? 2
                                : reading
                                ? 1
                                : 0),
                      ),
                    ),
                  ),
                ),
              Container(
                width: double.infinity,
                constraints: BoxConstraints(
                  minHeight: show ? artWidth * .88 + 16 : 0,
                ),
                padding: EdgeInsets.fromLTRB(
                  17,
                  14,
                  show ? artWidth * .94 : 14,
                  show ? 32 : 16,
                ),
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (title != null) ...[
                      Text(
                        title!,
                        style: AppTheme.serif(
                          size: c.maxWidth < 343 ? 20 : 22.5,
                          height: 1.35,
                          letterSpacing: -.83,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        note,
                        style: AppTheme.sans(
                          size: 13.5,
                          height: 1.55,
                          color: AppColors.primarySoft,
                          letterSpacing: -.32,
                        ),
                      ),
                    ),
                    if (scaled && show) const SizedBox(height: 8),
                  ],
                ),
              ),
              if (show)
                Positioned(
                  right: -5,
                  bottom: 10,
                  child: ReplayFox(
                    FoxScene(
                      "$event/$note",
                      action: action,
                      size: artWidth,
                      gaze: gaze,
                      listening: listening,
                      reading: reading,
                      night: true,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}
