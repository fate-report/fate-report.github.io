import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../content/copy.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../services/app_state.dart';
import 'input_screen.dart';

/// 홈 (한지 라이트)
/// 브랜드 헤더 → 수묵 히어로 카드 → 고민 카드 가로 스크롤 → 신뢰 포인트 → 이어서 물어볼 주제 → FAQ.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static void _start(BuildContext context, AnalysisCategory category) {
    context.read<AppState>().selectCategory(category);
    Navigator.of(context).push(smoothRoute(InputScreen(category: category)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: CustomScrollView(
                slivers: [
                  const SliverToBoxAdapter(child: _HomeHeader()),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                      child: _HeroCard(
                        onStart: () => _start(context, AnalysisCategory.basic),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 36)),
                  SliverToBoxAdapter(
                    child: _CategoryCarousel(
                      onSelect: (c) => _start(context, c),
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 36, 20, 48),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _TrustSection(),
                          SizedBox(height: 36),
                          _FollowUpTopics(),
                          SizedBox(height: 36),
                          _FaqSection(),
                          SizedBox(height: 28),
                          _FooterNotice(),
                          SizedBox(height: 24),
                          _FooterMark(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────── 브랜드 헤더 ───────────────
class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Fate Report',
                    style: AppTheme.serif(size: 21, letterSpacing: 0.3)),
                const SizedBox(height: 2),
                Text('만세력 사주 · 궁합 리포트',
                    style: AppTheme.sans(
                        size: 12.5,
                        weight: FontWeight.w500,
                        color: AppColors.mutedForeground,
                        height: 1.3)),
              ],
            ),
          ),
          const SealStamp(size: 34),
        ],
      ),
    );
  }
}

