import '../manseryeok/saju_explainer.dart';
import '../widgets/question_guide.dart';
import '../widgets/shore.dart';
import '../widgets/fox.dart';
import '../widgets/moon.dart';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../content/copy.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../models/models.dart';
import '../services/ai_service.dart';
import '../compat/compat_engine.dart';
import '../manseryeok/saju_calculator.dart';
import 'capture_helper.dart';

class ResultScreen extends StatefulWidget {
  final AnalysisCategory category;
  final UserProfile user;
  final PartnerProfile? partner;
  final String userQuestion;
  final int initialPillar;
  const ResultScreen({
    this.initialPillar = 2,
    super.key,
    required this.category,
    required this.user,
    this.partner,
    required this.userQuestion,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _loading = true;
  AiException? _error;
  AnalysisResult? _general;
  CompatResult? _compat;
  CompatComputation? _compatComp;
  final GlobalKey _captureKey = GlobalKey();

  // 꼬리 질문(후속 대화) 상태
  final List<ChatTurn> _chatHistory = [];
  final TextEditingController _followUpCtrl = TextEditingController();
  bool _chatLoading = false;

  bool get _isCompat => widget.category == AnalysisCategory.compatibility;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  void dispose() {
    _section.dispose();
    _followUpCtrl.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (widget.partner != null &&
          (widget.partner!.partnerDayPillar?.isNotEmpty ?? false)) {
        final calendarClear =
            widget.user.calendarType != 'unknown' &&
            widget.partner!.partnerCalendarType != 'unknown';
        _compatComp = CompatEngine.compute(
          me: widget.user.toSaju(),
          partner: widget.partner!.toSaju(),
          calendarClear: calendarClear,
        );
      }

      if (_isCompat) {
        final calendarClear =
            widget.user.calendarType != 'unknown' &&
            (widget.partner?.partnerCalendarType ?? 'unknown') != 'unknown';
        final comp =
            _compatComp ??
            CompatEngine.compute(
              me: widget.user.toSaju(),
              partner: widget.partner!.toSaju(),
              calendarClear: calendarClear,
            );
        _compatComp = comp;
        final result = await AiService.generateCompatibility(
          user: widget.user,
          partner: widget.partner!,
          comp: comp,
          userQuestion: widget.userQuestion,
        );
        if (!mounted) return;
        setState(() {
          _compat = result;
          _loading = false;
        });
      } else {
        final result = await AiService.generateAnalysis(
          user: widget.user,
          partner: widget.partner,
          comp: _compatComp,
          category: widget.category,
          userQuestion: widget.userQuestion,
        );
        if (!mounted) return;
        setState(() {
          _general = result;
          _loading = false;
        });
      }
    } on AiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = AiException(AiErrorType.unknown, e.toString());
        _loading = false;
      });
    }
  }

  final _latestReply = GlobalKey();
  void _revealReply() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _latestReply.currentContext;
      if (mounted &&
          target != null &&
          ModalRoute.of(context)?.isCurrent == true) {
        Scrollable.ensureVisible(
          target,
          alignment: 0.18,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _askFollowUp(String rawQuestion) async {
    final q = rawQuestion.trim();
    if (q.isEmpty || _chatLoading) return;
    if (_followUpCtrl.text.trim() == q) _followUpCtrl.clear();

    setState(() {
      _chatHistory.add(ChatTurn(role: 'user', text: q));
      _chatLoading = true;
    });

    try {
      final summaryContext = _isCompat
          ? '[핵심 결론] ${_compat?.finalJudgment ?? ""}\n\n[앞서 전달한 마스터 브리핑 전문]\n${_compat?.briefingBody ?? ""}'
          : '[핵심 결론] ${_general?.keyPoint ?? ""}\n[요약] ${_general?.resultSummary ?? ""}\n\n[앞서 전달한 마스터 브리핑 전문]\n${_general?.briefingBody ?? ""}';
      final reply = await AiService.generateFollowUp(
        user: widget.user,
        partner: widget.partner,
        comp: _compatComp,
        category: widget.category,
        initialBriefingSummary: summaryContext,
        history: _chatHistory.sublist(0, _chatHistory.length - 1),
        followUpQuestion: q,
      );
      if (!mounted) return;
      setState(() {
        _chatHistory.add(reply);
        _chatLoading = false;
      });
      _revealReply();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _chatHistory.add(
          const ChatTurn(
            role: 'assistant',
            text: '답변을 불러오는 중 일시적인 문제가 발생했어요. 다시 한 번 질문해 주세요.',
          ),
        );
        _chatLoading = false;
      });
      _revealReply();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = categoryList
        .firstWhere((c) => c.category == widget.category)
        .plainName;
    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.arrow_back_ios_new,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                        Expanded(
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            style: AppTheme.serif(
                              size: 16,
                              weight: FontWeight.w600,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 44,
                          child: (!_loading && _error == null)
                              ? IconButton(
                                  tooltip: '이미지로 저장',
                                  icon: const Icon(
                                    Icons.ios_share,
                                    size: 20,
                                    color: AppColors.goldInk,
                                  ),
                                  onPressed: _capture,
                                )
                              : null,
                        ),
                      ],
                    ),
                  ),
                  if (!_loading && _error == null && _personal) _readingNav(),
                  Expanded(
                    child: _loading
                        ? const _LoadingView()
                        : _error != null
                        ? _ErrorView(error: _error!, onRetry: _run)
                        : NotificationListener<ScrollNotification>(
                            onNotification: _trackReading,
                            child: _buildResult(),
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

  bool get _personal => widget.category == AnalysisCategory.basic;
  final _anchors = List.generate(4, (_) => GlobalKey());
  final _section = ValueNotifier<int>(0);
  final _navKey = GlobalKey();
  bool _trackReading(ScrollNotification n) {
    if (n.depth != 0 || !_personal || n.metrics.axis != Axis.vertical) {
      return false;
    }
    final nav = _navKey.currentContext?.findRenderObject() as RenderBox?;
    if (nav == null || !nav.hasSize) return false;
    final edge = nav.localToGlobal(Offset(0, nav.size.height)).dy + 42;
    int current = 0;
    for (int i = 1; i < 4; i++) {
      final box = _anchors[i].currentContext?.findRenderObject() as RenderBox?;
      if (box != null &&
          box.hasSize &&
          box.localToGlobal(Offset.zero).dy <= edge) {
        current = i;
      }
    }
    _section.value = n.metrics.extentAfter < 2 ? 3 : current;
    return false;
  }

  Widget _readingNav() => Padding(
    key: _navKey,
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
    child: ValueListenableBuilder<int>(
      valueListenable: _section,
      builder: (ctx, index, _) => Stack(
        alignment: Alignment.bottomCenter,
        children: [
          const Divider(height: 1, color: rim),
          AnimatedAlign(
            duration: Duration(
              milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 180,
            ),
            curve: Curves.easeOut,
            alignment: Alignment(-1 + 2 * index / 3, 0),
            child: FractionallySizedBox(
              widthFactor: .25,
              child: Container(height: 2, color: brass),
            ),
          ),
          Row(
            children: [
              for (int i = 0; i < 4; i++)
                Expanded(
                  child: Semantics(
                    selected: i == index,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(42, 44),
                      ),
                      onPressed: () {
                        _showSection(i);
                      },
                      child: Text(
                        ['첫 답', '시기', '깊이 읽기', '이어 묻기'][i],
                        style: AppTheme.sans(
                          size: 13,
                          weight: index == i
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: index == i ? brass : AppColors.primarySoft,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
  late int _lastPillar = widget.initialPillar;
  bool _expanded = false;
  bool _showElements = false;
  void _toggleChart() => setState(() => _expanded = !_expanded);

  void _showSection(int index) {
    final target = _anchors[index].currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _chartLink() {
    final s = widget.user.toSaju();
    final summary = SajuExplainer.explain(s);
    final pairs = [
      ('년주', s.yearPillar),
      ('월주', s.monthPillar),
      ('일주', s.dayPillar),
      ('시주', s.hourUnknown ? '미상' : s.hourPillar ?? '미상'),
    ];
    final copy = [
      '태어난 해를 뜻해요. 입춘을 기준으로 해가 바뀌어요.',
      '태어난 달을 뜻해요. 절기가 바뀌는 날이 기준이에요.',
      '일주의 첫 글자가 일간이에요. 나를 뜻하는 글자예요.\n${summary.dayMasterBadge}',
      s.hourUnknown
          ? '시주는 비워 두었어요. 나머지 여섯 글자만 셌어요.'
          : '태어난 때를 뜻해요. 하루를 열둘로 나눠 봐요.',
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final (i, p) in pairs.indexed)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i < 3 ? 7 : 0),
                    child: Semantics(
                      button: true,
                      selected: i == _lastPillar,
                      child: InkWell(
                        key: ValueKey('result-pillar-$i'),
                        onTap: () => setState(() => _lastPillar = i),
                        borderRadius: BorderRadius.circular(10),
                        child: AnimatedContainer(
                          duration: _duration,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _lastPillar == i
                                ? AppColors.primary
                                : const Color(0xfffaf6ee),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(32),
                              bottom: Radius.circular(6),
                            ),
                            border: Border.all(
                              color: _lastPillar == i ? brass : rim,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                p.$1,
                                style: AppTheme.sans(
                                  size: 12,
                                  weight: FontWeight.w600,
                                  color: _lastPillar == i
                                      ? AppColors.goldLight
                                      : brass,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                p.$2,
                                style: AppTheme.serif(
                                  size: 16,
                                  color: _lastPillar == i
                                      ? Colors.white
                                      : AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedSize(
            duration: _duration,
            alignment: Alignment.topLeft,
            child: Semantics(
              liveRegion: true,
              child: Text(
                copy[_lastPillar],
                style: AppTheme.sans(
                  size: 14,
                  height: 1.65,
                  color: AppColors.primarySoft,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Divider(height: 1, color: rim),
        ],
      ),
    );
  }

  Duration get _duration => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 210);

  Widget _coverAndChart() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _personalCover(),
      ColoredBox(
        color: const Color(0xfffffcf5),
        child: AnimatedSize(
          alignment: Alignment.topCenter,
          duration: _duration,
          curve: Curves.easeOutCubic,
          child: _expanded
              ? _chartLink()
              : const SizedBox(width: double.infinity),
        ),
      ),
    ],
  );
  Widget _contextLink(int index, String label) => _printMode
      ? const SizedBox(height: 44)
      : TextButton(
          onPressed: () => _showSection(index),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            minimumSize: const Size(0, 44),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppTheme.sans(
                  size: 13,
                  weight: FontWeight.w600,
                  color: brass,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.arrow_forward_rounded, size: 15, color: brass),
            ],
          ),
        );
  Widget _personalCover() {
    final saju = widget.user.toSaju();
    return SizedBox(
      width: double.infinity,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        child: Stack(
          fit: StackFit.passthrough,
          alignment: Alignment.centerLeft,
          children: [
            const Positioned.fill(child: CustomPaint(painter: Shore(3))),
            Positioned(
              right: -4,
              bottom: 10,
              child: ValueListenableBuilder<bool>(
                valueListenable: showFox,
                builder: (ctx, on, _) => on
                    ? ReplayFox(
                        FoxScene(
                          'reading-$_expanded-$_lastPillar',
                          gaze: _lastPillar,
                          action: !_expanded
                              ? FoxAction.answer
                              : FoxAction.pillar,
                          size: 140,
                          night: true,
                          reading: true,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 19, 126, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AiService.useMock || AiService.proxyUrl.isEmpty
                        ? '예시 풀이 · 미리보기'
                        : '내 사주 종합',
                    style: AppTheme.sans(
                      size: 12,
                      weight: FontWeight.w600,
                      color: AppColors.goldLight,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Text(
                    '${saju.dayPillar}일주의 이야기',
                    style: AppTheme.serif(
                      size: 20,
                      letterSpacing: -.8,
                      color: Colors.white,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  if (_printMode)
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          [
                            saju.yearPillar,
                            saju.monthPillar,
                            saju.dayPillar,
                            saju.hourUnknown
                                ? '시간 미상'
                                : saju.hourPillar ?? '시간 미상',
                          ].join(' · '),
                          style: AppTheme.sans(
                            size: 12.5,
                            color: AppColors.goldLight,
                          ),
                        ),
                      ),
                    )
                  else
                    Semantics(
                      expanded: _expanded,
                      button: true,
                      child: TextButton(
                        key: const ValueKey('toggle-result-chart'),
                        onPressed: _toggleChart,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.goldLight,
                          padding: const EdgeInsets.only(right: 8),
                          minimumSize: const Size(0, 44),
                          alignment: Alignment.centerLeft,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                _expanded ? '명식 접기' : '명식 다시 보기',
                                style: AppTheme.sans(
                                  size: 13,
                                  color: AppColors.goldLight,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            AnimatedRotation(
                              turns: _expanded ? .5 : 0,
                              duration: _duration,
                              child: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: AppColors.goldLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResult() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 40),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RepaintBoundary(
              key: _captureKey,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(gradient: AppGradients.page),
                child: Column(
                  children: [
                    if (_personal)
                      KeyedSubtree(key: _anchors[0], child: _coverAndChart())
                    else
                      ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            const NightArt(height: 132),
                            const Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Color(0xdd13253c),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AiService.useMock ||
                                            AiService.proxyUrl.isEmpty
                                        ? '예시 풀이 · 미리보기'
                                        : 'F A T E   R E P O R T',
                                    style: AppTheme.sans(
                                      size: 12,
                                      color: AppColors.goldLight,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _isCompat ? '두 사람의 궁합' : '나의 사주 풀이',
                                    style: AppTheme.serif(
                                      size: 22,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (!_personal) const SizedBox(height: 14),
                    _isCompat ? _compatCards() : _generalCards(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_personal) ...[
              KeyedSubtree(key: _anchors[3], child: _askPage()),
              const SizedBox(height: 18),
            ],
            GradientButton(
              label: '결과 이미지 미리보기 · 저장',
              icon: Icons.download,
              gold: !_personal,
              onPressed: _capture,
            ),
            const SizedBox(height: 24),
            if (!_personal)
              KeyedSubtree(key: _anchors[3], child: _followUpSection())
            else
              TextButton(
                onPressed: () {
                  final top = _anchors[0].currentContext;
                  if (top != null) {
                    Scrollable.ensureVisible(
                      top,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 340),
                    );
                  }
                },
                child: const Text('처음 답으로 돌아가기'),
              ),
          ],
        ),
      ],
    );
  }

  String _stripBoldMarkers(String s) => s
      .replaceAll(RegExp(r'^#{1,6}\s*', multiLine: true), '')
      .replaceAll(RegExp(r'</?u>', caseSensitive: false), '')
      .replaceAll('***', '')
      .replaceAll('**', '')
      .replaceAll('__', '')
      .replaceAll('`', '')
      .trim();

  String _normalizeUnderlineMarkers(String s) => s
      .replaceAllMapped(
        RegExp(r'<u>(.+?)</u>', caseSensitive: false, dotAll: true),
        (m) => '**${m.group(1)}**',
      )
      .replaceAllMapped(
        RegExp(r'__(.+?)__', dotAll: true),
        (m) => '**${m.group(1)}**',
      )
      .replaceAll('***', '**')
      .replaceAll('`', '');

  Widget _staggerCard(int idx, Widget child) => StaggeredReveal(
    index: idx,
    staggerMs: 65,
    durationMs: 340,
    maxDelayMs: 260,
    offsetY: 14,
    child: child,
  );

  Widget _tierBadge(String label, {IconData? icon}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 17, height: 1, color: brass),
        const SizedBox(width: 7),
        Text(
          label,
          style: AppTheme.sans(size: 13, color: brass, weight: FontWeight.w700),
        ),
      ],
    );
  }

  /// 일반·연애·패턴 분석 — 중복 없는 3단 압축 구조
  /// 1단: 질문 & 핵심 직답 결론 / 2단: 내 강점·다가오는 타이밍 스냅샷 / 3단: 밑줄 강조 심층 풀이 + 행동 전략
  Widget _leafChapter(int index, String title, Widget body) {
    return Container(
      padding: const EdgeInsets.fromLTRB(21, 23, 21, 22),
      decoration: BoxDecoration(
        color: const Color(0xfffffdf8),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: rim, width: .7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MoonMark(index, size: 30, color: brass),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: AppTheme.serif(
                    size: 19,
                    height: 1.55,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 35, color: rim),
          body,
        ],
      ),
    );
  }

  Widget _readingPages(
    List<String> paragraphs,
    String title,
    List<String> good,
    List<String> risk,
    List<String> actions,
    String goodTitle,
    String riskTitle,
    String actionTitle,
  ) {
    final s = widget.user.toSaju();
    final entries = [
      (goodTitle, good),
      (riskTitle, risk),
      (actionTitle, actions),
    ];
    return _leafChapter(
      2,
      '${s.dayPillar}일주를 깊이 읽으면',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _stripBoldMarkers(title),
            style: AppTheme.sans(
              size: 13,
              weight: FontWeight.w700,
              color: brass,
            ),
          ),
          const SizedBox(height: 9),
          _elementSummary(),
          for (final (i, para) in paragraphs.indexed) ...[
            if (i > 0 && i % 3 == 0)
              const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: Center(child: MoonMark(3, size: 26)),
              ),
            _renderParagraph(para, isLeadParagraph: false, fontSize: 15.5),
            const SizedBox(height: 17),
          ],
          for (final (i, entry) in entries.indexed)
            if (entry.$2.isNotEmpty) ...[
              const Divider(height: 26, color: rim),
              Row(
                children: [
                  MoonMark(i, size: 27),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      _stripBoldMarkers(entry.$1),
                      style: AppTheme.serif(size: 17, height: 1.45),
                    ),
                  ),
                ],
              ),
              for (final (j, item) in entry.$2.indexed)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${j + 1}'.padLeft(2, '0'),
                        style: AppTheme.serif(
                          size: 14,
                          height: 1.75,
                          color: brass,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: _buildHighlightedRichText(item, fontSize: 14.5),
                      ),
                    ],
                  ),
                ),
            ],
          const Divider(height: 28, color: rim),
          _contextLink(3, '이 풀이에서 이어 묻기'),
        ],
      ),
    );
  }

  Widget _elementSummary() {
    final summary = SajuExplainer.explain(widget.user.toSaju());
    const inks = [
      Color(0xff458358),
      Color(0xffc96147),
      Color(0xffbc8e34),
      Color(0xff85847b),
      Color(0xff396a97),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            summary.dayMasterBadge,
            style: AppTheme.serif(size: 18, height: 1.5),
          ),
          if (_printMode)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  summary.elementCounts.entries
                      .map((e) => '${e.key} ${e.value}')
                      .join('   ·   '),
                  style: AppTheme.sans(size: 13, color: brass),
                ),
              ),
            )
          else
            TextButton(
              key: const ValueKey('toggle-elements'),
              onPressed: () => setState(() => _showElements = !_showElements),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                foregroundColor: brass,
                alignment: Alignment.centerLeft,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      _showElements ? '오행 분포 접기' : '오행 분포 보기',
                      style: AppTheme.sans(size: 13, color: brass),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _showElements ? .5 : 0,
                    duration: _duration,
                    child: const Icon(Icons.expand_more_rounded, size: 18),
                  ),
                ],
              ),
            ),
          AnimatedSize(
            duration: _duration,
            alignment: Alignment.topCenter,
            child: !_showElements
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summary.elementScopeLabel,
                        style: AppTheme.sans(size: 12, color: brass),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          for (final (i, e)
                              in summary.elementCounts.entries.indexed)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${e.key}  ${e.value}',
                                      style: AppTheme.sans(
                                        size: 13,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    LinearProgressIndicator(
                                      value: e.value / summary.totalChars,
                                      backgroundColor: rim,
                                      color: inks[i],
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _askPage() {
    final day = widget.user.toSaju().dayPillar;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        children: [
          GuideNote(
            _chatLoading
                ? '앞서 나눈 이야기와 함께\n답을 정리하고 있어요.'
                : _chatHistory.isNotEmpty
                ? '조금 더 궁금한 부분을\n이어서 적어 주세요.'
                : switch (Topic.of(widget.userQuestion)) {
                    Topic.work => '일에 관한 이야기에서\n더 짚어 볼 부분이 있나요?',
                    Topic.bond => '두 분의 이야기에서\n더 궁금한 게 있나요?',
                    Topic.money => '돈에 관한 이야기에서\n더 짚어 볼 부분이 있나요?',
                    Topic.timing => '마음에 둔 시기를\n조금 더 좁혀 볼까요?',
                    _ => '$day일주 이야기에서\n무엇이 마음에 남았나요?',
                  },
            action: _chatLoading ? FoxAction.listen : FoxAction.reply,
            event: _chatHistory.length,
            title: '이어서 물어보기',
            season: 1,
            listening: _chatLoading,
            reading: !_chatLoading,
          ),
          _followUpSection(),
        ],
      ),
    );
  }

  Widget _generalCards() {
    final r = _general!;
    final tier1 = _generalTier1VerdictCard(r);
    final tier2 = KeyedSubtree(key: _anchors[1], child: _timingSnapshotCard());
    final tier3 = _deepBriefingTier3Card(
      headerTitle: r.briefingTitle.isNotEmpty ? r.briefingTitle : '심층 사주 풀이',
      bodyText: r.briefingBody.isNotEmpty ? r.briefingBody : r.resultSummary,
      goodTitle: r.goodTitle.isNotEmpty ? r.goodTitle : '유리하게 작용하는 강점',
      goodItems: r.goodPoints,
      riskTitle: r.riskTitle.isNotEmpty ? r.riskTitle : '조심해야 할 함정',
      riskItems: r.riskPoints,
      actionTitle: r.actionTitle.isNotEmpty ? r.actionTitle : '지금 바로 해볼 현실 행동',
      actionItems: _personal ? r.actionItems.skip(1).toList() : r.actionItems,
    );
    final footer = _compactFooterCard(r.confidenceStatus, r.warningMessage);

    final cards = <Widget>[
      tier1,
      tier2,
      KeyedSubtree(key: _anchors[2], child: tier3),
      footer,
    ];
    return Column(
      children: [
        for (int i = 0; i < cards.length; i++) ...[
          if (i == 0) cards[i] else _staggerCard(i, cards[i]),
          if (i < cards.length - 1) SizedBox(height: _personal ? 24 : 14),
        ],
      ],
    );
  }

  /// 궁합 분석 — 점수표·결론 중복을 제거한 3단 압축 구조
  /// 1단: 신호등 점수 & 핵심 결론 / 2단: 항목별 점수표 & 타이밍 / 3단: 밑줄 강조 심층 풀이 + 현실 전략
  Widget _compatCards() {
    final r = _compat!;
    if (!r.compatibilityAvailable) {
      final q = widget.userQuestion.trim();
      return Column(
        children: [
          SoftCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (q.isNotEmpty) ...[
                  _tierBadge('나의 질문', icon: Icons.help_outline_rounded),
                  const SizedBox(height: 8),
                  Text(
                    '“$q”',
                    style: AppTheme.serif(
                      size: 16,
                      weight: FontWeight.w700,
                      color: AppColors.primary,
                      height: 1.48,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                _holdCard(r.holdReason ?? '판정 보류'),
                if (r.finalJudgment.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _buildHighlightedRichText(
                    r.finalJudgment.trim(),
                    fontSize: 14.5,
                  ),
                ],
              ],
            ),
          ),
          if (r.briefingBody.isNotEmpty || r.actionItems.isNotEmpty) ...[
            const SizedBox(height: 14),
            _deepBriefingTier3Card(
              headerTitle: '판정 보류 상세 안내',
              bodyText: r.briefingBody,
              goodTitle: '',
              goodItems: const [],
              riskTitle: '',
              riskItems: const [],
              actionTitle: '정보 보완 방법',
              actionItems: r.actionItems,
            ),
          ],
          const SizedBox(height: 14),
          _compactFooterCard(ConfidenceStatus.hold, AppCopy.compatNotice),
        ],
      );
    }

    // 본문 첫머리에 중복 삽입되던 [궁합 정량 요약: ...] 블록은 1·2단 점수 카드와 중복되므로 제거
    final cleanedBody = r.briefingBody
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty && !p.startsWith('[궁합 정량 요약'))
        .join('\n\n');

    final tier1 = _compatTier1VerdictScoreCard(r);
    final tier2 = _detailScoresCard(r);
    final tier3 = _deepBriefingTier3Card(
      headerTitle: r.briefingTitle.isNotEmpty
          ? r.briefingTitle
          : '두 사람 심층 궁합 풀이',
      bodyText: cleanedBody.isNotEmpty ? cleanedBody : r.finalJudgment,
      goodTitle: r.goodTitle.isNotEmpty ? r.goodTitle : '잘 맞는 시너지 포인트',
      goodItems: r.goodParts,
      riskTitle: r.riskTitle.isNotEmpty ? r.riskTitle : '조심할 마찰 포인트',
      riskItems: r.riskParts,
      actionTitle: r.actionTitle.isNotEmpty
          ? r.actionTitle
          : '지금 바로 해볼 현실 대화·행동',
      actionItems: r.actionItems,
    );
    final footer = _compactFooterCard(r.confidenceStatus, AppCopy.compatNotice);

    final cards = <Widget>[
      tier1,
      tier2,
      KeyedSubtree(key: _anchors[2], child: tier3),
      footer,
    ];
    return Column(
      children: [
        for (int i = 0; i < cards.length; i++) ...[
          if (i == 0) cards[i] else _staggerCard(i, cards[i]),
          if (i < cards.length - 1) const SizedBox(height: 14),
        ],
      ],
    );
  }

  /// [1단 · 일반] 질문(있을 경우) + 명확한 한 줄 직답 결론을 한 카드에 통합
  // Two short Korean lines should break at a space, not in the final word.
  Widget _balancedLines(String text, TextStyle style) {
    if (!_personal ||
        text.length > 140 ||
        !text.contains(' ') ||
        text.contains('\n')) {
      return Text(text, style: style);
    }
    return LayoutBuilder(
      builder: (ctx, bounds) {
        var heading = text;
        final words = heading.split(' ');
        final measure = TextPainter(
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(ctx),
        );
        double width(String text) {
          measure.text = TextSpan(text: text, style: style);
          measure.layout();
          return measure.width;
        }

        if (width(heading) > bounds.maxWidth &&
            width(heading) < 2 * bounds.maxWidth) {
          int split = 0;
          double smallest = double.infinity;
          for (int i = 1; i < words.length; i++) {
            final l = width(words.take(i).join(' '));
            final r = width(words.skip(i).join(' '));
            if (l <= bounds.maxWidth &&
                r <= bounds.maxWidth &&
                (l - r).abs() < smallest) {
              smallest = (l - r).abs();
              split = i;
            }
          }
          if (split > 0) {
            heading = [
              words.take(split).join(' '),
              words.skip(split).join(' '),
            ].join('\n');
          }
        }
        measure.dispose();
        return Text(heading, style: style, semanticsLabel: text);
      },
    );
  }

  Widget _generalTier1VerdictCard(AnalysisResult r) {
    final q = widget.userQuestion.trim();
    final hasQ = q.isNotEmpty;
    final cleanTitle = _stripBoldMarkers(r.resultTitle);
    final rawVerdict = r.keyPoint.trim().isNotEmpty
        ? r.keyPoint.trim()
        : r.resultSummary.trim();

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasQ) ...[
          if (!_personal) ...[
            _tierBadge('나의 질문', icon: Icons.chat_outlined),
            const SizedBox(height: 10),
          ],
          if (_personal)
            Container(
              decoration: const BoxDecoration(
                border: Border(
                  left: BorderSide(color: Color(0xffc5a16c), width: 1.5),
                ),
              ),
              padding: const EdgeInsets.only(left: 13),
              child: _balancedLines(
                q,
                AppTheme.sans(
                  size: 14.5,
                  height: 1.64,
                  color: AppColors.primarySoft,
                ),
              ),
            )
          else
            Text(
              '“$q”',
              style: AppTheme.serif(
                size: 16,
                weight: FontWeight.w600,
                color: AppColors.primarySoft,
                height: 1.55,
              ),
            ),
          const SizedBox(height: 2),
        ] else ...[
          if (!_personal) ...[
            _tierBadge('핵심 결론', icon: Icons.auto_awesome_outlined),
            const SizedBox(height: 12),
          ],
        ],
        if (cleanTitle.isNotEmpty && !(AiService.useMock && hasQ))
          _balancedLines(
            cleanTitle,
            AppTheme.serif(
              size: 21,
              weight: FontWeight.w700,
              color: AppColors.primary,
              height: 1.4,
            ),
          ),
        if (rawVerdict.isNotEmpty) ...[
          if (_personal)
            const SizedBox(height: 20)
          else ...[
            const SizedBox(height: 18),
            Row(
              children: [
                const MoonMark(0, size: 24),
                const SizedBox(width: 6),
                Text(
                  hasQ ? '사주로 읽은 답' : '핵심 포인트',
                  style: AppTheme.sans(
                    size: 13,
                    weight: FontWeight.w700,
                    color: brass,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(child: Divider(color: rim)),
              ],
            ),
            const SizedBox(height: 9),
          ],
          _buildHighlightedRichText(
            rawVerdict,
            fontSize: _personal ? 18 : 16,
            isLead: true,
          ),
        ],
        if (_personal && r.actionItems.isNotEmpty) ...[
          const SizedBox(height: 26),
          Row(
            children: [
              const MoonMark(3, size: 24),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  '오늘 해 볼 한 가지',
                  style: AppTheme.sans(
                    size: 14,
                    weight: FontWeight.w700,
                    color: brass,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(child: Divider(color: rim)),
            ],
          ),
          const SizedBox(height: 10),
          _buildHighlightedRichText(r.actionItems.first, fontSize: 15),
        ],
        if (_personal) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: _contextLink(3, '이 답에서 이어 묻기'),
          ),
        ],
      ],
    );
    final inset = _personal
        ? const EdgeInsets.fromLTRB(21, 24, 21, 10)
        : const EdgeInsets.fromLTRB(19, 19, 19, 16);
    if (_personal) return Leaf(padding: inset, child: body);
    return SoftCard(
      padding: inset,
      shadow: const [],
      color: const Color(0xfffffefa),
      child: body,
    );
  }

  /// [2단 · 일반/연애/패턴] 카테고리 및 상대방 유무에 맞춰 내 강점·두 사람 타이밍을 정확히 표시
  Widget _timingSnapshotCard() {
    final isLove = widget.category == AnalysisCategory.love;
    final hasLovePartner =
        isLove &&
        widget.partner != null &&
        _compatComp != null &&
        _compatComp!.compatibilityAvailable;

    final singleSnap = widget.user.toSaju().buildTimingSnapshot(
      romanceOnly: isLove,
    );
    final coupleSnap = hasLovePartner
        ? widget.user.toSaju().buildCoupleTimingSnapshot(
            widget.partner!.toSaju(),
          )
        : null;

    final goodMonths = coupleSnap != null
        ? coupleSnap.goodMonths
        : singleSnap.goodMonths;
    final cautionMonths = coupleSnap != null
        ? coupleSnap.cautionMonths
        : singleSnap.cautionMonths;

    Widget timingPill(String month, String tag, {required bool isGood}) {
      if (_personal) {
        final tint = isGood ? const Color(0xff446c60) : brass;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: rim, width: .6)),
          ),
          child: Row(
            children: [
              Icon(
                isGood ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined,
                color: tint,
                size: 17,
              ),
              const SizedBox(width: 9),
              Expanded(
                flex: 5,
                child: Text(
                  month,
                  style: AppTheme.serif(size: 14, height: 1.4),
                ),
              ),
              Expanded(
                flex: 6,
                child: Text(
                  tag,
                  style: AppTheme.sans(
                    size: 13,
                    weight: FontWeight.w600,
                    color: tint,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        );
      }
      final bg = isGood ? AppColors.goodBg : AppColors.riskBg;
      final border = isGood
          ? AppColors.signalGreen.withValues(alpha: 0.35)
          : AppColors.gold.withValues(alpha: 0.45);
      final dotColor = isGood ? AppColors.signalGreen : AppColors.goldInk;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$month · $tag',
              style: AppTheme.sans(
                size: 12.2,
                weight: FontWeight.w600,
                color: AppColors.primary,
                height: 1.2,
              ),
            ),
          ],
        ),
      );
    }

    final contents = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!_personal)
          Row(
            children: [
              const Icon(
                Icons.compass_calibration_outlined,
                size: 18,
                color: AppColors.goldInk,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasLovePartner
                      ? '두 사람 성향 결 · 관계 타이밍'
                      : isLove
                      ? '내 연애 강점 · 인연 타이밍'
                      : '나의 기질과 다가오는 시기',
                  style: AppTheme.serif(
                    size: 16,
                    weight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: AppColors.muted.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasLovePartner ? '나의 중심 기질  ' : '타고난 강점  ',
                    style: AppTheme.sans(
                      size: 12.2,
                      weight: FontWeight.w700,
                      color: AppColors.goldInk,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      singleSnap.coreWeaponLabel,
                      style: AppTheme.sans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (coupleSnap != null)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '상대 중심 기질  ',
                      style: AppTheme.sans(
                        size: 12.2,
                        weight: FontWeight.w700,
                        color: AppColors.mutedForeground,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        coupleSnap.partnerCoreLabel,
                        style: AppTheme.sans(
                          size: 12.8,
                          weight: FontWeight.w600,
                          color: AppColors.primarySoft,
                        ),
                      ),
                    ),
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '의식해 챙길 점  ',
                      style: AppTheme.sans(
                        size: 12.2,
                        weight: FontWeight.w700,
                        color: AppColors.mutedForeground,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        singleSnap.missingAreaLabel,
                        style: AppTheme.sans(
                          size: 12.8,
                          color: AppColors.primarySoft,
                        ),
                      ),
                    ),
                  ],
                ),
              if (hasLovePartner) ...[
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '두 사람 기본 합  ',
                      style: AppTheme.sans(
                        size: 12.2,
                        weight: FontWeight.w700,
                        color: AppColors.accent,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '궁합 ${_compatComp!.compatibilityScore}점 (${_signalLabel(_compatComp!.signalColor.name).split(' · ').first})',
                        style: AppTheme.sans(
                          size: 12.8,
                          weight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          hasLovePartner
              ? '앞으로 12개월 관계가 가까워지는 달'
              : isLove
              ? '앞으로 12개월 인연 · 호감이 열리는 달'
              : '앞으로 12개월 유리한 달 (합·성사)',
          style: AppTheme.sans(
            size: 12.2,
            weight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 7),
        goodMonths.isEmpty
            ? Text(
                '특정 달에 치우치지 않고 고르게 안정적인 흐름이에요.',
                style: AppTheme.sans(
                  size: 12.5,
                  color: AppColors.mutedForeground,
                ),
              )
            : Wrap(
                spacing: 7,
                runSpacing: 7,
                children: goodMonths
                    .map((m) => timingPill(m.monthLabel, m.tag, isGood: true))
                    .toList(),
              ),
        const SizedBox(height: 12),
        Text(
          isLove ? '감정 기복 · 말투 조심할 달' : '변동 · 조심할 달 (충·이동수)',
          style: AppTheme.sans(
            size: 12.2,
            weight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 7),
        cautionMonths.isEmpty
            ? Text(
                '앞으로 1년간 큰 충돌 없이 비교적 평온한 흐름이에요.',
                style: AppTheme.sans(
                  size: 12.5,
                  color: AppColors.mutedForeground,
                ),
              )
            : Wrap(
                spacing: 7,
                runSpacing: 7,
                children: cautionMonths
                    .map((m) => timingPill(m.monthLabel, m.tag, isGood: false))
                    .toList(),
              ),
      ],
    );
    return _personal
        ? _leafChapter(1, '나의 기질과 다가오는 시기', contents)
        : SoftCard(padding: const EdgeInsets.all(20), child: contents);
  }

  /// AI가 간혹 줄바꿈(\n\n) 없이 긴 벽돌 문단 1개로 응답하더라도
  /// 밑줄(**...**) 구간을 깨지 않고 3문장 단위의 읽기 편한 모바일 문단으로 자동 분리
  List<String> _splitReadableParagraphs(String bodyText) {
    final rawBlocks = bodyText
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    final result = <String>[];
    for (final block in rawBlocks) {
      if (block.length <= (_personal ? 140 : 360) ||
          block.startsWith('[궁합 정량 요약')) {
        result.add(block);
        continue;
      }

      String headingPrefix = '';
      String prose = block;
      final firstNl = block.indexOf('\n');
      if (firstNl > 0) {
        final firstLine = block.substring(0, firstNl).trim();
        final isHeading =
            RegExp(r'^#{1,4}\s+').hasMatch(firstLine) ||
            (firstLine.startsWith('**') &&
                firstLine.endsWith('**') &&
                firstLine.length <= 42);
        if (isHeading) {
          headingPrefix = '$firstLine\n';
          prose = block.substring(firstNl + 1).trim();
        }
      }

      final sentences = <String>[];
      var inBold = false;
      var start = 0;
      for (int i = 0; i < prose.length; i++) {
        if (i + 1 < prose.length && prose[i] == '*' && prose[i + 1] == '*') {
          inBold = !inBold;
          i++;
          continue;
        }
        if (!inBold &&
            (prose[i] == '.' || prose[i] == '!' || prose[i] == '?') &&
            i + 1 < prose.length &&
            (prose[i + 1] == ' ' || prose[i + 1] == '\n')) {
          final seg = prose.substring(start, i + 1).trim();
          if (seg.isNotEmpty) sentences.add(seg);
          start = i + 2;
        }
      }
      if (start < prose.length) {
        final tail = prose.substring(start).trim();
        if (tail.isNotEmpty) sentences.add(tail);
      }

      if (sentences.length <= (_personal ? 2 : 4)) {
        result.add(block);
        continue;
      }

      final chunks = <String>[];
      final count = _personal ? 2 : 3;
      for (int i = 0; i < sentences.length; i += count) {
        final end = (i + count).clamp(0, sentences.length);
        final chunk = sentences.sublist(i, end).join(' ');
        if (chunks.isNotEmpty &&
            end == sentences.length &&
            chunk.length < (_personal ? 28 : 85)) {
          chunks[chunks.length - 1] = '${chunks.last} $chunk';
        } else {
          chunks.add(chunk);
        }
      }
      if (chunks.isNotEmpty && headingPrefix.isNotEmpty) {
        chunks[0] = '$headingPrefix${chunks[0]}';
      }
      result.addAll(chunks);
    }
    return result;
  }

  /// [3단 · 공통] 밑줄 강조된 심층 풀이 + 강점/주의 요약 + 현실 행동 전략을 한 카드에 깔끔하게 통합
  Widget _deepBriefingTier3Card({
    required String headerTitle,
    required String bodyText,
    required String goodTitle,
    required List<String> goodItems,
    required String riskTitle,
    required List<String> riskItems,
    required String actionTitle,
    required List<String> actionItems,
  }) {
    final paragraphs = _splitReadableParagraphs(bodyText);
    if (_personal) {
      return _readingPages(
        paragraphs,
        headerTitle,
        goodItems,
        riskItems,
        actionItems,
        goodTitle,
        riskTitle,
        actionTitle,
      );
    }

    return SoftCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.menu_book_rounded,
                size: 18,
                color: AppColors.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _stripBoldMarkers(headerTitle),
                  style: AppTheme.serif(
                    size: 17,
                    weight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 14),
            child: Divider(height: 1, color: rim),
          ),
          if (paragraphs.isNotEmpty) ...[
            const SizedBox(height: 16),
            ...paragraphs.asMap().entries.map(
              (entry) => Padding(
                padding: EdgeInsets.only(
                  bottom: entry.key < paragraphs.length - 1 ? 21 : 4,
                ),
                child: _renderParagraph(
                  entry.value,
                  isLeadParagraph: entry.key == 0,
                  fontSize: 15.5,
                ),
              ),
            ),
          ],
          if (goodItems.isNotEmpty || riskItems.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Divider(height: 1, color: AppColors.muted),
            ),
            if (goodItems.isNotEmpty)
              _inlinePointGroup(
                title: goodTitle,
                items: goodItems,
                bg: AppColors.goodBg,
                dotColor: AppColors.signalGreen,
                icon: Icons.check_circle_outline_rounded,
              ),
            if (goodItems.isNotEmpty && riskItems.isNotEmpty)
              const SizedBox(height: 10),
            if (riskItems.isNotEmpty)
              _inlinePointGroup(
                title: riskTitle,
                items: riskItems,
                bg: AppColors.riskBg,
                dotColor: AppColors.goldInk,
                icon: Icons.error_outline_rounded,
              ),
          ],
          if (actionItems.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Divider(height: 1, color: AppColors.muted),
            ),
            Row(
              children: [
                const Icon(
                  Icons.task_alt_rounded,
                  size: 17,
                  color: AppColors.accent,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    _stripBoldMarkers(actionTitle),
                    style: AppTheme.serif(
                      size: 15.8,
                      weight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...actionItems.asMap().entries.map(
              (e) => Padding(
                padding: EdgeInsets.only(
                  bottom: e.key < actionItems.length - 1 ? 10 : 0,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      margin: const EdgeInsets.only(top: 1),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        '${e.key + 1}',
                        style: AppTheme.sans(
                          size: 12,
                          weight: FontWeight.w700,
                          color: AppColors.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildHighlightedRichText(e.value, fontSize: 14.3),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _inlinePointGroup({
    required String title,
    required List<String> items,
    required Color bg,
    required Color dotColor,
    required IconData icon,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: dotColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _stripBoldMarkers(title),
                  style: AppTheme.sans(
                    size: 13.2,
                    weight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...items.map(
            (t) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: _buildHighlightedRichText(t, fontSize: 13.8)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 문장 내 **강조 구절** / <u>밑줄 구절</u>을 파싱하여 이해하기 쉬운 골드 밑줄 + 굵은 글씨로 렌더링
  Widget _buildHighlightedRichText(
    String rawLine, {
    double fontSize = 15.0,
    bool isLead = false,
  }) {
    final baseStyle = isLead
        ? AppTheme.serif(
            size: _personal ? fontSize : 15.4,
            weight: FontWeight.w600,
            color: AppColors.primary,
            height: 1.68,
          )
        : AppTheme.sans(
            size: fontSize,
            weight: FontWeight.w400,
            color: AppColors.primary,
            height: 1.72,
          );

    final underlineHighlightStyle =
        (isLead
                ? AppTheme.serif(
                    size: _personal ? fontSize : 15.6,
                    weight: FontWeight.w700,
                    color: AppColors.primary,
                    backgroundColor: _personal
                        ? null
                        : AppColors.gold.withValues(alpha: 0.14),
                    height: 1.68,
                  )
                : AppTheme.sans(
                    size: fontSize,
                    weight: FontWeight.w700,
                    color: AppColors.primary,
                    backgroundColor: _personal
                        ? null
                        : AppColors.gold.withValues(alpha: 0.14),
                    height: 1.72,
                  ))
            .copyWith(
              decoration: TextDecoration.underline,
              decorationColor: AppColors.gold.withValues(alpha: 0.95),
              decorationThickness: _personal ? 1.15 : 2.3,
            );

    final cleaned = _normalizeUnderlineMarkers(rawLine);
    final spans = <TextSpan>[];
    final regex = RegExp(r'\*\*(.+?)\*\*', dotAll: true);
    int lastEnd = 0;
    for (final match in regex.allMatches(cleaned)) {
      if (match.start > lastEnd) {
        spans.add(
          TextSpan(
            text: cleaned.substring(lastEnd, match.start).replaceAll('**', ''),
            style: baseStyle,
          ),
        );
      }
      spans.add(TextSpan(text: match.group(1), style: underlineHighlightStyle));
      lastEnd = match.end;
    }
    if (lastEnd < cleaned.length) {
      spans.add(
        TextSpan(
          text: cleaned.substring(lastEnd).replaceAll('**', ''),
          style: baseStyle,
        ),
      );
    }

    return RichText(
      textScaler: MediaQuery.textScalerOf(context),
      text: TextSpan(children: spans),
    );
  }

  Widget _renderParagraph(
    String para, {
    bool isLeadParagraph = false,
    double fontSize = 14.8,
  }) {
    // [궁합 정량 요약: ...] 블록은 강조 박스로 렌더링
    if (para.startsWith('[궁합 정량 요약')) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.muted.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
        ),
        child: Text(
          _stripBoldMarkers(para),
          style: AppTheme.sans(
            size: 13,
            weight: FontWeight.w600,
            color: AppColors.primary,
            height: 1.55,
          ),
        ),
      );
    }

    // **굵은 소제목** 또는 ### 마크다운 소제목이 포함된 문단 처리
    final lines = para.split('\n');
    final contentColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: lines.map((line) {
        final trimmed = line.trim();
        final isHeadingHash = RegExp(r'^#{1,4}\s+').hasMatch(trimmed);
        final isBoldHeading =
            trimmed.startsWith('**') &&
            trimmed.endsWith('**') &&
            trimmed.length > 4 &&
            trimmed.length <= 42 &&
            !RegExp(r'(?:[.!]|다|요)\*\*$').hasMatch(trimmed) &&
            !trimmed.substring(2, trimmed.length - 2).contains('**');
        if (isHeadingHash || isBoldHeading) {
          final cleanTitle = trimmed
              .replaceFirst(RegExp(r'^#{1,4}\s*'), '')
              .replaceAll('**', '')
              .trim();
          return Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Text(
              cleanTitle,
              style: AppTheme.serif(
                size: 15.8,
                weight: FontWeight.w700,
                color: AppColors.accent,
                height: 1.42,
              ),
            ),
          );
        }
        final cleanLine = trimmed.replaceFirst(RegExp(r'^#{1,4}\s*'), '');
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: _buildHighlightedRichText(
            cleanLine,
            fontSize: fontSize,
            isLead: isLeadParagraph,
          ),
        );
      }).toList(),
    );

    if (isLeadParagraph) {
      return Container(
        padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2),
        decoration: const BoxDecoration(
          border: Border(left: BorderSide(color: AppColors.gold, width: 3.5)),
        ),
        child: contentColumn,
      );
    }
    return contentColumn;
  }

  String _friendlyAuditLabel(ConfidenceStatus s) {
    switch (s) {
      case ConfidenceStatus.ok:
        return '출생시간 포함 정밀 분석 · 신뢰도 높음';
      case ConfidenceStatus.partial:
        return '출생시간 미상 또는 경계 구간 포함 · 참고용 분석';
      case ConfidenceStatus.hold:
        return '핵심 정보 부족 · 판정 보류';
    }
  }

  String _friendlyFollowUpFooter(String raw) {
    final up = raw.toUpperCase();
    if (up.contains('LOW') || up.contains('낮음')) {
      return '참고용 답변 · 정보 보완 권장';
    }
    if (up.contains('MEDIUM') || up.contains('보통')) {
      return '명식 기준 답변 · 참고용';
    }
    return '명식 기준 정밀 답변';
  }

  /// 신뢰도 배지 + 안내 문구를 합친 조용한 하단 요약 푸터 (카드 개수 낭비 방지)
  Widget _compactFooterCard(ConfidenceStatus s, String noticeText) {
    late Color iconColor;
    late IconData icon;
    switch (s) {
      case ConfidenceStatus.ok:
        iconColor = AppColors.signalGreen;
        icon = Icons.verified_outlined;
        break;
      case ConfidenceStatus.partial:
        iconColor = AppColors.goldInk;
        icon = Icons.info_outline;
        break;
      case ConfidenceStatus.hold:
        iconColor = AppColors.signalGray;
        icon = Icons.info_outline;
        break;
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.noticeBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _friendlyAuditLabel(s),
                  style: AppTheme.sans(
                    size: 12.5,
                    weight: FontWeight.w700,
                    color: AppColors.primary,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          if (noticeText.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            BodyText(
              noticeText.trim(),
              size: 11.8,
              color: AppColors.mutedForeground,
            ),
          ],
        ],
      ),
    );
  }

  /// 하단 꼬리 질문(후속 대화) 섹션
  Widget _followUpSection() {
    final nowKst = SajuCalculator.nowKst();
    final curYear = nowKst.year;
    final nextYear = curYear + 1;
    final isYearEnd = nowKst.month >= 11;
    final quickQuestions = switch (widget.category) {
      AnalysisCategory.compatibility => [
        isYearEnd ? '$nextYear년 우리 관계 흐름은?' : '올해와 내년 관계 비교',
        '왜 이 점수가 나왔나요?',
        '다툴 때 화해하는 대화법은?',
      ],
      AnalysisCategory.love => [
        if (widget.partner == null)
          '내 연애에서 반복되는 습관은?'
        else
          '둘의 표현 방식이 어떻게 달라요?',
        '부담 없이 건넬 첫마디는?',
        '상대에게 직접 확인할 점은?',
      ],
      AnalysisCategory.pattern => [
        '반복을 끊는 첫 행동은?',
        '일할 때 놓치기 쉬운 신호는?',
        '내 사주 돈·재물 관리법은?',
      ],
      AnalysisCategory.basic => [
        isYearEnd ? '$nextYear년 흐름과 좋은 달은?' : '올해와 내년의 흐름 비교',
        '내 강점은 언제 부담이 될까요?',
        '명리적 근거를 자세히 알려줘',
      ],
    };
    if (_personal) {
      quickQuestions[1] = switch (Topic.of(widget.userQuestion)) {
        Topic.work => '일에서 내 강점을 어떻게 써 볼까요?',
        Topic.bond => '관계에서 어떤 대화를 먼저 해 볼까요?',
        Topic.money => '내 소비 습관에서 살필 점은 뭘까요?',
        Topic.timing => '시기를 정할 때 어떤 신호를 볼까요?',
        _ => quickQuestions[1],
      };
    }
    quickQuestions.add('결론만 한 줄로 요약해줘');

    final contents = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_personal) ...[
          for (final (i, q) in quickQuestions.indexed)
            InkWell(
              onTap: _chatLoading ? null : () => _askFollowUp(q),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: rim, width: .7)),
                ),
                child: Row(
                  children: [
                    MoonMark(i, size: 21),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        q,
                        style: AppTheme.sans(size: 14, height: 1.5),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: brass,
                    ),
                  ],
                ),
              ),
            ),
        ] else ...[
          Row(
            children: [
              const Icon(Icons.forum_outlined, size: 19, color: AppColors.gold),
              const SizedBox(width: 8),
              Text(
                '이어서 물어보기',
                style: AppTheme.serif(
                  size: 16.5,
                  weight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '확인된 명식을 바탕으로 앞선 설명 반복 없이 궁금한 점만 콕 집어 이어 답해드려요.',
            style: AppTheme.sans(size: 12.5, color: AppColors.mutedForeground),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: quickQuestions.map((q) {
              return InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _askFollowUp(q),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.muted.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    q,
                    style: AppTheme.sans(
                      size: 12,
                      weight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
        if (_chatHistory.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),
          ..._chatHistory.indexed.map((entry) {
            final (index, turn) = entry;
            final isUser = turn.role == 'user';
            return Padding(
              key: !isUser && index == _chatHistory.length - 1
                  ? _latestReply
                  : null,
              padding: const EdgeInsets.only(bottom: 12),
              child: Align(
                alignment: isUser
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 380),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isUser
                        ? const Color(0xfff4e7cd)
                        : AppColors.muted.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      isUser
                          ? Text(
                              turn.text,
                              style: AppTheme.sans(
                                size: 13.8,
                                weight: FontWeight.w600,
                                color: AppColors.primary,
                                height: 1.55,
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: turn.text
                                  .split(RegExp(r'\n\s*\n'))
                                  .map((p) => p.trim())
                                  .where((p) => p.isNotEmpty)
                                  .map(
                                    (p) => Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: _renderParagraph(
                                        p.replaceAll('K07-R3 기준 ', ''),
                                        isLeadParagraph: false,
                                        fontSize: 13.8,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                      if (turn.auditFooter != null &&
                          turn.auditFooter!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          _friendlyFollowUpFooter(turn.auditFooter!),
                          style: AppTheme.sans(
                            size: 11,
                            weight: FontWeight.w600,
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
        if (_chatLoading) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Text(
                '답변을 정리하고 있어요…',
                style: AppTheme.sans(
                  size: 12,
                  color: AppColors.mutedForeground,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _followUpCtrl,
                minLines: 1,
                maxLines: 3,
                textInputAction: TextInputAction.send,
                onSubmitted: _askFollowUp,
                decoration: InputDecoration(
                  hintText: _personal
                      ? '직접 질문을 적어 주세요'
                      : isYearEnd
                      ? '추가 질문을 입력하세요 (예: $nextYear년 이직 운은 어때?)'
                      : '추가 질문을 입력하세요 (예: 올해 이직 운은 어때?)',
                  hintStyle: AppTheme.sans(
                    size: 13,
                    color: AppColors.mutedForeground,
                  ),
                  filled: true,
                  fillColor: AppColors.muted.withValues(alpha: 0.45),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: _chatLoading
                  ? null
                  : () => _askFollowUp(_followUpCtrl.text),
              tooltip: '질문 보내기',
              style: IconButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.goldLight,
              ),
              icon: const Icon(Icons.send_rounded, size: 19),
            ),
          ],
        ),
      ],
    );
    return _personal
        ? Leaf(child: contents)
        : SoftCard(padding: const EdgeInsets.all(20), child: contents);
  }

  /// [1단 · 궁합] 질문(있을 경우) + 신호등 총점 + 한 줄 핵심 결론을 한 카드에 깔끔하게 통합
  Widget _compatTier1VerdictScoreCard(CompatResult r) {
    final q = widget.userQuestion.trim();
    final hasQ = q.isNotEmpty;
    final color = _signalColor(r.signalColor);
    final label = _signalLabel(r.signalColor);
    final desc = _signalDesc(r.signalColor);
    final verdict = r.finalJudgment.trim().replaceAll('K07-R3 기준 ', '');

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(19, 19, 19, 16),
      shadow: const [],
      color: const Color(0xfffffefa),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasQ) ...[
            _tierBadge('나의 질문', icon: Icons.chat_outlined),
            const SizedBox(height: 10),
            Text(
              '“$q”',
              style: AppTheme.serif(
                size: 16,
                weight: FontWeight.w600,
                color: AppColors.primarySoft,
                height: 1.55,
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Divider(height: 1, color: AppColors.muted),
            ),
          ],
          Row(
            children: [
              Container(
                width: 80,
                height: 80,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 2),
                  color: color.withValues(alpha: .08),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${r.compatibilityScore}',
                      style: AppTheme.serif(size: 28, height: 1.15),
                    ),
                    Text(
                      '/ 100',
                      style: AppTheme.sans(
                        size: 11,
                        color: AppColors.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label.split(' · ').first,
                      style: AppTheme.sans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: AppColors.mutedForeground,
                      ),
                    ),
                    if (label.contains(' · '))
                      Text(
                        label.split(' · ').last,
                        style: AppTheme.serif(size: 17, height: 1.6),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Padding(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BodyText(desc, size: 14, color: AppColors.mutedForeground),
                if (r.boundaryShiftNotice != null &&
                    r.boundaryShiftNotice!.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    r.boundaryShiftNotice!,
                    textAlign: TextAlign.center,
                    style: AppTheme.sans(
                      size: 11.5,
                      weight: FontWeight.w600,
                      color: AppColors.accent,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (verdict.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
              decoration: BoxDecoration(
                color: AppColors.muted.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(13),
                border: const Border(
                  left: BorderSide(color: AppColors.gold, width: 3.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasQ ? 'A. 한눈에 보는 직답' : '핵심 궁합 결론',
                    style: AppTheme.sans(
                      size: 11.5,
                      weight: FontWeight.w700,
                      color: AppColors.goldInk,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _buildHighlightedRichText(
                    verdict,
                    fontSize: 14.8,
                    isLead: true,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// [2단 · 궁합] 항목별 정량 궁합 점수(1회만 표시) + 두 사람 배우자궁 합·충 월별 타이밍
  Widget _detailScoresCard(CompatResult r) {
    final coupleSnap = widget.partner != null
        ? widget.user.toSaju().buildCoupleTimingSnapshot(
            widget.partner!.toSaju(),
          )
        : null;
    final goodMonths =
        coupleSnap?.goodMonths ??
        widget.user.toSaju().buildTimingSnapshot(romanceOnly: true).goodMonths;
    final cautionMonths =
        coupleSnap?.cautionMonths ??
        widget.user
            .toSaju()
            .buildTimingSnapshot(romanceOnly: true)
            .cautionMonths;
    return SoftCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.analytics_outlined,
                size: 18,
                color: AppColors.goldInk,
              ),
              const SizedBox(width: 8),
              Text(
                '항목별 궁합 점수 · 타이밍 근거',
                style: AppTheme.serif(
                  size: 16,
                  weight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...r.detailedScores.entries.map((e) {
            final isHour = e.key == '시주 보정';
            final max = r.maxScores[e.key] ?? 1;
            final ratio = isHour
                ? ((e.value + 4) / 8.0).clamp(0.0, 1.0)
                : (e.value / max).clamp(0.0, 1.0);
            final scoreText = isHour
                ? '${e.value > 0 ? '+${e.value}' : e.value} (-4~+4)'
                : '${e.value} / $max';
            final formula = r.itemFormulas[e.key] ?? '';

            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        e.key,
                        style: AppTheme.sans(
                          size: 13.5,
                          weight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      Text(
                        scoreText,
                        style: AppTheme.sans(
                          size: 13,
                          weight: FontWeight.w600,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 7,
                      backgroundColor: AppColors.muted,
                      valueColor: AlwaysStoppedAnimation(
                        ratio >= 0.7
                            ? AppColors.signalGreen
                            : ratio >= 0.45
                            ? AppColors.gold
                            : AppColors.signalRed,
                      ),
                    ),
                  ),
                  if (formula.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      formula,
                      style: AppTheme.sans(
                        size: 11.8,
                        color: AppColors.mutedForeground,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
          if (goodMonths.isNotEmpty || cautionMonths.isNotEmpty) ...[
            const Divider(height: 18, color: AppColors.muted),
            if (goodMonths.isNotEmpty) ...[
              Text(
                '두 사람 마음이 잘 통하는 달: ${goodMonths.map((m) => '${m.monthLabel}(${m.tag})').join(', ')}',
                style: AppTheme.sans(
                  size: 12.2,
                  weight: FontWeight.w600,
                  color: AppColors.signalGreen,
                  height: 1.45,
                ),
              ),
            ],
            if (cautionMonths.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                '감정 · 말투 조심할 달: ${cautionMonths.map((m) => '${m.monthLabel}(${m.tag})').join(', ')}',
                style: AppTheme.sans(
                  size: 12.2,
                  weight: FontWeight.w600,
                  color: AppColors.goldInk,
                  height: 1.45,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _holdCard(String reason) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.signalGray.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.signalGray.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.pause_circle_outline,
            size: 40,
            color: AppColors.signalGray,
          ),
          const SizedBox(height: 12),
          Text(
            '궁합 판정 보류',
            style: AppTheme.serif(
              size: 19,
              weight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 8),
          BodyText(
            reason,
            align: TextAlign.center,
            size: 14,
            color: AppColors.mutedForeground,
          ),
        ],
      ),
    );
  }

  Color _signalColor(String c) {
    switch (c) {
      case 'green':
        return AppColors.signalGreen;
      case 'yellow':
        return AppColors.signalYellow;
      case 'red':
        return AppColors.signalRed;
      default:
        return AppColors.signalGray;
    }
  }

  String _signalLabel(String c) {
    switch (c) {
      case 'green':
        return '초록불 (64~100점) · 안정적 조화';
      case 'yellow':
        return '노란불 (54~63점) · 조율과 관리 필요';
      case 'red':
        return '빨간불 (0~53점) · 세심한 배려 필요';
      default:
        return '판정 보류';
    }
  }

  String _signalDesc(String c) {
    switch (c) {
      case 'green':
        return AppCopy.signalGreenDesc;
      case 'yellow':
        return AppCopy.signalYellowDesc;
      case 'red':
        return AppCopy.signalRedDesc;
      default:
        return AppCopy.signalGrayDesc;
    }
  }

  bool _saving = false;
  bool _printMode = false;
  Future<void> _capture() async {
    if (_saving) {
      return;
    }
    _saving = true;
    try {
      if (_personal) {
        setState(() => _printMode = true);
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) return;
      }
      final boundary =
          _captureKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;
      final logicalH = boundary.size.height;
      final pixelRatio = logicalH > 0
          ? (4096.0 / logicalH).clamp(1.0, 2.5)
          : 2.0;
      final image = await boundary.toImage(pixelRatio: pixelRatio);
      if (_printMode && mounted) setState(() => _printMode = false);
      ByteData? byteData;
      try {
        byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        image.dispose();
      }
      if (byteData == null) return;
      final Uint8List pngBytes = byteData.buffer.asUint8List();
      if (!mounted) {
        return;
      }
      final save = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: parchment,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: FractionallySizedBox(
            heightFactor: .78,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
              child: Column(
                children: [
                  Text('저장할 이미지 확인', style: AppTheme.serif(size: 19)),
                  const SizedBox(height: 6),
                  Text(
                    '이름이나 질문이 담길 수 있어요. 공유 전에 확인해 주세요.',
                    textAlign: TextAlign.center,
                    style: AppTheme.sans(
                      size: 13,
                      color: AppColors.primarySoft,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Image.memory(
                        pngBytes,
                        key: const ValueKey('png-preview'),
                        fit: BoxFit.fitWidth,
                        frameBuilder: (context, child, frame, sync) =>
                            frame != null
                            ? child
                            : const Padding(
                                padding: EdgeInsets.all(20),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: SoftOutlineButton(
                          label: '취소',
                          onPressed: () => Navigator.pop(ctx, false),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: GradientButton(
                          label: '이미지 저장',
                          icon: Icons.download,
                          onPressed: () => Navigator.pop(ctx, true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (save != true || !mounted) {
        return;
      }
      final fileName =
          'fate_report_${DateTime.now().millisecondsSinceEpoch}.png';
      await CaptureHelper.savePng(pngBytes, fileName);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('결과 이미지를 저장했어요.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('이미지 저장에 실패했어요.')));
    } finally {
      if (_printMode && mounted) setState(() => _printMode = false);
      _saving = false;
    }
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 44,
              height: 44,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation(AppColors.gold),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              AppCopy.loadingMessage,
              style: AppTheme.serif(
                size: 17,
                weight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 8),
            BodyText(
              '만세력과 대운·세운을 꼼꼼히 계산하고 있어요...',
              size: 13.5,
              align: TextAlign.center,
              color: AppColors.mutedForeground,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final AiException error;
  final VoidCallback onRetry;
  const _ErrorView({required this.error, required this.onRetry});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SoftCard(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.hourglass_empty,
                size: 40,
                color: AppColors.gold,
              ),
              const SizedBox(height: 16),
              Text(
                '잠시만요',
                style: AppTheme.serif(
                  size: 18,
                  weight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 10),
              BodyText(
                error.userMessage,
                align: TextAlign.center,
                size: 14.5,
                color: AppColors.mutedForeground,
              ),
              const SizedBox(height: 20),
              GradientButton(label: '다시 시도', onPressed: onRetry),
            ],
          ),
        ),
      ),
    );
  }
}
