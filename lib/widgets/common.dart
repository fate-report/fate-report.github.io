import 'shore.dart';
import 'moon.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 프리미엄 카드 - 부드러운 음영 + 큰 라운드
class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Border? border;
  final List<BoxShadow>? shadow;
  final Gradient? gradient;
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.color,
    this.border,
    this.shadow,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? AppColors.card) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: shadow ?? AppShadows.card,
        border: border ?? Border.all(color: rim, width: .7),
      ),
      child: child,
    );
  }
}

/// 그라데이션 프라이머리 버튼
class GradientButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool gold;
  const GradientButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.gold = false,
  });

  @override
  State<GradientButton> createState() => _ActionState();
}

class _ActionState extends State<GradientButton> {
  bool pressed = false;
  @override
  Widget build(BuildContext context) {
    final hint = widget.icon == Icons.info_outline;
    final light = hint || widget.gold;
    final duration = Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 120,
    );
    final radius = BorderRadius.circular(14);
    return Listener(
      onPointerDown: widget.onPressed == null
          ? null
          : (_) => setState(() => pressed = true),
      onPointerCancel: (_) => setState(() => pressed = false),
      onPointerUp: (_) => setState(() => pressed = false),
      child: AnimatedScale(
        scale: pressed ? 0.973 : 1,
        curve: Curves.easeOutCubic,
        duration: duration,
        child: AnimatedContainer(
          duration: duration,
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: pressed || hint
                ? null
                : [
                    const BoxShadow(
                      color: Color(0x20142740),
                      blurRadius: 13,
                      offset: Offset(0, 5),
                    ),
                  ],
          ),
          child: Material(
            color: Colors.transparent,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: radius,
                color: hint
                    ? const Color(0xffeee5d4)
                    : widget.onPressed == null
                    ? const Color(0xff707985)
                    : null,
                gradient: hint || widget.onPressed == null
                    ? null
                    : widget.gold
                    ? AppGradients.gold
                    : AppGradients.primaryBtn,
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: CustomPaint(
                  foregroundPainter: !light ? Etching(pressed: pressed) : null,
                  child: InkWell(
                    splashFactory: NoSplash.splashFactory,
                    highlightColor: const Color(0x09ffffff),
                    onTap: widget.onPressed,
                    onHighlightChanged: (v) {
                      if (mounted) {
                        setState(() => pressed = v);
                      }
                    },
                    borderRadius: radius,
                    child: AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOut,
                      margin: const EdgeInsets.all(4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 11,
                      ),
                      constraints: const BoxConstraints(minHeight: 46),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        gradient: RadialGradient(
                          radius: 1.4,
                          colors: [
                            Color(pressed ? 0x4efedda1 : 0x00fedda1),
                            const Color(0x00fedda1),
                          ],
                        ),
                        border: Border.all(
                          color: hint
                              ? const Color(0x7cbc9155)
                              : pressed
                              ? const Color(0xfff8d18c)
                              : const Color(0x91e8cb8f),
                          width: .8,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (hint ||
                              widget.icon == Icons.download ||
                              widget.icon == Icons.check)
                            Icon(
                              widget.icon,
                              size: 18,
                              color: light
                                  ? AppColors.primary
                                  : AppColors.goldLight,
                            )
                          else
                            AnimatedScale(
                              scale: pressed ? 1.28 : 1,
                              duration: duration,
                              child: const MoonMark(
                                4,
                                size: 23,
                                color: AppColors.goldLight,
                              ),
                            ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              widget.label,
                              textAlign: TextAlign.center,
                              style: AppTheme.sans(
                                size: hint ? 14 : 15.5,
                                height: 1.35,
                                weight: FontWeight.w700,
                                color: light ? AppColors.primary : Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 아웃라인 보조 버튼
class SoftOutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  const SoftOutlineButton({super.key, required this.label, this.onPressed});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.button),
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.16),
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            style: AppTheme.sans(
              size: 15,
              weight: FontWeight.w600,
              color: AppColors.primarySoft,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}

/// 얇은 금색 그라데이션 라인
class GoldHairline extends StatelessWidget {
  final double width;
  const GoldHairline({super.key, this.width = 44});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 2.5,
      decoration: BoxDecoration(
        gradient: AppGradients.gold,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

/// 작은 eyebrow 라벨
class Eyebrow extends StatelessWidget {
  final String text;
  const Eyebrow(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: AppTheme.sans(
        size: 11.5,
        weight: FontWeight.w700,
        color: AppColors.goldInk,
        letterSpacing: 2.5,
        height: 1,
      ),
    );
  }
}

/// 섹션 제목 (eyebrow + 명조 타이틀)
class SectionHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;
  const SectionHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
  });
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(eyebrow),
        const SizedBox(height: 10),
        Text(title, style: AppTheme.serif(size: 22, height: 1.35)),
        if (subtitle != null) ...[
          const SizedBox(height: 8),
          Text(
            subtitle!,
            style: AppTheme.sans(size: 14, color: AppColors.mutedForeground),
          ),
        ],
      ],
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final double size;
  const SectionTitle(this.text, {super.key, this.size = 20});
  @override
  Widget build(BuildContext context) {
    return Text(text, style: AppTheme.serif(size: size, height: 1.35));
  }
}

class BodyText extends StatelessWidget {
  final String text;
  final Color? color;
  final double size;
  final FontWeight weight;
  final TextAlign align;
  const BodyText(
    this.text, {
    super.key,
    this.color,
    this.size = 15,
    this.weight = FontWeight.w400,
    this.align = TextAlign.start,
  });
  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: align,
      style: AppTheme.sans(size: size, weight: weight, color: color),
    );
  }
}

class ComingSoonBadge extends StatelessWidget {
  const ComingSoonBadge({super.key});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'COMING SOON',
        style: AppTheme.sans(
          size: 9.5,
          weight: FontWeight.w700,
          color: AppColors.goldInk,
          letterSpacing: 1.5,
          height: 1,
        ),
      ),
    );
  }
}

