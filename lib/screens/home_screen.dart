import '../widgets/fox.dart';
import '../widgets/moon.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../content/copy.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../services/app_state.dart';
import 'input_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageBackground(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _HeroSection()),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _CategorySection(),
                        const SizedBox(height: 40),
                        const _TrustSection(),
                        const SizedBox(height: 40),
                        const _ComingSoonSection(),
                        const SizedBox(height: 40),
                        const _FaqSection(),
                        const SizedBox(height: 28),
                        _FooterNotice(),
                        const SizedBox(height: 20),
                        Center(
                          child: Text(
                            'Fate Report',
                            style: AppTheme.serif(
                              size: 14,
                              color: AppColors.mutedForeground,
                              letterSpacing: 3,
                            ),
                          ),
                        ),
                      ],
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

// ─────────────── 히어로 (풀블리드 달밤 이미지 + 자연스러운 크림 페이드) ───────────────
class _HeroSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width >= 920) {
      return const SizedBox(height: 44);
    }
    return LayoutBuilder(
      builder: (context, c) {
        final h = c.maxWidth * .704;
        return Stack(
          children: [
            NightArt(height: h),
            Positioned(
              left: 24,
              top: 22,
              width: c.maxWidth * .55,
              child: SafeArea(
                bottom: false,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const MoonMark(
                            4,
                            size: 29,
                            color: AppColors.goldLight,
                          ),
                          const SizedBox(width: 9),
                          Text(
                            'FATE REPORT',
                            style: AppTheme.sans(
                              size: 11,
                              letterSpacing: 2.8,
                              weight: FontWeight.w600,
                              color: AppColors.goldLight,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: h * .10),
                      Text(
                        '사주로 읽는\n나의 흐름',
                        style:
                            AppTheme.serif(
                              size: 32,
                              color: Colors.white,
                              letterSpacing: -1,
                              height: 1.42,
                            ).copyWith(
                              shadows: [
                                const Shadow(
                                  blurRadius: 12,
                                  color: AppColors.primary,
                                ),
                              ],
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -1,
              left: 0,
              right: 0,
              child: Container(
                height: 21,
                decoration: const BoxDecoration(
                  color: Color(0xfff9f7f1),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection();
  @override
  Widget build(BuildContext context) {
    final entries = [
      for (final k in [
        AnalysisCategory.basic,
        AnalysisCategory.compatibility,
        AnalysisCategory.love,
        AnalysisCategory.pattern,
      ])
        categoryList.firstWhere((e) => e.category == k),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Chapter('무엇이 궁금하세요?', 0),
        SoftCard(
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(23),
            child: Column(
              children: [
                for (int i = 0; i < entries.length; i++) ...[
                  if (i > 1)
                    const Divider(
                      height: 1,
                      indent: 74,
                      endIndent: 21,
                      color: rim,
                    ),
                  Material(
                    color: i == 0 ? AppColors.primary : Colors.white,
                    child: InkWell(
                      onTap: () {
                        final info = entries[i];
                        context.read<AppState>().selectCategory(info.category);
                        Navigator.of(context).push(
                          smoothRoute(InputScreen(category: info.category)),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 18,
                        ),
                        child: Row(
                          children: [
                            if (i == 0)
                              ValueListenableBuilder<bool>(
                                valueListenable: showFox,
                                builder: (ctx, show, _) => show
                                    ? const FoxScene(
                                        'home',
                                        size: 61,
                                        night: true,
                                      )
                                    : const MoonMark(
                                        0,
                                        size: 44,
                                        color: AppColors.goldLight,
                                      ),
                              )
                            else
                              MoonMark(
                                i,
                                color: i == 0 ? AppColors.goldLight : brass,
                                size: 44,
                              ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entries[i].plainName,
                                    style: AppTheme.serif(
                                      size: 17,
                                      color: i == 0
                                          ? Colors.white
                                          : AppColors.primary,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    entries[i].questionTitle,
                                    style: AppTheme.sans(
                                      size: 12.6,
                                      letterSpacing: -.35,
                                      height: 1.5,
                                      color: i == 0
                                          ? const Color(0xffe0e6ee)
                                          : AppColors.mutedForeground,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: i == 0 ? AppColors.goldLight : brass,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TrustSection extends StatelessWidget {
  const _TrustSection();
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(eyebrow: 'WHY TRUST US', title: '왜 믿을 만한가요?'),
        const SizedBox(height: 18),
        ...AppCopy.trustCards.asMap().entries.map((e) {
          final idx = e.key + 1;
          final card = e.value;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SoftCard(
              padding: const EdgeInsets.all(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.5),
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$idx',
                      style: AppTheme.serif(
                        size: 13,
                        weight: FontWeight.w700,
                        color: AppColors.goldInk,
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          card.title,
                          style: AppTheme.sans(
                            size: 15,
                            weight: FontWeight.w700,
                            color: AppColors.primary,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        BodyText(
                          card.desc,
                          size: 13.5,
                          color: AppColors.mutedForeground,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

// ─────────────── 마스터 엔진 지원 분석 주제 (LIVE) ───────────────
class _ComingSoonSection extends StatelessWidget {
  const _ComingSoonSection();
  @override
  Widget build(BuildContext context) {
    return SoftCard(
      color: AppColors.backgroundAlt,
      shadow: const [],
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('이런 질문도 할 수 있어요', style: AppTheme.serif(size: 18)),
          const SizedBox(height: 8),
          Text('질문 단계와 리포트 아래에서 이어서 물어보세요.', style: AppTheme.sans(size: 13)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: comingSoonList
                .map(
                  (t) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.muted, width: 1.2),
                    ),
                    child: Text(
                      t,
                      style: AppTheme.sans(
                        size: 12.5,
                        color: AppColors.primary,
                        weight: FontWeight.w500,
                        height: 1,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

// ─────────────── FAQ ───────────────
class _FaqSection extends StatelessWidget {
  const _FaqSection();
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(eyebrow: 'FAQ', title: '자주 묻는 질문'),
        const SizedBox(height: 16),
        ...AppCopy.faqs.map(
          (f) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _FaqTile(item: f),
          ),
        ),
      ],
    );
  }
}

class _FaqTile extends StatefulWidget {
  final FaqItem item;
  const _FaqTile({required this.item});
  @override
  State<_FaqTile> createState() => _FaqTileState();
}

class _FaqTileState extends State<_FaqTile> {
  bool open = false;
  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 16),
          onExpansionChanged: (v) => setState(() => open = v),
          iconColor: AppColors.gold,
          collapsedIconColor: AppColors.mutedForeground,
          title: Text(
            widget.item.q,
            style: AppTheme.sans(
              size: 14.5,
              weight: FontWeight.w600,
              color: AppColors.primary,
              height: 1.4,
            ),
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: BodyText(
                widget.item.a,
                size: 13.5,
                color: AppColors.mutedForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FooterNotice extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.noticeBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline,
            size: 15,
            color: AppColors.mutedForeground,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BodyText(
              AppCopy.commonNotice,
              size: 12,
              color: AppColors.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }
}