// ─────────────── 수묵 히어로 카드 ───────────────
class _HeroCard extends StatelessWidget {
  final VoidCallback onStart;
  const _HeroCard({required this.onStart});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.backgroundAlt,
        borderRadius: radius,
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: AspectRatio(
        aspectRatio: 0.8,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/hero_hanji.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
              errorBuilder: (_, __, ___) =>
                  const ColoredBox(color: AppColors.backgroundAlt),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('만세력 기준 사주 리포트',
                      style: AppTheme.sans(
                          size: 12.5,
                          weight: FontWeight.w700,
                          color: AppColors.gold,
                          letterSpacing: 0.6,
                          height: 1)),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Semantics(
                        label: '사주',
                        child: ExcludeSemantics(
                          child: Text('四柱',
                              style: AppTheme.serif(
                                  size: 72,
                                  color: AppColors.primary,
                                  height: 1,
                                  letterSpacing: 4)),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text('네 기둥, 여덟 글자로\n지금의 나를 읽어요',
                              style: AppTheme.sans(
                                  size: 13,
                                  weight: FontWeight.w500,
                                  color: AppColors.ink70,
                                  height: 1.55)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text('좋은 말만 해주는 운세가 아니라,\n계산된 명식으로 지금 고민에 답해요.',
                      style: AppTheme.serif(
                          size: 17, weight: FontWeight.w600, height: 1.6)),
                  const Spacer(),
                  GradientButton(
                    label: '내 사주 분석 시작하기',
                    icon: Icons.auto_awesome,
                    onPressed: onStart,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────── 고민 카드 가로 스크롤 ───────────────
class _CategoryCarousel extends StatelessWidget {
  final ValueChanged<AnalysisCategory> onSelect;
  const _CategoryCarousel({required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: SectionHeader(
            title: '지금, 이런 게 궁금하신가요?',
            subtitle: '고민을 고르면 그에 맞춘 리포트를 드려요.',
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 240,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
            itemCount: categoryList.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => SizedBox(
              width: 196,
              child: _CategoryCard(
                info: categoryList[i],
                onTap: () => onSelect(categoryList[i].category),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final CategoryInfo info;
  final VoidCallback onTap;
  const _CategoryCard({required this.info, required this.onTap});

  // 고민마다 오행 색 하나씩: 궁합=토(황토), 연애=화(주홍), 반복 패턴=수(청), 기본=목(녹)
  (IconData, Color) get _style {
    switch (info.category) {
      case AnalysisCategory.compatibility:
        return (Icons.people_alt_outlined, AppColors.gold);
      case AnalysisCategory.love:
        return (Icons.favorite_rounded, AppColors.seal);
      case AnalysisCategory.pattern:
        return (Icons.autorenew_rounded, AppColors.elementColors['수']!);
      case AnalysisCategory.basic:
        return (Icons.spa_outlined, AppColors.elementColors['목']!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _style;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 21, color: color),
          ),
          const SizedBox(height: 14),
          Text(info.questionTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.serif(size: 15.5, height: 1.4)),
          const SizedBox(height: 6),
          Text(info.desc,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.sans(
                  size: 12, color: AppColors.mutedForeground, height: 1.5)),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: Text(info.plainName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.sans(
                        size: 11,
                        weight: FontWeight.w700,
                        color: color,
                        height: 1)),
              ),
              const Icon(Icons.arrow_forward_rounded,
                  size: 16, color: AppColors.primary),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────── 신뢰 포인트 ───────────────
class _TrustSection extends StatelessWidget {
  const _TrustSection();

  static const _icons = [
    Icons.calendar_month_outlined,
    Icons.bar_chart_rounded,
    Icons.verified_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final cards = AppCopy.trustCards;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: '믿을 수 있는 이유'),
        const SizedBox(height: 14),
        SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          child: Column(
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: AppColors.line),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.gold.withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(_icons[i % _icons.length],
                            size: 18, color: AppColors.gold),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(cards[i].title,
                                style: AppTheme.sans(
                                    size: 14.5,
                                    weight: FontWeight.w700,
                                    color: AppColors.primary,
                                    height: 1.35)),
                            const SizedBox(height: 4),
                            BodyText(cards[i].desc,
                                size: 13, color: AppColors.mutedForeground),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────── 이어서 물어볼 주제 (안내용 태그 · 누르는 버튼 아님) ───────────────
class _FollowUpTopics extends StatelessWidget {
  const _FollowUpTopics();

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      color: AppColors.backgroundAlt,
      shadow: const [],
      border: Border.all(color: Colors.transparent),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('리포트를 받은 뒤, 이렇게 물어보세요',
              style: AppTheme.serif(size: 16.5)),
          const SizedBox(height: 6),
          Text('결과 화면 아래에서 바로 이어서 물어볼 수 있어요.',
              style:
                  AppTheme.sans(size: 12.5, color: AppColors.mutedForeground)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: comingSoonList
                .map((t) => Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.card.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.chat_bubble_outline_rounded,
                              size: 13, color: AppColors.mutedForeground),
                          const SizedBox(width: 6),
                          Text(t,
                              style: AppTheme.sans(
                                  size: 12.5,
                                  color: AppColors.primary,
                                  weight: FontWeight.w500,
                                  height: 1)),
                        ],
                      ),
                    ))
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
        const SectionHeader(title: '자주 묻는 질문'),
        const SizedBox(height: 14),
        ...AppCopy.faqs.map((f) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _FaqTile(item: f),
            )),
      ],
    );
  }
}

class _FaqTile extends StatelessWidget {
  final FaqItem item;
  const _FaqTile({required this.item});
  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      shadow: const [],
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 16),
          iconColor: AppColors.gold,
          collapsedIconColor: AppColors.mutedForeground,
          title: Text(item.q,
              style: AppTheme.sans(
                  size: 14.5,
                  weight: FontWeight.w600,
                  color: AppColors.primary,
                  height: 1.4)),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: BodyText(item.a,
                  size: 13.5, color: AppColors.mutedForeground),
            ),
          ],
        ),
      ),
    );
  }
}

class _FooterNotice extends StatelessWidget {
  const _FooterNotice();
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.noticeBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.info_outline,
                size: 15, color: AppColors.mutedForeground),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BodyText(AppCopy.homeNotice,
                size: 12, color: AppColors.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _FooterMark extends StatelessWidget {
  const _FooterMark();
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SealStamp(size: 18),
        const SizedBox(width: 8),
        Text('Fate Report',
            style: AppTheme.serif(
                size: 13,
                weight: FontWeight.w600,
                color: AppColors.mutedForeground,
                letterSpacing: 2)),
      ],
    );
  }
}