class MutedLabel extends StatelessWidget {
  final String text;
  const MutedLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: AppTheme.sans(
        size: 13,
        weight: FontWeight.w500,
        color: AppColors.mutedForeground,
      ),
    );
  }
}

/// 페이지 그라데이션 배경 래퍼
class PageBackground extends StatelessWidget {
  final Widget child;
  const PageBackground({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppGradients.page),
      child: StudioSurface(child),
    );
  }
}

/// 에디토리얼 스타일 부드러운 화면 전환 라우트 (0.28초 페이드 + 16px 상승, 동작 줄이기 설정 자동 존중)
Route<T> smoothRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// 카드·사주 기둥을 최초 1회만 부드럽게 순차 등장시키는 위젯 (GPU 가속, 동작 줄이기 설정 존중)
class StaggeredReveal extends StatefulWidget {
  final Widget child;
  final int index;
  final int staggerMs;
  final int durationMs;
  final int maxDelayMs;
  final double offsetY;

  const StaggeredReveal({
    super.key,
    required this.child,
    this.index = 0,
    this.staggerMs = 65,
    this.durationMs = 340,
    this.maxDelayMs = 300,
    this.offsetY = 12.0,
  });

  @override
  State<StaggeredReveal> createState() => _StaggeredRevealState();
}

class _StaggeredRevealState extends State<StaggeredReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;
  Timer? _delayTimer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.durationMs),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _ctrl.value = 1.0;
      return;
    }
    final delayMs = (widget.index * widget.staggerMs).clamp(
      0,
      widget.maxDelayMs,
    );
    if (delayMs == 0) {
      _ctrl.forward();
    } else {
      _delayTimer = Timer(Duration(milliseconds: delayMs), () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _anim,
      child: AnimatedBuilder(
        animation: _anim,
        child: widget.child,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, (1.0 - _anim.value) * widget.offsetY),
          child: child,
        ),
      ),
    );
  }
}
