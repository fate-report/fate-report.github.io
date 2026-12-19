import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 한지 카드 - 얇은 결 테두리 + 부드러운 음영 + 큰 라운드.
/// [onTap]을 주면 카드 안쪽 투명 Material에 잉크 물결이 보인다
/// (카드 바깥에 InkWell을 두면 불투명한 카드 배경에 물결이 가려진다).
class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Border? border;
  final List<BoxShadow>? shadow;
  final Gradient? gradient;
  final VoidCallback? onTap;
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.color,
    this.border,
    this.shadow,
    this.gradient,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.card);
    final content = Padding(padding: padding, child: child);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? AppColors.card) : null,
        gradient: gradient,
        borderRadius: radius,
        boxShadow: shadow ?? AppShadows.card,
        border: border ?? Border.all(color: AppColors.line),
      ),
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: radius,
                onTap: onTap,
                splashColor: AppColors.gold.withValues(alpha: 0.10),
                highlightColor: AppColors.gold.withValues(alpha: 0.05),
                hoverColor: AppColors.gold.withValues(alpha: 0.03),
                child: content,
              ),
            ),
    );
  }
}

/// 기본 버튼. 기본값은 먹색, [gold]=true는 주홍 인감색 대표 행동 버튼.
class GradientButton extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.button),
        onTap: onPressed,
        child: Ink(
          decoration: BoxDecoration(
            gradient: gold ? AppGradients.gold : AppGradients.primaryBtn,
            borderRadius: BorderRadius.circular(AppRadius.button),
            boxShadow: gold ? AppShadows.gold : AppShadows.elevated,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 16),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon,
                      size: 18,
                      color: gold ? Colors.white : AppColors.goldLight),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.sans(
                      size: 15.5,
                      weight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.2,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ],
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
            border: Border.all(color: AppColors.line, width: 1.5),
          ),
          child: Text(label,
              style: AppTheme.sans(
                  size: 15,
                  weight: FontWeight.w600,
                  color: AppColors.primarySoft,
                  height: 1)),
        ),
      ),
    );
  }
}

/// 황토 → 주홍으로 번지는 얇은 장식 선
class GoldHairline extends StatelessWidget {
  final double width;
  const GoldHairline({super.key, this.width = 44});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 2.5,
      decoration: BoxDecoration(
        gradient: AppGradients.hairline,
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

/// 섹션 제목 (선택 eyebrow + 명조 타이틀)
class SectionHeader extends StatelessWidget {
  final String? eyebrow;
  final String title;
  final String? subtitle;
  const SectionHeader({
    super.key,
    this.eyebrow,
    required this.title,
    this.subtitle,
  });
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow != null) ...[
          Eyebrow(eyebrow!),
          const SizedBox(height: 10),
        ],
        Text(title, style: AppTheme.serif(size: 20, height: 1.35)),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(subtitle!,
              style: AppTheme.sans(
                  size: 13.5, color: AppColors.mutedForeground)),
        ],
      ],
    );
  }
}

/// 주홍 인감 도장 (命). 브랜드 표식이라 화면당 한두 곳에만 쓴다.
class SealStamp extends StatelessWidget {
  final double size;
  final String glyph;
  const SealStamp({super.key, this.size = 32, this.glyph = '命'});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Transform.rotate(
        angle: -0.05,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.seal,
            borderRadius: BorderRadius.circular(size * 0.2),
            boxShadow: [
              BoxShadow(
                color: AppColors.seal.withValues(alpha: 0.22),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            glyph,
            style: AppTheme.serif(
              size: size * 0.56,
              weight: FontWeight.w700,
              color: const Color(0xFFFFF4E8),
              height: 1,
            ),
          ),
        ),
      ),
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
    return Text(text,
        textAlign: align,
        style: AppTheme.sans(size: size, weight: weight, color: color));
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
      child: Text('COMING SOON',
          style: AppTheme.sans(
              size: 9.5,
              weight: FontWeight.w700,
              color: AppColors.goldInk,
              letterSpacing: 1.5,
              height: 1)),
    );
  }
}

class MutedLabel extends StatelessWidget {
  final String text;
  const MutedLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: AppTheme.sans(
            size: 13, weight: FontWeight.w500, color: AppColors.mutedForeground));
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
      child: child,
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
    final delayMs = (widget.index * widget.staggerMs).clamp(0, widget.maxDelayMs);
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
