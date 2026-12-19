import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../content/copy.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../models/models.dart';
import '../services/app_state.dart';
import '../services/input_draft.dart';
import '../manseryeok/ganzhi.dart';
import '../manseryeok/saju_calculator.dart';
import '../manseryeok/saju_explainer.dart';
import '../manseryeok/birth_place.dart';
import '../manseryeok/lunar_converter.dart';
import 'result_screen.dart';

/// 입력 화면: 한 화면에 하나씩 묻는 단계형 입력 → 명식 확인(직접 수정 지원) → 질문
class InputScreen extends StatefulWidget {
  final AnalysisCategory category;
  const InputScreen({super.key, required this.category});

  @override
  State<InputScreen> createState() => _InputScreenState();
}

/// 입력 화면 페이지.
/// 혼자 보는 분석(내 사주·반복 패턴·솔로 연애)은 한 화면에 질문 하나씩,
/// 두 사람을 보는 분석(궁합·상대와 함께 보는 연애)은 사람 단위로 한 화면씩 묻는다.
enum _InputPage {
  lovePartner,
  meIdentity,
  meDate,
  meTime,
  mePlace,
  meAll,
  partnerAll,
  confirm,
  question,
}

/// [_PersonForm]에서 보여줄 입력 묶음.
enum _PersonSection { identity, date, time, place }

const _allPersonSections = {
  _PersonSection.identity,
  _PersonSection.date,
  _PersonSection.time,
  _PersonSection.place,
};

class _InputScreenState extends State<InputScreen> {
  int _pageIndex = 0;
  bool _movingForward = true;
  AppState? _appState;
  late final UserProfile _user;
  late final PartnerProfile _partner;
  final TextEditingController _questionCtrl = TextEditingController();

  /// '연애·속마음(love)' 카테고리에서 상대방 정보 함께 입력 여부 (솔로/상대 생일 미상 지원)
  bool _includePartnerInLove = true;

  bool get _effectiveNeedsPartner {
    if (widget.category == AnalysisCategory.compatibility) return true;
    if (widget.category == AnalysisCategory.love) return _includePartnerInLove;
    return false;
  }

  List<_InputPage> get _pages => [
        if (widget.category == AnalysisCategory.love) _InputPage.lovePartner,
        if (_effectiveNeedsPartner) ...[
          _InputPage.meAll,
          _InputPage.partnerAll,
        ] else ...[
          _InputPage.meIdentity,
          _InputPage.meDate,
          _InputPage.meTime,
          _InputPage.mePlace,
        ],
        _InputPage.confirm,
        _InputPage.question,
      ];

  @override
  void initState() {
    super.initState();
    try {
      _appState = Provider.of<AppState>(context, listen: false);
    } catch (_) {}
    _user = _appState?.user ?? UserProfile();
    _partner = _appState?.partner ?? PartnerProfile();
    // 새로고침으로 앱 상태가 비었으면 탭에 임시 저장된 입력(수동 명식 포함)을 되살린다.
    if (_user.birthDate == null && _user.gender.isEmpty) {
      InputDraft.restoreInto(_user, _partner);
    }
    final extras = InputDraft.readUiExtras();
    if (_appState != null && _appState!.userQuestion.isNotEmpty) {
      _questionCtrl.text = _appState!.userQuestion;
    } else if (extras.userQuestion.isNotEmpty) {
      _questionCtrl.text = extras.userQuestion;
      _appState?.userQuestion = extras.userQuestion;
    }
    if (extras.includePartnerInLove != null) {
      _includePartnerInLove = extras.includePartnerInLove!;
    }
    _questionCtrl.addListener(_onQuestionChanged);
  }

  void _onQuestionChanged() {
    _appState?.userQuestion = _questionCtrl.text;
    InputDraft.save(
      _user,
      _partner,
      userQuestion: _questionCtrl.text,
      includePartnerInLove: _includePartnerInLove,
    );
  }

  // 입력이 바뀔 때마다 탭 임시 저장소에 저장한다.
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    InputDraft.save(
      _user,
      _partner,
      userQuestion: _questionCtrl.text,
      includePartnerInLove: _includePartnerInLove,
    );
  }

  @override
  void dispose() {
    _questionCtrl.removeListener(_onQuestionChanged);
    _questionCtrl.dispose();
    super.dispose();
  }

  static int _maxValidDay(int year, int month, String calendarType) {
    if (calendarType == 'lunar' || calendarType == 'lunar_leap') {
      return LunarConverter.maxDaysInLunarMonth(
        year,
        month,
        isLeapMonth: calendarType == 'lunar_leap',
      );
    }
    return DateTime(year, month + 1, 0).day;
  }

  static DateTime _clampDateForCalendar(DateTime dt, String calendarType) {
    final maxD = _maxValidDay(dt.year, dt.month, calendarType);
    final d = dt.day > maxD ? maxD : dt.day;
    return DateTime(dt.year, dt.month, d);
  }

  /// '09:30', '9:30', '0930', '930', '14시 30분', '14시' 등 다양한 시간 입력 포맷을 안전하게 파싱
  static (int, int)? _parseTime(String? raw) {
    if (raw == null) return null;
    final s = raw.trim();
    if (s.isEmpty) return null;

    int? h;
    int? m;

    if (s.contains(':')) {
      final parts = s.split(':');
      if (parts.length != 2) return null;
      h = int.tryParse(parts[0].trim());
      m = int.tryParse(parts[1].trim());
    } else if (RegExp(r'^\d{3,4}$').hasMatch(s)) {
      if (s.length == 3) {
        h = int.tryParse(s.substring(0, 1));
        m = int.tryParse(s.substring(1, 3));
      } else {
        h = int.tryParse(s.substring(0, 2));
        m = int.tryParse(s.substring(2, 4));
      }
    } else {
      final match = RegExp(r'^(\d{1,2})\s*시(?:\s*(\d{1,2})\s*분?)?$').firstMatch(s);
      if (match != null) {
        h = int.tryParse(match.group(1)!);
        m = match.group(2) != null ? int.tryParse(match.group(2)!) : 0;
      } else {
        final onlyHour = int.tryParse(s);
        if (onlyHour != null) {
          h = onlyHour;
          m = 0;
        }
      }
    }

    if (h == null || m == null) return null;
    if (h < 0 || h > 23 || m < 0 || m > 59) return null;
    return (h, m);
  }

  static bool _hasInvalidTimeInput(String? raw, bool timeUnknown) {
    if (timeUnknown || raw == null || raw.trim().isEmpty) return false;
    return _parseTime(raw) == null;
  }

  /// 기존 1단계 '명식 계산하기'에서 하던 날짜 보정 + 만세력 계산 (명식 확인 직전에 실행)
  void _prepareSaju() {
    // 달력 기준에 맞춰 일자 클램핑 보정
    if (_user.birthDate != null) {
      _user.birthDate =
          _clampDateForCalendar(_user.birthDate!, _user.calendarType);
    }
    if (_partner.partnerBirthDate != null) {
      _partner.partnerBirthDate = _clampDateForCalendar(
        _partner.partnerBirthDate!,
        _partner.partnerCalendarType,
      );
    }

    // 명식 계산 (K04 대운 및 K05/K08 경계 감지 포함)
    if (_user.birthDate != null && !_user.manualOverride) {
      final t = _user.birthTimeUnknown ? null : _parseTime(_user.birthTime);
      if (t != null) {
        _user.birthTime =
            '${t.$1.toString().padLeft(2, '0')}:${t.$2.toString().padLeft(2, '0')}';
      } else {
        _user.birthTimeUnknown = true;
      }
      final r = SajuCalculator.calculate(
        year: _user.birthDate!.year,
        month: _user.birthDate!.month,
        day: _user.birthDate!.day,
        hour: t?.$1,
        minute: t?.$2,
        placeName: _user.birthPlace,
        applyLocalTime: _user.applyLocalTime,
        gender: _user.gender,
        calendarType: _user.calendarType,
      );
      _user.applySaju(r);
    }
    if (_effectiveNeedsPartner &&
        _partner.partnerBirthDate != null &&
        !_partner.partnerManualOverride) {
      final pt = _partner.partnerBirthTimeUnknown
          ? null
          : _parseTime(_partner.partnerBirthTime);
      if (pt != null) {
        _partner.partnerBirthTime =
            '${pt.$1.toString().padLeft(2, '0')}:${pt.$2.toString().padLeft(2, '0')}';
      } else {
        _partner.partnerBirthTimeUnknown = true;
      }
      final r = SajuCalculator.calculate(
        year: _partner.partnerBirthDate!.year,
        month: _partner.partnerBirthDate!.month,
        day: _partner.partnerBirthDate!.day,
        hour: pt?.$1,
        minute: pt?.$2,
        placeName: _partner.partnerBirthPlace,
        applyLocalTime: _partner.partnerApplyLocalTime,
        gender: _partner.partnerGender,
        calendarType: _partner.partnerCalendarType,
      );
      _partner.applySaju(r);
    }
  }

  void _next() {
    final pages = _pages;
    final page = pages[_pageIndex.clamp(0, pages.length - 1)];
    FocusScope.of(context).unfocus();
    if (page == _InputPage.question) {
      Navigator.of(context).push(
        smoothRoute(
          ResultScreen(
            category: widget.category,
            user: _user,
            partner: _effectiveNeedsPartner ? _partner : null,
            userQuestion: _questionCtrl.text.trim(),
          ),
        ),
      );
      return;
    }
    if (pages[_pageIndex + 1] == _InputPage.confirm) _prepareSaju();
    setState(() {
      _movingForward = true;
      _pageIndex++;
    });
  }

  void _back() {
    FocusScope.of(context).unfocus();
    if (_pageIndex > 0) {
      setState(() {
        _movingForward = false;
        _pageIndex--;
      });
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _setIncludePartner(bool v) {
    setState(() {
      _includePartnerInLove = v;
      if (!v &&
          (_questionCtrl.text.contains('그 사람') ||
              _questionCtrl.text.contains('먼저 연락') ||
              _questionCtrl.text.contains('우리 사이'))) {
        _questionCtrl.clear();
      }
    });
  }

  /// 화면에 보이는 입력 묶음만 검사해 '다음'을 막는 이유를 돌려준다.
  String? _missingFor({
    required String who,
    required Set<_PersonSection> sections,
    required String gender,
    required DateTime? date,
    required String? time,
    required bool timeUnknown,
  }) {
    if (sections.contains(_PersonSection.identity) && gender.isEmpty) {
      return '$who 성별을 골라 주세요';
    }
    if (sections.contains(_PersonSection.date) && date == null) {
      return '$who 생년월일을 달력에서 골라 주세요';
    }
    if (sections.contains(_PersonSection.time)) {
      if (_hasInvalidTimeInput(time, timeUnknown)) {
        return '$who 출생시간을 다시 선택해 주세요';
      }
      if (!timeUnknown && _parseTime(time) == null) {
        return '$who 출생시간을 고르거나 모름을 선택해 주세요';
      }
    }
    return null;
  }

  String? _userMissing(Set<_PersonSection> sections) => _missingFor(
        who: '나의',
        sections: sections,
        gender: _user.gender,
        date: _user.birthDate,
        time: _user.birthTime,
        timeUnknown: _user.birthTimeUnknown,
      );

  String? _partnerMissing(Set<_PersonSection> sections) => _missingFor(
        who: '상대의',
        sections: sections,
        gender: _partner.partnerGender,
        date: _partner.partnerBirthDate,
        time: _partner.partnerBirthTime,
        timeUnknown: _partner.partnerBirthTimeUnknown,
      );

  String? _missingReason(_InputPage page) => switch (page) {
        _InputPage.meIdentity => _userMissing(const {_PersonSection.identity}),
        _InputPage.meDate => _userMissing(const {_PersonSection.date}),
        _InputPage.meTime => _userMissing(const {_PersonSection.time}),
        _InputPage.meAll => _userMissing(_allPersonSections),
        _InputPage.partnerAll => _partnerMissing(_allPersonSections),
        _ => null,
      };

  static String _pageLabel(_InputPage page) => switch (page) {
        _InputPage.lovePartner => '함께 볼 사람',
        _InputPage.meIdentity => '기본 정보',
        _InputPage.meDate => '생년월일',
        _InputPage.meTime => '출생시간',
        _InputPage.mePlace => '출생지역',
        _InputPage.meAll => '나의 정보',
        _InputPage.partnerAll => '상대방 정보',
        _InputPage.confirm => '명식 확인',
        _InputPage.question => '질문',
      };

  @override
  Widget build(BuildContext context) {
    final title = categoryList
        .firstWhere((c) => c.category == widget.category)
        .plainName;
    final pages = _pages;
    final index = _pageIndex.clamp(0, pages.length - 1);
    final page = pages[index];
    final missing = _missingReason(page);
    final nextIsConfirm =
        index + 1 < pages.length && pages[index + 1] == _InputPage.confirm;
    final (label, icon) = switch (page) {
      _ when missing != null => (missing, Icons.info_outline),
      _InputPage.question => ('리포트 받기', Icons.auto_awesome),
      _InputPage.confirm => ('맞아요, 다음으로', null),
      _ when nextIsConfirm => ('명식 계산하기', Icons.auto_awesome),
      _ => ('다음', null),
    };
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  _TopBar(title: title, onBack: _back),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: List.generate(pages.length, (i) {
                            return Expanded(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 240),
                                curve: Curves.easeOutCubic,
                                height: 3.5,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 2.5),
                                decoration: BoxDecoration(
                                  color: i <= index
                                      ? AppColors.primary
                                      : AppColors.line,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${index + 1} / ${pages.length} · ${_pageLabel(page)}',
                          style: AppTheme.sans(
                            size: 12,
                            weight: FontWeight.w500,
                            color: AppColors.mutedForeground,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      reverseDuration: const Duration(milliseconds: 180),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      layoutBuilder: (current, previous) => Stack(
                        fit: StackFit.expand,
                        children: [...previous, if (current != null) current],
                      ),
                      transitionBuilder: (child, animation) {
                        final beginX = _movingForward ? 0.04 : -0.04;
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: Offset(beginX, 0),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: SingleChildScrollView(
                        key: ValueKey(page),
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                        child: _buildPage(page),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    child: Opacity(
                      opacity: missing == null ? 1.0 : 0.45,
                      child: GradientButton(
                        label: label,
                        icon: icon,
                        onPressed: missing == null
                            ? _next
                            : () {
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(content: Text('먼저 $missing.')),
                                  );
                              },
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

  Widget _buildPage(_InputPage page) {
    switch (page) {
      case _InputPage.lovePartner:
        return Column(
          children: [
            const _StepHeader(
              icon: Icons.favorite_outline_rounded,
              title: '누구와 함께 볼까요?',
              subtitle: '상대방 정보가 있으면 두 사람의 감정 온도차와\n다가갈 타이밍까지 함께 읽어드려요.',
            ),
            const SizedBox(height: 24),
            _OptionTile(
              selected: _includePartnerInLove,
              icon: Icons.people_alt_outlined,
              title: '상대방과 함께 분석',
              subtitle: '두 사람의 사주로 관계의 흐름을 함께 봐요',
              onTap: () => _setIncludePartner(true),
            ),
            const SizedBox(height: 10),
            _OptionTile(
              selected: !_includePartnerInLove,
              icon: Icons.person_outline_rounded,
              title: '솔로 · 내 연애운만 보기',
              subtitle: '내 연애 성향과 인연이 오는 흐름을 봐요',
              onTap: () => _setIncludePartner(false),
            ),
          ],
        );
      case _InputPage.meIdentity:
        return _stepPage(
          const _StepHeader(
            icon: Icons.person_outline_rounded,
            title: '어떻게 불러드릴까요?',
            subtitle: '이름이나 닉네임과 성별을 알려주세요.\n성별은 대운의 흐름 방향을 정하는 데 쓰여요.',
          ),
          _userForm(const {_PersonSection.identity}, step: true),
        );
      case _InputPage.meDate:
        return _stepPage(
          const _StepHeader(
            icon: Icons.calendar_month_outlined,
            title: '태어난 날짜를 알려주세요',
            subtitle: '양력·음력(평달·윤달) 모두 정확히 변환해 계산해요.',
          ),
          _userForm(const {_PersonSection.date}, step: true),
        );
      case _InputPage.meTime:
        return _stepPage(
          const _StepHeader(
            icon: Icons.access_time_rounded,
            title: '몇 시에 태어나셨나요?',
            subtitle: '출생시간을 알면 시주까지 4주 8글자로 더 정확해져요.',
          ),
          _userForm(const {_PersonSection.time}, step: true),
        );
      case _InputPage.mePlace:
        return _stepPage(
          const _StepHeader(
            icon: Icons.location_on_outlined,
            title: '어디에서 태어나셨나요?',
            subtitle: '출생지역 경도로 진태양시를 보정해요.\n모르면 비워두셔도 괜찮아요.',
          ),
          _userForm(const {_PersonSection.place}, step: true),
        );
      case _InputPage.meAll:
        return _stepPage(
          const _StepHeader(
            icon: Icons.person_outline_rounded,
            title: '나의 정보를 알려주세요',
            subtitle: '생년월일과 출생시간으로 명식을 계산해요.',
          ),
          _userForm(_allPersonSections),
        );
      case _InputPage.partnerAll:
        return _stepPage(
          const _StepHeader(
            icon: Icons.people_alt_outlined,
            title: '상대방 정보를 알려주세요',
            subtitle: '출생시간을 모르면 감점 없이 시주만 빼고 분석해요.',
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RelationSelector(
                value: _partner.relationStatus,
                onChanged: (v) => setState(() => _partner.relationStatus = v),
              ),
              const SizedBox(height: 14),
              _partnerForm(_allPersonSections),
            ],
          ),
        );
      case _InputPage.confirm:
        return _StepConfirm(
          user: _user,
          partner: _effectiveNeedsPartner ? _partner : null,
          onChanged: () => setState(() {}),
        );
      case _InputPage.question:
        return _StepQuestion(
          category: widget.category,
          controller: _questionCtrl,
          hasPartner: _effectiveNeedsPartner,
          relationStatus: _partner.relationStatus,
        );
    }
  }

  Widget _stepPage(Widget header, Widget body) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [header, const SizedBox(height: 24), body],
      );

  Widget _userForm(Set<_PersonSection> sections, {bool step = false}) {
    final user = _user;
    void changed() => setState(() {});
    return _PersonForm(
      label: '',
      sections: sections,
      inlinePickers: step,
      name: user.userName,
      gender: user.gender,
      date: user.birthDate,
      calendar: user.calendarType,
      time: user.birthTime,
      timeUnknown: user.birthTimeUnknown,
      place: user.birthPlace,
      applyLocalTime: user.applyLocalTime,
      onName: (v) {
        user.userName = v;
        changed();
      },
      onGender: (v) {
        user.gender = v;
        user.manualOverride = false;
        changed();
      },
      onDate: (v) {
        user.birthDate = v;
        user.manualOverride = false;
        changed();
      },
      onCalendar: (v) {
        user.calendarType = v;
        if (user.birthDate != null) {
          user.birthDate = _clampDateForCalendar(user.birthDate!, v);
        }
        user.manualOverride = false;
        changed();
      },
      onTime: (v) {
        user.birthTime = v;
        user.manualOverride = false;
        changed();
      },
      onTimeUnknown: (v) {
        user.birthTimeUnknown = v;
        user.manualOverride = false;
        changed();
      },
      onPlace: (v) {
        user.birthPlace = v;
        user.manualOverride = false;
        changed();
      },
      onApplyLocalTime: (v) {
        user.applyLocalTime = v;
        user.manualOverride = false;
        changed();
      },
    );
  }

  Widget _partnerForm(Set<_PersonSection> sections) {
    final partner = _partner;
    void changed() => setState(() {});
    return _PersonForm(
      label: '',
      sections: sections,
      name: partner.partnerName,
      gender: partner.partnerGender,
      date: partner.partnerBirthDate,
      calendar: partner.partnerCalendarType,
      time: partner.partnerBirthTime,
      timeUnknown: partner.partnerBirthTimeUnknown,
      place: partner.partnerBirthPlace,
      applyLocalTime: partner.partnerApplyLocalTime,
      onName: (v) {
        partner.partnerName = v;
        changed();
      },
      onGender: (v) {
        partner.partnerGender = v;
        partner.partnerManualOverride = false;
        changed();
      },
      onDate: (v) {
        partner.partnerBirthDate = v;
        partner.partnerManualOverride = false;
        changed();
      },
      onCalendar: (v) {
        partner.partnerCalendarType = v;
        if (partner.partnerBirthDate != null) {
          partner.partnerBirthDate =
              _clampDateForCalendar(partner.partnerBirthDate!, v);
        }
        partner.partnerManualOverride = false;
        changed();
      },
      onTime: (v) {
        partner.partnerBirthTime = v;
        partner.partnerManualOverride = false;
        changed();
      },
      onTimeUnknown: (v) {
        partner.partnerBirthTimeUnknown = v;
        partner.partnerManualOverride = false;
        changed();
      },
      onPlace: (v) {
        partner.partnerBirthPlace = v;
        partner.partnerManualOverride = false;
        changed();
      },
      onApplyLocalTime: (v) {
        partner.partnerApplyLocalTime = v;
        partner.partnerManualOverride = false;
        changed();
      },
    );
  }
}

/// 단계 화면 상단 머리말 (아이콘 · 질문 · 짧은 안내)
class _StepHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _StepHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.07),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 26, color: AppColors.primary),
          ),
          const SizedBox(height: 16),
          Text(title,
              textAlign: TextAlign.center,
              style: AppTheme.serif(size: 23, height: 1.4)),
          const SizedBox(height: 8),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: AppTheme.sans(
                  size: 13.5, color: AppColors.mutedForeground, height: 1.55)),
        ],
      ),
    );
  }
}

/// 큰 선택 카드 (하나만 고르는 질문용)
class _OptionTile extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _OptionTile({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Semantics(
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.primary.withValues(alpha: 0.05)
                  : AppColors.card,
              borderRadius: radius,
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.line,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(icon,
                    size: 22,
                    color: selected ? AppColors.primary : AppColors.gold),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: AppTheme.sans(
                              size: 15,
                              weight: FontWeight.w700,
                              color: AppColors.primary,
                              height: 1.35)),
                      const SizedBox(height: 3),
                      Text(subtitle,
                          style: AppTheme.sans(
                              size: 12.5,
                              color: AppColors.mutedForeground,
                              height: 1.4)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 22,
                  color: selected ? AppColors.primary : AppColors.line,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


class _TopBar extends StatelessWidget {
  final String title;
  final VoidCallback onBack;
  const _TopBar({required this.title, required this.onBack});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new,
                size: 18, color: AppColors.primary),
            onPressed: onBack,
          ),
          Expanded(
            child: Text(title,
                textAlign: TextAlign.center,
                style: AppTheme.serif(
                    size: 16, weight: FontWeight.w600, letterSpacing: 1)),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }
}

// ── 1단계: 기본정보 ──
class _PersonForm extends StatefulWidget {
  final String label;
  final String name;
  final String gender;
  final DateTime? date;
  final String calendar;
  final String? time;
  final bool timeUnknown;
  final String? place;
  final bool applyLocalTime;
  final ValueChanged<String> onName;
  final ValueChanged<String> onGender;
  final ValueChanged<DateTime?> onDate;
  final ValueChanged<String> onCalendar;
  final ValueChanged<String?> onTime;
  final ValueChanged<bool> onTimeUnknown;
  final ValueChanged<String?> onPlace;
  final ValueChanged<bool> onApplyLocalTime;

  /// 보여줄 입력 묶음 (기본: 전체).
  final Set<_PersonSection> sections;

  /// true면 단계형 화면용으로 달력을 화면 안에 펼치고, 출생시간은 큰 선택 카드로 묻는다.
  final bool inlinePickers;

  const _PersonForm({
    required this.label,
    required this.name,
    required this.gender,
    required this.date,
    required this.calendar,
    required this.time,
    required this.timeUnknown,
    required this.place,
    required this.applyLocalTime,
    required this.onName,
    required this.onGender,
    required this.onDate,
    required this.onCalendar,
    required this.onTime,
    required this.onTimeUnknown,
    required this.onPlace,
    required this.onApplyLocalTime,
    this.sections = _allPersonSections,
    this.inlinePickers = false,
  });

  @override
  State<_PersonForm> createState() => _PersonFormState();
}

class _PersonFormState extends State<_PersonForm> {
  /// 음력 생일이면 양력으로 바꾼 날짜 (표준 자오선 기간 판정용)
  DateTime? get _solarDate => widget.date == null
      ? null
      : SajuCalculator.resolveSolarBirthDate(widget.date!, widget.calendar);

  late final TextEditingController _nameCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.name);
  }

  @override
  void didUpdateWidget(covariant _PersonForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.name != _nameCtrl.text) {
      _nameCtrl.value = TextEditingValue(
        text: widget.name,
        selection: TextSelection.collapsed(offset: widget.name.length),
      );
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  String _formatDateSummary(DateTime d, String calendarType) {
    final isLunar = calendarType == 'lunar' || calendarType == 'lunar_leap';
    final solarDt = SajuCalculator.resolveSolarBirthDate(d, calendarType);
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    final w = weekdays[(solarDt.weekday - 1).clamp(0, 6)];
    if (!isLunar) {
      return '양력 ${d.year}년 ${d.month}월 ${d.day}일 ($w요일)';
    }
    final conv = LunarConverter.toSolar(
      d.year,
      d.month,
      d.day,
      isLeapMonth: calendarType == 'lunar_leap',
    );
    if (conv != null) {
      final sd = conv.solarDate;
      final mTag =
          (calendarType == 'lunar_leap' && conv.isLeapMonthApplied)
              ? '윤${d.month}월'
              : '${d.month}월';
      return '음력 ${d.year}년 $mTag ${d.day}일 → 양력 ${sd.year}년 ${sd.month}월 ${sd.day}일 ($w요일)';
    }
    return '음력 ${d.year}년 ${d.month}월 ${d.day}일';
  }

  Future<void> _showBirthCalendarSheet(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final selected = await showModalBottomSheet<({DateTime date, bool asSolar})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      constraints: const BoxConstraints(maxWidth: 480),
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (_) => _BirthCalendar(
        initial: widget.date ?? DateTime(1995, 5, 15),
        calendar: widget.calendar,
      ),
    );
    if (!mounted || selected == null) return;
    if (selected.asSolar) widget.onCalendar('solar');
    widget.onDate(selected.date);
  }

  String _formatSolarOffset(int minutes) =>
      minutes >= 0 ? '+$minutes분' : '$minutes분';

  Future<void> _showAnimatedTimePicker(BuildContext context) async {
    final parsed = _InputScreenState._parseTime(widget.time);
    final initHour = parsed?.$1 ?? 0;
    final initMin = parsed?.$2 ?? 0;

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '출생시간 선택 닫기',
      barrierColor: Colors.black.withValues(alpha: 0.42),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, anim, secondaryAnim) => _BirthTimePickerDialog(
        initialHour24: initHour,
        initialMinute: initMin,
        hasExistingValue: parsed != null,
        placeName: widget.place,
        birthDate: widget.date,
        calendarType: widget.calendar,
        applyLocalTime: widget.applyLocalTime,
        onClear: () => widget.onTime(null),
        onConfirm: (h24, m) {
          final hh = h24.toString().padLeft(2, '0');
          final mm = m.toString().padLeft(2, '0');
          widget.onTime('$hh:$mm');
        },
      ),
      transitionBuilder: (ctx, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          ),
        );
      },
    );
  }

  String _formatDisplayTime(String? rawTime) {
    final parsed = _InputScreenState._parseTime(rawTime);
    if (parsed == null) return '출생시간을 선택하세요 (오전/오후 · 시 · 분)';
    final h24 = parsed.$1;
    final m = parsed.$2;
    final period = h24 < 12 ? '오전' : '오후';
    final h12 = (h24 % 12 == 0) ? 12 : (h24 % 12);
    final mm = m.toString().padLeft(2, '0');
    final preview = SajuExplainer.describeSijin(
      hour24: h24,
      minute: m,
      placeName: widget.place,
      birthDate: widget.date,
      applyLocalTime: widget.applyLocalTime,
      calendarType: widget.calendar,
    );
    return '$period $h12시 $mm분 · ${preview.sijinLabel}';
  }

  void _showBirthPlacePicker(BuildContext context) {
    String query = '';
    String selectedGroup = '전체';
    final currentSelected = findBirthPlace(widget.place);

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final hasQuery = query.trim().isNotEmpty;
          final filtered = birthPlaces.where((p) {
            final groupMatch =
                hasQuery || selectedGroup == '전체' || p.group == selectedGroup;
            return groupMatch && p.matchesQuery(query);
          }).toList();

          return AlertDialog(
            backgroundColor: AppColors.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            contentPadding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
            actionsPadding: const EdgeInsets.fromLTRB(12, 0, 16, 12),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    '출생지역 선택',
                    style: AppTheme.serif(size: 16, weight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${filtered.length}개 지역',
                  style: AppTheme.sans(
                    size: 12,
                    color: AppColors.mutedForeground,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    decoration: _dec(
                      '시·군·구 검색 (예: 강남구, 분당, 경기도 용인, 마산)',
                      prefixIcon: const Icon(
                        Icons.search,
                        size: 18,
                        color: AppColors.gold,
                      ),
                    ),
                    onChanged: (v) => setDialogState(() {
                      query = v;
                      if (v.trim().isNotEmpty && selectedGroup != '전체') {
                        selectedGroup = '전체';
                      }
                    }),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: birthPlaceGroups.map((g) {
                        final active = g == selectedGroup;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () =>
                                setDialogState(() => selectedGroup = g),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? AppColors.primary
                                    : AppColors.muted,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Text(
                                g,
                                style: AppTheme.sans(
                                  size: 12,
                                  weight: active
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: active
                                      ? Colors.white
                                      : AppColors.mutedForeground,
                                  height: 1,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 300,
                    child: filtered.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '일치하는 시·군·구가 없습니다.\n인근 시·군 이름으로 찾거나, 해외·이북 출생이면 아래에서 보정을 꺼 주세요.',
                                  textAlign: TextAlign.center,
                                  style: AppTheme.sans(
                                    size: 13,
                                    color: AppColors.mutedForeground,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: () {
                                    widget.onPlace(null);
                                    widget.onApplyLocalTime(false);
                                    Navigator.of(ctx).pop();
                                  },
                                  child: const Text('해외·이북 출생 (지역시 보정 끄기)'),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (listCtx, idx) => const Divider(
                              height: 1,
                              color: AppColors.muted,
                            ),
                            itemBuilder: (listCtx, i) {
                              final p = filtered[i];
                              final isSelected =
                                  currentSelected?.name == p.name;
                              final offsetMin = trueSolarOffsetMinutes(
                                p.name,
                                birthDate: _solarDate,
                              ).round();
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  widget.onPlace(p.name);
                                  Navigator.of(ctx).pop();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primary
                                            .withValues(alpha: 0.08)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.muted,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          p.region,
                                          style: AppTheme.sans(
                                            size: 11,
                                            weight: FontWeight.w600,
                                            color: AppColors.mutedForeground,
                                            height: 1.1,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          p.name,
                                          style: AppTheme.sans(
                                            size: 14,
                                            weight: isSelected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '진태양시 ${_formatSolarOffset(offsetMin)}',
                                        style: AppTheme.sans(
                                          size: 11.5,
                                          color: AppColors.mutedForeground,
                                        ),
                                      ),
                                      if (isSelected) ...[
                                        const SizedBox(width: 6),
                                        const Icon(
                                          Icons.check_circle,
                                          size: 16,
                                          color: AppColors.gold,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  widget.onPlace(null);
                  widget.onApplyLocalTime(false);
                  Navigator.of(ctx).pop();
                },
                child: const Text('해외·이북(보정 끄기)'),
              ),
              if (widget.place != null)
                TextButton(
                  onPressed: () {
                    widget.onPlace(null);
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('선택 해제'),
                ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('닫기'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _fieldLabel(String text) => Text(
        text,
        style: AppTheme.sans(
          size: 13,
          weight: FontWeight.w700,
          color: AppColors.primary,
          height: 1.2,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isLunar =
        widget.calendar == 'lunar' || widget.calendar == 'lunar_leap';
    final invalidTime = _InputScreenState._hasInvalidTimeInput(
      widget.time,
      widget.timeUnknown,
    );

    final hasDate = widget.date != null;
    final dateDisplayText = hasDate
        ? '${widget.date!.year} . ${widget.date!.month.toString().padLeft(2, '0')} . ${widget.date!.day.toString().padLeft(2, '0')}'
        : '달력을 열어 생년월일을 선택하세요';
    final dateSummary =
        hasDate ? _formatDateSummary(widget.date!, widget.calendar) : null;

    final sections = widget.sections;
    final step = widget.inlinePickers;
    final dateOnly =
        step && sections.length == 1 && sections.contains(_PersonSection.date);
    final blocks = <Widget>[
      if (sections.contains(_PersonSection.identity))
        _block([
              _fieldLabel('이름 / 닉네임'),
              const SizedBox(height: 8),
              TextField(
                controller: _nameCtrl,
                decoration: _dec('예: 홍길동'),
                onChanged: widget.onName,
              ),
              const SizedBox(height: 16),
              _fieldLabel('성별'),
              const SizedBox(height: 8),
              _Choice(
                options: const {'male': '남성', 'female': '여성'},
                value: widget.gender,
                onChanged: widget.onGender,
              ),
              if (widget.gender.isEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '성별에 따라 10년 운의 흐름 방향이 달라져서 꼭 골라 주세요.',
                  style: AppTheme.sans(
                      size: 12.5, color: AppColors.primarySoft, height: 1.4),
                ),
              ],
        ]),
      if (sections.contains(_PersonSection.date))
        step
            ? _block([
              _fieldLabel('양력 / 음력'),
              const SizedBox(height: 8),
              _Choice(
                options: const {
                  'solar': '양력',
                  'lunar': '음력(평달)',
                  'lunar_leap': '음력(윤달)',
                },
                value: widget.calendar,
                onChanged: widget.onCalendar,
              ),
              if (isLunar) ...[
                const SizedBox(height: 8),
                Text(
                  '※ 한국천문연구원 표준 만세력 기준으로 음력(평달·윤달)을 양력으로 정밀 변환합니다.',
                  style: AppTheme.sans(
                    size: 11.5,
                    color: AppColors.mutedForeground,
                    height: 1.4,
                  ),
                ),
              ],
              if (widget.calendar == 'lunar_leap' &&
                  widget.date != null &&
                  LunarConverter.leapMonthOfYear(widget.date!.year) !=
                      widget.date!.month) ...[
                const SizedBox(height: 6),
                Builder(
                  builder: (context) {
                    final leapM =
                        LunarConverter.leapMonthOfYear(widget.date!.year);
                    return Text(
                      '※ ${widget.date!.year}년은 윤${widget.date!.month}월이 없어요(${leapM != null ? "윤$leapM월만 존재" : "윤달 없는 해"}). 이대로 진행하면 평달 기준으로 변환됩니다.',
                      style: AppTheme.sans(
                        size: 11.5,
                        weight: FontWeight.w600,
                        color: Colors.redAccent,
                        height: 1.4,
                      ),
                    );
                  },
                ),
              ],
                const SizedBox(height: 14),
                _inlineCalendar(),
                if (dateSummary != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '✓ $dateSummary',
                    style: AppTheme.sans(
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: AppColors.goldInk,
                      height: 1.4,
                    ),
                  ),
                ],
              ])
            : _block([
              _fieldLabel('양력 / 음력'),
              const SizedBox(height: 8),
              _Choice(
                options: const {
                  'solar': '양력',
                  'lunar': '음력(평달)',
                  'lunar_leap': '음력(윤달)',
                },
                value: widget.calendar,
                onChanged: widget.onCalendar,
              ),
              if (isLunar) ...[
                const SizedBox(height: 8),
                Text(
                  '※ 한국천문연구원 표준 만세력 기준으로 음력(평달·윤달)을 양력으로 정밀 변환합니다.',
                  style: AppTheme.sans(
                    size: 11.5,
                    color: AppColors.mutedForeground,
                    height: 1.4,
                  ),
                ),
              ],
              if (widget.calendar == 'lunar_leap' &&
                  widget.date != null &&
                  LunarConverter.leapMonthOfYear(widget.date!.year) !=
                      widget.date!.month) ...[
                const SizedBox(height: 6),
                Builder(
                  builder: (context) {
                    final leapM =
                        LunarConverter.leapMonthOfYear(widget.date!.year);
                    return Text(
                      '※ ${widget.date!.year}년은 윤${widget.date!.month}월이 없어요(${leapM != null ? "윤$leapM월만 존재" : "윤달 없는 해"}). 이대로 진행하면 평달 기준으로 변환됩니다.',
                      style: AppTheme.sans(
                        size: 11.5,
                        weight: FontWeight.w600,
                        color: Colors.redAccent,
                        height: 1.4,
                      ),
                    );
                  },
                ),
              ],
                const SizedBox(height: 16),
              _fieldLabel('생년월일'),
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _showBirthCalendarSheet(context),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.muted,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: hasDate
                          ? AppColors.gold.withValues(alpha: 0.6)
                          : Colors.transparent,
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        hasDate
                            ? Icons.event_available_rounded
                            : Icons.calendar_month_rounded,
                        size: 20,
                        color: hasDate ? AppColors.signalGreen : AppColors.goldInk,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          dateDisplayText,
                          style: AppTheme.sans(
                            size: hasDate ? 15.5 : 14,
                            weight: hasDate ? FontWeight.w700 : FontWeight.w500,
                            color: hasDate
                                ? AppColors.primary
                                : AppColors.mutedForeground,
                            letterSpacing: hasDate ? 0.5 : 0,
                            height: 1.25,
                          ),
                        ),
                      ),
                      Container(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.card.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: AppColors.gold.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          hasDate ? '변경' : '달력',
                          style: AppTheme.sans(
                            size: 11.5,
                            weight: FontWeight.w700,
                            color: AppColors.goldInk,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (dateSummary != null) ...[
                const SizedBox(height: 6),
                Text(
                  '✓ $dateSummary',
                  style: AppTheme.sans(
                    size: 12.5,
                    weight: FontWeight.w600,
                    color: AppColors.goldInk,
                    height: 1.4,
                  ),
                ),
              ] else ...[
                const SizedBox(height: 6),
                Text(
                  '칸을 누르면 달력이 열려 연도 · 월 · 일을 톡톡 눌러 고를 수 있어요.',
                  style: AppTheme.sans(
                    size: 12,
                    color: AppColors.mutedForeground,
                    height: 1.4,
                  ),
                ),
              ],
              ]),
      if (sections.contains(_PersonSection.time))
        step
            ? _timeChoiceBlock(invalidTime)
            : _block([
              _fieldLabel('출생시간'),
              const SizedBox(height: 8),
              Opacity(
                opacity: widget.timeUnknown ? 0.45 : 1,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: widget.timeUnknown
                      ? null
                      : () => _showAnimatedTimePicker(context),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                    decoration: BoxDecoration(
                      color: AppColors.muted,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.access_time_outlined,
                          size: 18,
                          color: AppColors.gold,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            layoutBuilder: (currentChild, previousChildren) =>
                                Stack(
                              alignment: Alignment.centerLeft,
                              children: [
                                ...previousChildren,
                                if (currentChild != null) currentChild,
                              ],
                            ),
                            child: Text(
                              widget.timeUnknown
                                  ? '출생시간 모름 (3주 6글자 기준 분석)'
                                  : _formatDisplayTime(widget.time),
                              key: ValueKey(
                                '${widget.timeUnknown}_${widget.time}_${widget.place}_${widget.applyLocalTime}',
                              ),
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.sans(
                                size: 14,
                                color: (!widget.timeUnknown &&
                                        _InputScreenState._parseTime(widget.time) !=
                                            null)
                                    ? AppColors.primary
                                    : AppColors.mutedForeground,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: AppColors.mutedForeground,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (invalidTime) ...[
                const SizedBox(height: 6),
                Text(
                  '※ 출생시간을 다시 선택하거나 [출생시간 모름]을 체크해 주세요.',
                  style: AppTheme.sans(
                    size: 11.5,
                    weight: FontWeight.w600,
                    color: Colors.redAccent,
                  ),
                ),
              ] else if (!widget.timeUnknown &&
                  _InputScreenState._parseTime(widget.time) == null) ...[
                const SizedBox(height: 6),
                Text(
                  '출생시간을 고르거나, 모르시면 아래 [출생시간 모름]을 체크해 주세요.',
                  style: AppTheme.sans(
                    size: 12.5,
                    color: AppColors.primarySoft,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => widget.onTimeUnknown(!widget.timeUnknown),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                  children: [
                    Checkbox(
                      value: widget.timeUnknown,
                      activeColor: AppColors.gold,
                      side: const BorderSide(
                          color: AppColors.mutedForeground, width: 1.3),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4)),
                      visualDensity: VisualDensity.compact,
                      onChanged: (v) => widget.onTimeUnknown(v ?? false),
                    ),
                    Expanded(
                      child: Text('출생시간 모름 (3주 6글자 기준 분석)',
                          style: AppTheme.sans(
                              size: 13,
                              color: AppColors.mutedForeground,
                              height: 1.3)),
                    ),
                  ],
                ),
                ),
              ),
              ]),
      if (sections.contains(_PersonSection.place))
        _block([
              _fieldLabel('출생지역'),
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final selectedPlace = findBirthPlace(widget.place);
                  final rawPlace = widget.place?.trim() ?? '';
                  String placeLabel = !widget.applyLocalTime && rawPlace.isEmpty
                      ? '지역시 보정 꺼짐 (해외·이북 또는 표준시 기준)'
                      : '출생지역 선택 (전국 161개 시·군 검색)';
                  if (selectedPlace != null) {
                    final displayTitle = (selectedPlace.region ==
                                selectedPlace.name ||
                            selectedPlace.name
                                .startsWith('${selectedPlace.region} '))
                        ? selectedPlace.name
                        : '${selectedPlace.region} · ${selectedPlace.name}';
                    final offsetMin = trueSolarOffsetMinutes(
                      selectedPlace.name,
                      birthDate: _solarDate,
                    ).round();
                    placeLabel =
                        '$displayTitle (진태양시 ${_formatSolarOffset(offsetMin)})';
                  } else if (rawPlace.isNotEmpty) {
                    placeLabel = rawPlace;
                  }
                  final hasPlace = rawPlace.isNotEmpty;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _showBirthPlacePicker(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 15,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.muted,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 18,
                            color: AppColors.gold,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              placeLabel,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.sans(
                                size: 14,
                                color: hasPlace
                                    ? AppColors.primary
                                    : AppColors.mutedForeground,
                                height: 1.2,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: AppColors.mutedForeground,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              if (findBirthPlace(widget.place) == null && widget.applyLocalTime) ...[
                const SizedBox(height: 6),
                Text(
                  '고르지 않으면 서울 기준으로 태어난 시간을 보정해요.',
                  style: AppTheme.sans(
                      size: 12.5, color: AppColors.primarySoft, height: 1.4),
                ),
              ],
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => widget.onApplyLocalTime(!widget.applyLocalTime),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                  children: [
                    Checkbox(
                      value: widget.applyLocalTime,
                      activeColor: AppColors.gold,
                      side: const BorderSide(
                          color: AppColors.mutedForeground, width: 1.3),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4)),
                      visualDensity: VisualDensity.compact,
                      onChanged: (v) => widget.onApplyLocalTime(v ?? true),
                    ),
                    Expanded(
                      child: Text('지역시(진태양시) 보정 적용',
                          style: AppTheme.sans(
                              size: 13,
                              color: AppColors.mutedForeground,
                              height: 1.3)),
                    ),
                  ],
                ),
                ),
              ),
        ]),
    ];

    return SoftCard(
      padding: EdgeInsets.all(dateOnly ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.label.isNotEmpty) ...[
            Text(widget.label,
                style: AppTheme.serif(size: 16, weight: FontWeight.w700)),
            const SizedBox(height: 14),
          ],
          for (int i = 0; i < blocks.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            blocks[i],
          ],
        ],
      ),
    );
  }

  Widget _block(List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );

  /// 단계형 화면: 바텀시트 대신 화면 안에 바로 펼쳐지는 만세력 달력.
  /// 양력/음력을 바꾸면 그 기준으로 달력을 새로 그린다.
  Widget _inlineCalendar() => _BirthCalendar(
        key: ValueKey('inline-calendar-${widget.calendar}'),
        initial: widget.date ?? DateTime(1995, 5, 15),
        calendar: widget.calendar,
        inline: true,
        hasValue: widget.date != null,
        onSelected: (selected) {
          if (selected.asSolar) widget.onCalendar('solar');
          widget.onDate(selected.date);
        },
      );

  /// 단계형 화면: 출생시간을 "알아요(휠로 선택) / 몰라요" 큰 카드로 묻는다.
  Widget _timeChoiceBlock(bool invalidTime) {
    final hasTime = _InputScreenState._parseTime(widget.time) != null;
    final known = !widget.timeUnknown && hasTime;
    return _block([
      _OptionTile(
        selected: known,
        icon: Icons.access_time_outlined,
        title: known ? _formatDisplayTime(widget.time) : '출생시간을 알아요',
        subtitle: known ? '눌러서 다시 고를 수 있어요' : '오전/오후 · 시 · 분을 휠로 골라요',
        onTap: () {
          if (widget.timeUnknown) widget.onTimeUnknown(false);
          _showAnimatedTimePicker(context);
        },
      ),
      const SizedBox(height: 10),
      _OptionTile(
        selected: widget.timeUnknown,
        icon: Icons.help_outline_rounded,
        title: '출생시간을 몰라요',
        subtitle: '시주 없이 3주 6글자로 분석해요',
        onTap: () => widget.onTimeUnknown(true),
      ),
      if (invalidTime) ...[
        const SizedBox(height: 8),
        Text(
          '※ 출생시간을 다시 선택하거나 [출생시간을 몰라요]를 골라 주세요.',
          style: AppTheme.sans(
            size: 11.5,
            weight: FontWeight.w600,
            color: Colors.redAccent,
          ),
        ),
      ],
    ]);
  }

  InputDecoration _dec(String hint, {Widget? prefixIcon}) => InputDecoration(
        hintText: hint,
        hintStyle:
            AppTheme.sans(size: 13.5, color: AppColors.mutedForeground),
        prefixIcon: prefixIcon,
        filled: true,
        fillColor: AppColors.muted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      );
}

class _Choice extends StatelessWidget {
  final Map<String, String> options;
  final String value;
  final ValueChanged<String> onChanged;
  const _Choice(
      {required this.options, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.entries.map((e) {
        final active = e.key == value;
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onChanged(e.key),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            decoration: BoxDecoration(
              color: active ? AppColors.primary : AppColors.muted,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              e.value,
              style: AppTheme.sans(
                size: 13.5,
                weight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? Colors.white : AppColors.mutedForeground,
                height: 1,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _RelationSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const _RelationSelector({required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    const options = ['썸·호감', '연애 중', '권태기', '이별 후', '재회 고민', '부부·결혼 준비'];
    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('관계 상태',
              style: AppTheme.serif(size: 15, weight: FontWeight.w700)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((o) {
              final active = o == value;
              return InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => onChanged(o),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.accent.withValues(alpha: 0.12)
                        : AppColors.muted.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: active ? AppColors.accent : Colors.transparent,
                    ),
                  ),
                  child: Text(o,
                      style: AppTheme.sans(
                          size: 13,
                          weight: FontWeight.w600,
                          color: active
                              ? AppColors.accent
                              : AppColors.mutedForeground,
                          height: 1)),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

// ── 2단계: 명식 확인 (K04 Session Lock + K08 경계 안내 + 수동 명식 수정 우회로) ──
class _StepConfirm extends StatelessWidget {
  final UserProfile user;
  final PartnerProfile? partner;
  final VoidCallback onChanged;
  const _StepConfirm({
    required this.user,
    required this.partner,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final mySaju = user.toSaju();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _StepHeader(
          icon: Icons.grid_view_rounded,
          title: '명식을 확인해 주세요',
          subtitle: '만세력으로 계산한 사주 여덟 글자예요.\n알고 계신 명식과 다르면 [수정]으로 고칠 수 있어요.',
        ),
        const SizedBox(height: 24),
        _PillarConfirmCard(
          title: user.userName.isEmpty ? '나의 명식' : '${user.userName}님의 명식',
          personName: user.userName,
          saju: mySaju,
          isManualOverride: user.manualOverride,
          onResetAuto: user.birthDate == null
              ? null
              : () {
                  final t = user.birthTimeUnknown
                      ? null
                      : _InputScreenState._parseTime(user.birthTime);
                  final r = SajuCalculator.calculate(
                    year: user.birthDate!.year,
                    month: user.birthDate!.month,
                    day: user.birthDate!.day,
                    hour: t?.$1,
                    minute: t?.$2,
                    placeName: user.birthPlace,
                    applyLocalTime: user.applyLocalTime,
                    gender: user.gender,
                    calendarType: user.calendarType,
                  );
                  user.applySaju(r, isManual: false);
                  onChanged();
                },
          onEdit: () => _showEditDialog(
            context: context,
            label: '나의 명식 직접 수정',
            initialY: user.yearPillar ?? '',
            initialM: user.monthPillar ?? '',
            initialD: user.dayPillar ?? '',
            initialH: user.hourPillar ?? '',
            hourUnknown: user.birthTimeUnknown,
            onSave: (y, m, d, h) {
              final t = user.birthTimeUnknown
                  ? null
                  : _InputScreenState._parseTime(user.birthTime);
              final recalc = SajuCalculator.recalculateWithManualPillars(
                yearPillar: y,
                monthPillar: m,
                dayPillar: d,
                hourPillar: h.isEmpty ? null : h,
                gender: user.gender,
                birthDate: user.birthDate,
                birthHour: t?.$1,
                birthMinute: t?.$2,
                calendarType: user.calendarType,
              );
              user.applySaju(recalc, isManual: true);
              user.birthTimeUnknown = h.isEmpty;
              onChanged();
            },
          ),
        ),
        if (partner != null) ...[
          const SizedBox(height: 14),
          _PillarConfirmCard(
            title: partner!.partnerName.isEmpty
                ? '상대방의 명식'
                : '${partner!.partnerName}님의 명식',
            personName: partner!.partnerName,
            saju: partner!.toSaju(),
            isSelf: false,
            isManualOverride: partner!.partnerManualOverride,
            onResetAuto: partner!.partnerBirthDate == null
                ? null
                : () {
                    final pt = partner!.partnerBirthTimeUnknown
                        ? null
                        : _InputScreenState._parseTime(
                            partner!.partnerBirthTime,
                          );
                    final r = SajuCalculator.calculate(
                      year: partner!.partnerBirthDate!.year,
                      month: partner!.partnerBirthDate!.month,
                      day: partner!.partnerBirthDate!.day,
                      hour: pt?.$1,
                      minute: pt?.$2,
                      placeName: partner!.partnerBirthPlace,
                      applyLocalTime: partner!.partnerApplyLocalTime,
                      gender: partner!.partnerGender,
                      calendarType: partner!.partnerCalendarType,
                    );
                    partner!.applySaju(r, isManual: false);
                    onChanged();
                  },
            onEdit: () => _showEditDialog(
              context: context,
              label: '상대방 명식 직접 수정',
              initialY: partner!.partnerYearPillar ?? '',
              initialM: partner!.partnerMonthPillar ?? '',
              initialD: partner!.partnerDayPillar ?? '',
              initialH: partner!.partnerHourPillar ?? '',
              hourUnknown: partner!.partnerBirthTimeUnknown,
              onSave: (y, m, d, h) {
                final pt = partner!.partnerBirthTimeUnknown
                    ? null
                    : _InputScreenState._parseTime(partner!.partnerBirthTime);
                final recalc = SajuCalculator.recalculateWithManualPillars(
                  yearPillar: y,
                  monthPillar: m,
                  dayPillar: d,
                  hourPillar: h.isEmpty ? null : h,
                  gender: partner!.partnerGender,
                  birthDate: partner!.partnerBirthDate,
                  birthHour: pt?.$1,
                  birthMinute: pt?.$2,
                  calendarType: partner!.partnerCalendarType,
                );
                partner!.applySaju(recalc, isManual: true);
                partner!.partnerBirthTimeUnknown = h.isEmpty;
                onChanged();
              },
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _showEditDialog({
    required BuildContext context,
    required String label,
    required String initialY,
    required String initialM,
    required String initialD,
    required String initialH,
    required bool hourUnknown,
    required void Function(String y, String m, String d, String h) onSave,
  }) async {
    final yCtrl = TextEditingController(text: initialY);
    final mCtrl = TextEditingController(text: initialM);
    final dCtrl = TextEditingController(text: initialD);
    final hCtrl = TextEditingController(text: hourUnknown ? '' : initialH);
    String? errorMsg;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(label,
              style: AppTheme.serif(size: 16, weight: FontWeight.w700)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '60갑자에 존재하는 한글 2글자 간지(예: 갑자, 병인, 무오)로 입력하세요.\n시간 미상이면 시주를 비워두세요.',
                  style: AppTheme.sans(
                      size: 12, color: AppColors.mutedForeground),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: yCtrl,
                  decoration: const InputDecoration(labelText: '년주 (예: 경진)'),
                ),
                TextField(
                  controller: mCtrl,
                  decoration: const InputDecoration(labelText: '월주 (예: 무인)'),
                ),
                TextField(
                  controller: dCtrl,
                  decoration: const InputDecoration(labelText: '일주 (예: 갑오)'),
                ),
                TextField(
                  controller: hCtrl,
                  decoration:
                      const InputDecoration(labelText: '시주 (선택, 비우면 시간 미상)'),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    style: AppTheme.sans(
                        size: 12,
                        weight: FontWeight.w600,
                        color: Colors.redAccent),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('취소'),
            ),
            ElevatedButton(
              onPressed: () {
                final y = yCtrl.text.trim();
                final m = mCtrl.text.trim();
                final d = dCtrl.text.trim();
                final h = hCtrl.text.trim();
                if (!isValidGanzhiPillar(y)) {
                  setDialogState(
                      () => errorMsg = '년주("$y")가 유효한 60갑자 한글 2글자가 아닙니다.');
                  return;
                }
                if (!isValidGanzhiPillar(m)) {
                  setDialogState(
                      () => errorMsg = '월주("$m")가 유효한 60갑자 한글 2글자가 아닙니다.');
                  return;
                }
                if (!isValidGanzhiPillar(d)) {
                  setDialogState(
                      () => errorMsg = '일주("$d")가 유효한 60갑자 한글 2글자가 아닙니다.');
                  return;
                }
                if (h.isNotEmpty && !isValidGanzhiPillar(h)) {
                  setDialogState(() => errorMsg =
                      '시주("$h")가 유효한 60갑자 한글 2글자가 아닙니다. (모르면 비워두세요)');
                  return;
                }
                onSave(y, m, d, h);
                Navigator.of(ctx).pop();
              },
              child: const Text('수정 내용 저장'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 3단계: 질문 ──
class _StepQuestion extends StatelessWidget {
  final AnalysisCategory category;
  final TextEditingController controller;
  final bool hasPartner;
  final String relationStatus;
  const _StepQuestion({
    required this.category,
    required this.controller,
    this.hasPartner = false,
    this.relationStatus = '연애 중',
  });

  @override
  Widget build(BuildContext context) {
    final examples = _examples(category);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _StepHeader(
          icon: Icons.chat_bubble_outline_rounded,
          title: '무엇이 가장 궁금하신가요?',
          subtitle: '구체적으로 적을수록 꼭 맞춘 답을 드려요.\n비워두셔도 괜찮아요.',
        ),
        const SizedBox(height: 24),
        SoftCard(
          padding: const EdgeInsets.all(14),
          child: TextField(
            controller: controller,
            maxLines: 5,
            style: AppTheme.serif(
              size: 16,
              weight: FontWeight.w600,
              color: AppColors.primary,
              height: 1.55,
            ),
            decoration: InputDecoration(
              hintText: '고민을 자유롭게 적어주세요.',
              hintStyle: AppTheme.sans(
                size: 14,
                color: AppColors.mutedForeground,
                height: 1.5,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.all(6),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: examples.map((ex) {
            return InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => controller.text = ex,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
                decoration: BoxDecoration(
                  color: AppColors.muted.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.45), width: 1),
                ),
                child: Text(ex,
                    style: AppTheme.sans(
                        size: 13,
                        color: AppColors.primary,
                        weight: FontWeight.w500,
                        height: 1.3)),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  List<String> _examples(AnalysisCategory c) {
    final nowKst = SajuCalculator.nowKst();
    final curYear = nowKst.year;
    final nextYear = curYear + 1;
    final isYearEnd = nowKst.month >= 11;
    switch (c) {
      case AnalysisCategory.basic:
        return isYearEnd
            ? [
                '다가오는 $nextYear년 흐름이 궁금해요',
                '$nextYear년 이직·도전 타이밍은 언제인가요?',
                '내 사주에 맞는 일과 돈 관리법은?',
              ]
            : [
                '올해 $curYear년 흐름이 궁금해요',
                '올해($curYear) vs 내년($nextYear) 언제가 더 좋을까요?',
                '내 사주에 맞는 일과 돈 관리법은?',
              ];
      case AnalysisCategory.love:
        if (!hasPartner) {
          return [
            '언제쯤 나에게 좋은 인연이 들어올까요?',
            '나와 오래 편하게 잘 맞는 연애 상대는?',
            '연애할 때 내가 조심해야 할 패턴은?',
          ];
        }
        if (relationStatus == '이별 후' || relationStatus == '재회 고민') {
          return [
            '그 사람은 지금 나를 어떻게 생각할까요?',
            '먼저 연락하면 다시 만날 수 있을까요?',
            '상대 마음이 열리는 시기는 언제인가요?',
          ];
        }
        return [
          '그 사람은 나를 어떻게 생각할까요?',
          '지금 먼저 다가가거나 연락해도 될까요?',
          '우리 사이가 더 가까워지는 시기는?',
        ];
      case AnalysisCategory.pattern:
        return [
          '왜 비슷한 인간관계·감정 소모가 반복될까요?',
          '돈이 모일 만하면 새는 이유와 재물 해법은?',
          '내 기질에 맞고 덜 지치는 일·커리어 방향은?',
        ];
      case AnalysisCategory.compatibility:
        final leadChip = switch (relationStatus) {
          '이별 후' || '재회 고민' => '우리가 다시 만나도 괜찮을까요?',
          '부부·결혼 준비' => '결혼해서 오래 함께해도 잘 맞을까요?',
          '썸·호감' => '이 사람과 연인으로 발전해도 괜찮을까요?',
          '권태기' => '지금 위기를 넘기고 계속 만나도 될까요?',
          _ => '이 사람과 계속 만나도 괜찮을까요?',
        };
        return [
          leadChip,
          '우리 잘 맞는 점과 부딪히는 지점은?',
          '다툼을 줄이고 편하게 지내는 대화법은?',
        ];
    }
  }
}

/// 애니메이션 3단 드럼 휠 출생시간 선택 다이얼로그 (실시간 12시진·진태양시 프리뷰)
class _BirthTimePickerDialog extends StatefulWidget {
  final int initialHour24;
  final int initialMinute;
  final bool hasExistingValue;
  final String? placeName;
  final DateTime? birthDate;
  final String calendarType;
  final bool applyLocalTime;
  final VoidCallback onClear;
  final void Function(int hour24, int minute) onConfirm;

  const _BirthTimePickerDialog({
    required this.initialHour24,
    required this.initialMinute,
    required this.hasExistingValue,
    required this.placeName,
    required this.birthDate,
    required this.calendarType,
    required this.applyLocalTime,
    required this.onClear,
    required this.onConfirm,
  });

  @override
  State<_BirthTimePickerDialog> createState() => _BirthTimePickerDialogState();
}

class _BirthTimePickerDialogState extends State<_BirthTimePickerDialog> {
  late int _periodIdx; // 0: 오전, 1: 오후
  late int _hour12Idx; // 0..11 -> 12시, 1시..11시
  late int _minuteIdx; // 0..59 -> 00분..59분

  late final FixedExtentScrollController _periodCtrl;
  late final FixedExtentScrollController _hourCtrl;
  late final FixedExtentScrollController _minuteCtrl;

  @override
  void initState() {
    super.initState();
    _periodIdx = widget.initialHour24 < 12 ? 0 : 1;
    _hour12Idx = widget.initialHour24 % 12;
    _minuteIdx = widget.initialMinute.clamp(0, 59);

    _periodCtrl = FixedExtentScrollController(initialItem: _periodIdx);
    _hourCtrl = FixedExtentScrollController(initialItem: _hour12Idx);
    _minuteCtrl = FixedExtentScrollController(initialItem: _minuteIdx);
  }

  @override
  void dispose() {
    _periodCtrl.dispose();
    _hourCtrl.dispose();
    _minuteCtrl.dispose();
    super.dispose();
  }

  int get _hour24 => _periodIdx * 12 + _hour12Idx;

  Widget _buildWheel({
    required FixedExtentScrollController controller,
    required int itemCount,
    required int selectedIndex,
    required String Function(int index) labelBuilder,
    required ValueChanged<int> onChanged,
  }) {
    return ListWheelScrollView.useDelegate(
      controller: controller,
      itemExtent: 42,
      diameterRatio: 1.45,
      perspective: 0.003,
      magnification: 1.12,
      useMagnifier: true,
      overAndUnderCenterOpacity: 0.36,
      physics: const FixedExtentScrollPhysics(),
      onSelectedItemChanged: onChanged,
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: itemCount,
        builder: (ctx, idx) {
          final isSelected = idx == selectedIndex;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              controller.animateToItem(
                idx,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
              );
            },
            child: Center(
              child: Text(
                labelBuilder(idx),
                style: AppTheme.sans(
                  size: 16,
                  weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.mutedForeground,
                  height: 1.1,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final h24 = _hour24;
    final hh = h24.toString().padLeft(2, '0');
    final mm = _minuteIdx.toString().padLeft(2, '0');
    final preview = SajuExplainer.describeSijin(
      hour24: h24,
      minute: _minuteIdx,
      placeName: widget.placeName,
      birthDate: widget.birthDate,
      applyLocalTime: widget.applyLocalTime,
      calendarType: widget.calendarType,
    );

    return AlertDialog(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
      actionsPadding: const EdgeInsets.fromLTRB(12, 0, 16, 14),
      title: Row(
        children: [
          Expanded(
            child: Text(
              '출생시간 선택',
              style: AppTheme.serif(size: 16, weight: FontWeight.w700),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$hh:$mm',
              style: AppTheme.sans(
                size: 12.5,
                weight: FontWeight.w700,
                color: AppColors.goldLight,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 실시간 12시진 + 진태양시 애니메이션 프리뷰 배너
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: AppColors.muted.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.38),
                ),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.14),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                child: Column(
                  key: ValueKey('${preview.sijinLabel}_${preview.note}'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          size: 14,
                          color: AppColors.gold,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          preview.sijinLabel,
                          style: AppTheme.serif(
                            size: 14,
                            weight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      preview.note,
                      style: AppTheme.sans(
                        size: 11.5,
                        color: AppColors.mutedForeground,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            // 컬럼 헤더
            Row(
              children: [
                Expanded(
                  child: Text(
                    '오전/오후',
                    textAlign: TextAlign.center,
                    style: AppTheme.sans(
                      size: 11.5,
                      weight: FontWeight.w600,
                      color: AppColors.mutedForeground,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    '시',
                    textAlign: TextAlign.center,
                    style: AppTheme.sans(
                      size: 11.5,
                      weight: FontWeight.w600,
                      color: AppColors.mutedForeground,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    '분',
                    textAlign: TextAlign.center,
                    style: AppTheme.sans(
                      size: 11.5,
                      weight: FontWeight.w600,
                      color: AppColors.mutedForeground,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // 3단 드럼 휠 피커
            SizedBox(
              height: 176,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // 중앙 선택 하이라이트 바
                  IgnorePointer(
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.muted.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.gold.withValues(alpha: 0.45),
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _buildWheel(
                          controller: _periodCtrl,
                          itemCount: 2,
                          selectedIndex: _periodIdx,
                          labelBuilder: (i) => i == 0 ? '오전' : '오후',
                          onChanged: (i) => setState(() => _periodIdx = i),
                        ),
                      ),
                      Expanded(
                        child: _buildWheel(
                          controller: _hourCtrl,
                          itemCount: 12,
                          selectedIndex: _hour12Idx,
                          labelBuilder: (i) => '${i == 0 ? 12 : i}시',
                          onChanged: (i) => setState(() => _hour12Idx = i),
                        ),
                      ),
                      Expanded(
                        child: _buildWheel(
                          controller: _minuteCtrl,
                          itemCount: 60,
                          selectedIndex: _minuteIdx,
                          labelBuilder: (i) =>
                              '${i.toString().padLeft(2, '0')}분',
                          onChanged: (i) => setState(() => _minuteIdx = i),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '위아래로 드래그하거나 숫자를 눌러 부드럽게 선택하세요',
              style: AppTheme.sans(
                size: 11,
                color: AppColors.mutedForeground,
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.hasExistingValue)
          TextButton(
            onPressed: () {
              widget.onClear();
              Navigator.of(context).pop();
            },
            child: const Text('초기화'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        ElevatedButton(
          onPressed: () {
            widget.onConfirm(_hour24, _minuteIdx);
            Navigator.of(context).pop();
          },
          child: const Text('선택 완료'),
        ),
      ],
    );
  }
}

/// 명식 확인 카드 — 사주 여덟 글자(오행 색) + 쉬운 해설 + 가로 대운 흐름
class _PillarConfirmCard extends StatefulWidget {
  final String title;
  final String personName;
  final SajuResult saju;
  final VoidCallback onEdit;

  /// 본인 카드인지 (상대방 카드는 '나' 대신 '상대'로 표기).
  final bool isSelf;

  /// 직접 수정한 명식이면 '자동 복원' 버튼을 보여준다.
  final bool isManualOverride;
  final VoidCallback? onResetAuto;

  const _PillarConfirmCard({
    required this.title,
    required this.personName,
    required this.saju,
    required this.onEdit,
    this.isSelf = true,
    this.isManualOverride = false,
    this.onResetAuto,
  });

  @override
  State<_PillarConfirmCard> createState() => _PillarConfirmCardState();
}

class _PillarConfirmCardState extends State<_PillarConfirmCard> {
  static const double _daeunItemWidth = 96;
  static const double _daeunGap = 8;

  bool _showDetails = false;
  late final ScrollController _daeunCtrl;

  @override
  void initState() {
    super.initState();
    // 대운 가로 목록은 지금 지나가는 대운이 보이도록 시작 위치를 맞춘다.
    final timeline =
        SajuExplainer.explain(widget.saju, userName: widget.personName)
            .daeunTimeline;
    final current = timeline.indexWhere((t) => t.isCurrent);
    _daeunCtrl = ScrollController(
      initialScrollOffset:
          current > 0 ? (current - 1) * (_daeunItemWidth + _daeunGap) : 0,
    );
  }

  @override
  void dispose() {
    _daeunCtrl.dispose();
    super.dispose();
  }

  static Color _elementColor(String? element) =>
      AppColors.elementColors[element] ?? AppColors.primary;

  /// 엔진 경고 문구('[K05/K08 절기 경계] …')를 화면용 제목·본문으로 나눈다.
  /// 원문은 AI 프롬프트에도 쓰이므로 엔진은 그대로 두고 표시할 때만 다듬는다.
  static ({String title, String body, bool caution}) _plainNotice(String raw) {
    final m = RegExp(r'^\[([^\]]*)\]\s*').firstMatch(raw);
    var title = '';
    var body = raw;
    if (m != null) {
      title = m
          .group(1)!
          .replaceAll(RegExp(r'K\d{2}(-R\d)?(/K\d{2})*'), '')
          .trim();
      body = raw.substring(m.end);
    }
    body = body
        .replaceAll(RegExp(r'\s*\(K\d{2}[^)]*\)'), '')
        .replaceAll('STEP 1에서', '입력 단계에서')
        .replaceAll('STEP 2에서', '이 화면의 [수정]에서')
        .trim();
    final caution = title.contains('경계') || title.contains('주의');
    return (title: title, body: body, caution: caution);
  }

  @override
  Widget build(BuildContext context) {
    final saju = widget.saju;
    final easy = SajuExplainer.explain(saju, userName: widget.personName);

    final pillars = [
      ('년주', saju.yearPillar, saju.yearPillarHanja, false),
      ('월주', saju.monthPillar, saju.monthPillarHanja, false),
      (widget.isSelf ? '일주 · 나' : '일주 · 상대', saju.dayPillar,
          saju.dayPillarHanja, true),
      (
        '시주',
        saju.hourUnknown ? null : saju.hourPillar,
        saju.hourUnknown ? null : saju.hourPillarHanja,
        false
      ),
    ];

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. 헤더 + 수정
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(widget.title,
                      style: AppTheme.serif(size: 16.5, height: 1.3)),
                ),
              ),
              if (widget.isManualOverride && widget.onResetAuto != null) ...[
                TextButton(
                  onPressed: widget.onResetAuto,
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: const Size(44, 36),
                  ),
                  child: Text('자동 복원',
                      style: AppTheme.sans(
                          size: 12.5,
                          weight: FontWeight.w600,
                          color: AppColors.mutedForeground,
                          height: 1)),
                ),
                const SizedBox(width: 4),
              ],
              TextButton.icon(
                onPressed: widget.onEdit,
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: const Size(44, 36),
                  backgroundColor: AppColors.muted,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.edit_outlined,
                    size: 14, color: AppColors.primary),
                label: Text('수정',
                    style: AppTheme.sans(
                        size: 12.5,
                        weight: FontWeight.w700,
                        color: AppColors.primary,
                        height: 1)),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 2. 사주 여덟 글자
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final p in pillars)
                  Expanded(
                    child: _pillarColumn(
                      label: p.$1,
                      pillar: p.$2,
                      hanja: p.$3,
                      isDay: p.$4,
                    ),
                  ),
              ],
            ),
          ),

          // 3. 시간 미상 · 경계 안내
          if (saju.hourUnknown || saju.boundaryWarnings.isNotEmpty) ...[
            const SizedBox(height: 14),
            if (saju.hourUnknown)
              _noticeBadge(
                icon: Icons.schedule_outlined,
                title: '출생시간 미상',
                body: '시주는 빼고 3주 6글자 기준으로 분석해요.',
                caution: false,
              ),
            for (final w in saju.boundaryWarnings)
              Builder(builder: (_) {
                final n = _plainNotice(w);
                return _noticeBadge(
                  icon: n.caution
                      ? Icons.error_outline_rounded
                      : Icons.info_outline_rounded,
                  title: n.title,
                  body: n.body,
                  caution: n.caution,
                );
              }),
          ],

          // 4. 나를 상징하는 기운
          _sectionDivider(),
          _sectionLabel(Icons.auto_awesome,
              widget.isSelf ? '나를 상징하는 기운' : '상대를 상징하는 기운'),
          const SizedBox(height: 8),
          Text(easy.dayMasterBadge,
              style: AppTheme.serif(size: 17.5, height: 1.4)),
          const SizedBox(height: 6),
          BodyText(easy.dayMasterStory, size: 13.5, color: AppColors.ink70),

          // 5. 다섯 기운 분포
          _sectionDivider(),
          Row(
            children: [
              Expanded(
                  child: _sectionLabel(Icons.donut_large_rounded,
                      widget.isSelf ? '내 사주의 다섯 기운' : '상대 사주의 다섯 기운')),
              Text(easy.elementScopeLabel,
                  style: AppTheme.sans(
                      size: 11.5, color: AppColors.mutedForeground)),
            ],
          ),
          const SizedBox(height: 12),
          _elementBar(easy.elementCounts),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final e in easy.elementCounts.entries)
                Expanded(child: _elementLegend(e.key, e.value)),
            ],
          ),
          const SizedBox(height: 12),
          BodyText(easy.elementStory, size: 13, color: AppColors.ink70),

          // 6. 10년 대운 흐름
          if (easy.currentDaeunBadge != null || easy.daeunTimeline.isNotEmpty) ...[
            _sectionDivider(),
            _sectionLabel(Icons.timeline_rounded, '지금 지나가는 10년 흐름'),
            if (easy.currentDaeunBadge != null) ...[
              const SizedBox(height: 8),
              Text(easy.currentDaeunBadge!,
                  style: AppTheme.sans(
                      size: 14,
                      weight: FontWeight.w700,
                      color: AppColors.primary,
                      height: 1.4)),
            ],
            if (easy.currentDaeunStory != null) ...[
              const SizedBox(height: 6),
              BodyText(easy.currentDaeunStory!,
                  size: 13, color: AppColors.ink70),
            ],
            if (easy.daeunTimeline.isNotEmpty) ...[
              const SizedBox(height: 14),
              SizedBox(
                height: 58,
                child: ListView.separated(
                  controller: _daeunCtrl,
                  scrollDirection: Axis.horizontal,
                  itemCount: easy.daeunTimeline.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(width: _daeunGap),
                  itemBuilder: (_, i) =>
                      _daeunChip(easy.daeunTimeline[i]),
                ),
              ),
            ],
            if (saju.daeunSummary.isNotEmpty) ...[
              const SizedBox(height: 6),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => _showDetails = !_showDetails),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          easy.daeunDirectionLabel.isEmpty
                              ? '원문 대운표 보기'
                              : '원문 대운표 보기 (${easy.daeunDirectionLabel})',
                          style: AppTheme.sans(
                              size: 12,
                              weight: FontWeight.w600,
                              color: AppColors.mutedForeground),
                        ),
                      ),
                      AnimatedRotation(
                        turns: _showDetails ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 220),
                        child: const Icon(Icons.keyboard_arrow_down_rounded,
                            size: 18, color: AppColors.mutedForeground),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedCrossFade(
                firstChild: const SizedBox(width: double.infinity),
                secondChild: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(saju.daeunSummary,
                      style: AppTheme.sans(
                          size: 11.5,
                          color: AppColors.mutedForeground,
                          height: 1.5)),
                ),
                crossFadeState: _showDetails
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 240),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _pillarColumn({
    required String label,
    required String? pillar,
    required String? hanja,
    required bool isDay,
  }) {
    final known = pillar != null && pillar.length >= 2;
    final glyphs = (hanja != null && hanja.length >= 2)
        ? [hanja[0], hanja[1]]
        : (known ? [pillar[0], pillar[1]] : const <String>[]);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 12),
      decoration: BoxDecoration(
        color: isDay ? AppColors.primary : AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: isDay ? null : Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Text(label,
              maxLines: 1,
              style: AppTheme.sans(
                  size: 11,
                  weight: FontWeight.w600,
                  color: isDay
                      ? Colors.white.withValues(alpha: 0.78)
                      : AppColors.mutedForeground,
                  height: 1.1)),
          const SizedBox(height: 10),
          if (!known)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('—',
                      style: AppTheme.serif(
                          size: 24, color: AppColors.mutedForeground)),
                  const SizedBox(height: 4),
                  Text('시간 미상',
                      style: AppTheme.sans(
                          size: 10.5, color: AppColors.mutedForeground)),
                ],
              ),
            )
          else ...[
            _glyph(glyphs[0], stemElements[pillar[0]], isDay),
            const SizedBox(height: 8),
            _glyph(glyphs[1], branchElements[pillar[1]], isDay),
            const SizedBox(height: 10),
            Text(pillar,
                style: AppTheme.sans(
                    size: 12,
                    weight: FontWeight.w700,
                    color: isDay ? Colors.white : AppColors.primary,
                    height: 1.1)),
          ],
        ],
      ),
    );
  }

  Widget _glyph(String ch, String? element, bool onInk) {
    final base = _elementColor(element);
    final color = onInk ? Color.lerp(base, Colors.white, 0.55)! : base;
    return Column(
      children: [
        Text(ch,
            style: AppTheme.serif(
                size: 30, weight: FontWeight.w700, color: color, height: 1.05)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: onInk ? 0.2 : 0.12),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(element ?? '',
              style: AppTheme.sans(
                  size: 10,
                  weight: FontWeight.w700,
                  color: color,
                  height: 1.2)),
        ),
      ],
    );
  }

  Widget _noticeBadge({
    required IconData icon,
    required String title,
    required String body,
    required bool caution,
  }) {
    final tone = caution ? AppColors.seal : AppColors.mutedForeground;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: caution
            ? AppColors.seal.withValues(alpha: 0.07)
            : AppColors.noticeBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: caution
              ? AppColors.seal.withValues(alpha: 0.25)
              : Colors.transparent,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 16, color: tone),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title.isNotEmpty)
                  Text(title,
                      style: AppTheme.sans(
                          size: 12.5,
                          weight: FontWeight.w700,
                          color: caution ? AppColors.seal : AppColors.primary,
                          height: 1.35)),
                if (body.isNotEmpty)
                  Text(body,
                      style: AppTheme.sans(
                          size: 12,
                          color: AppColors.ink70,
                          height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionDivider() => const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Divider(height: 1, color: AppColors.line),
      );

  Widget _sectionLabel(IconData icon, String text) => Row(
        children: [
          Icon(icon, size: 15, color: AppColors.gold),
          const SizedBox(width: 6),
          Flexible(
            child: Text(text,
                style: AppTheme.sans(
                    size: 12.5,
                    weight: FontWeight.w700,
                    color: AppColors.gold,
                    height: 1.2)),
          ),
        ],
      );

  Widget _elementBar(Map<String, int> counts) {
    final present = counts.entries.where((e) => e.value > 0).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 10,
        child: present.isEmpty
            ? const ColoredBox(color: AppColors.muted)
            : Row(
                children: [
                  for (int i = 0; i < present.length; i++)
                    Expanded(
                      flex: present[i].value,
                      child: Container(
                        margin: EdgeInsets.only(
                            right: i == present.length - 1 ? 0 : 2),
                        color: _elementColor(present[i].key),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _elementLegend(String element, int count) {
    final color = _elementColor(element);
    final empty = count == 0;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: empty ? Colors.transparent : color,
            shape: BoxShape.circle,
            border: Border.all(color: empty ? AppColors.line : color),
          ),
        ),
        const SizedBox(width: 5),
        Text('$element $count',
            style: AppTheme.sans(
                size: 12,
                weight: FontWeight.w700,
                color: empty ? AppColors.mutedForeground : AppColors.primary,
                height: 1)),
      ],
    );
  }

  Widget _daeunChip(DaeunTimelineItem item) {
    final current = item.isCurrent;
    return Container(
      width: _daeunItemWidth,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: current ? AppColors.primary : AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: current ? null : Border.all(color: AppColors.line),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('${item.pillar}(${item.hanja})',
              maxLines: 1,
              style: AppTheme.sans(
                  size: 12.5,
                  weight: FontWeight.w700,
                  color: current ? AppColors.goldLight : AppColors.primary,
                  height: 1.1)),
          const SizedBox(height: 4),
          Text(current ? '${item.ageRange} · 지금' : item.ageRange,
              maxLines: 1,
              style: AppTheme.sans(
                  size: 10.5,
                  color: current
                      ? Colors.white.withValues(alpha: 0.75)
                      : AppColors.mutedForeground,
                  height: 1.1)),
        ],
      ),
    );
  }
}

class _BirthCalendar extends StatefulWidget {
  final DateTime initial;
  final String calendar;

  /// true면 바텀시트가 아니라 화면 안에 펼쳐지는 달력이며, 날짜가 바뀔 때마다 [onSelected]로 알린다.
  final bool inline;

  /// 화면 내장 달력에 이미 고른 날짜가 있는지 (없으면 아무 날짜도 선택 표시하지 않는다).
  final bool hasValue;
  final ValueChanged<({DateTime date, bool asSolar})>? onSelected;
  const _BirthCalendar({
    super.key,
    required this.initial,
    required this.calendar,
    this.inline = false,
    this.hasValue = true,
    this.onSelected,
  });

  @override
  State<_BirthCalendar> createState() => _BirthCalendarState();
}

class _BirthCalendarState extends State<_BirthCalendar> {
  late int year = widget.initial.year.clamp(1920, lastYear);
  late int month = widget.initial.month;
  late int preferredDay = widget.initial.day;
  late bool picked = !widget.inline || widget.hasValue;
  final now = SajuCalculator.nowKst();
  int get lastYear => now.year;
  bool future(int y, int m, int d) {
    final date = widget.calendar == 'solar'
        ? DateTime(y, m, d)
        : LunarConverter.toSolar(
            y,
            m,
            d,
            isLeapMonth: widget.calendar == 'lunar_leap',
          )?.solarDate;
    return date == null || date.isAfter(DateTime(now.year, now.month, now.day));
  }

  int lastMonth(int y) {
    int m = 12;
    while (m > 1 && future(y, m, 1)) {
      m--;
    }
    return m;
  }

  @override
  void initState() {
    super.initState();
    month = month.clamp(1, lastMonth(year));
  }

  static const week = ['일', '월', '화', '수', '목', '금', '토'];

  void move(int delta) {
    final next = DateTime(year, month + delta);
    setState(() {
      year = next.year;
      month = next.month;
    });
    _emit();
  }

  /// 지금 보이는 연·월에서 고를 수 있는 날 (달 길이·미래 날짜 기준으로 당긴다)
  int _validDay() {
    final maxDay = _InputScreenState._maxValidDay(year, month, widget.calendar);
    int day = preferredDay.clamp(1, maxDay);
    while (day > 1 && future(year, month, day)) {
      day--;
    }
    return day;
  }

  /// 현재 연·월·일을 바텀시트의 '선택 완료'와 같은 규칙으로 확정값으로 바꾼다.
  ({DateTime date, bool asSolar})? _selection() {
    final leap = widget.calendar == 'lunar_leap';
    final lunar = leap || widget.calendar == 'lunar';
    final day = _validDay();
    if (future(year, month, day)) return null;
    final solar = lunar
        ? LunarConverter.toSolar(year, month, day, isLeapMonth: leap)?.solarDate
        : null;
    if (lunar && solar == null) return null;
    final asSolar = lunar && day > DateTime(year, month + 1, 0).day;
    return (
      date: asSolar ? solar! : DateTime(year, month, day),
      asSolar: asSolar,
    );
  }

  void _emit() {
    if (!widget.inline || !picked) return;
    final selected = _selection();
    if (selected != null) widget.onSelected?.call(selected);
  }

  Widget menu(
    String label,
    int value,
    int first,
    int last,
    ValueChanged<int> update,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.muted,
        borderRadius: BorderRadius.circular(14),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          key: ValueKey('birth-$label'),
          value: value,
          isExpanded: true,
          menuMaxHeight: 320,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          borderRadius: BorderRadius.circular(16),
          dropdownColor: Colors.white,
          icon: const Icon(
            Icons.expand_more,
            size: 18,
            color: Color(0xff8c6819),
          ),
          style: AppTheme.sans(
            size: 15,
            weight: FontWeight.w700,
            color: AppColors.primary,
          ).copyWith(fontVariations: const [FontVariation('wght', 650)]),
          items: [
            for (int i = first; i <= last; i++)
              DropdownMenuItem(
                value: i,
                child: Center(child: Text('$i$label')),
              ),
          ],
          onChanged: (v) {
            if (v == null) return;
            setState(() {
              update(v);
              month = month.clamp(1, lastMonth(year));
            });
            _emit();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final leap = widget.calendar == 'lunar_leap';
    final lunar = leap || widget.calendar == 'lunar';
    final label = leap
        ? '음력(윤달)'
        : lunar
        ? '음력(평달)'
        : '양력';
    final maxDay = _InputScreenState._maxValidDay(year, month, widget.calendar);
    final day = _validDay();
    final first = lunar
        ? LunarConverter.toSolar(year, month, 1, isLeapMonth: leap)?.solarDate
        : DateTime(year, month);
    final offset = (first?.weekday ?? 7) % 7;
    final converted = lunar
        ? LunarConverter.toSolar(year, month, day, isLeapMonth: leap)
        : null;
    final solar = converted?.solarDate;
    // DateTime normalizes lunar-only dates such as February 30 into March.
    final asSolar = lunar && day > DateTime(year, month + 1, 0).day;
    final fallback = leap && converted?.isLeapMonthApplied != true;
    const ink = AppColors.primary;
    Color color(int col) => col == 0
        ? const Color(0xffbd4a44)
        : col == 6
        ? AppColors.accentSoft
        : ink;
    Widget cell(int i) {
      final number = i - offset + 1;
      if (number < 1 || number > maxDay) return const SizedBox.shrink();
      final disabled = future(year, month, number);
      final selected = picked && !disabled && number == day;
      return Semantics(
        button: true,
        enabled: !disabled,
        selected: selected,
        label: '$year년 $month월 $number일',
        child: InkResponse(
          key: ValueKey('birth-day-$number'),
          radius: 22,
          onTap: disabled
              ? null
              : () {
                  setState(() {
                    preferredDay = number;
                    picked = true;
                  });
                  _emit();
                },
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? ink : Colors.transparent,
                border: Border.all(
                  color: selected ? AppColors.gold : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: ExcludeSemantics(
                child: Text(
                  '$number',
                  style:
                      AppTheme.sans(
                        size: 15,
                        height: 1.1,
                        weight: selected ? FontWeight.w800 : FontWeight.w500,
                        color: disabled
                            ? Colors.black26
                            : selected
                            ? AppColors.goldLight
                            : color(i % 7),
                      ).copyWith(
                        fontVariations: [
                          FontVariation('wght', selected ? 750 : 450),
                        ],
                      ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final content = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!widget.inline) ...[
            Container(
              width: 34,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.muted,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Row(
              children: [
                const Icon(
                  Icons.calendar_month_rounded,
                  size: 19,
                  color: Color(0xff8c6819),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '생년월일 선택',
                    style: AppTheme.sans(
                      size: 17,
                      weight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.muted,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    child: Text(
                      label,
                      style: AppTheme.sans(
                        size: 12,
                        color: const Color(0xff795611),
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '닫기',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ],
            Row(
              children: [
                IconButton(
                  tooltip: '이전 달',
                  visualDensity: widget.inline ? VisualDensity.compact : null,
                  onPressed: year == 1920 && month == 1 ? null : () => move(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  flex: 6,
                  child: menu('년', year, 1920, lastYear, (v) => year = v),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: menu('월', month, 1, lastMonth(year), (v) => month = v),
                ),
                IconButton(
                  tooltip: '다음 달',
                  visualDensity: widget.inline ? VisualDensity.compact : null,
                  onPressed:
                      month >= lastMonth(year) &&
                          (year == lastYear || future(year + 1, 1, 1))
                      ? null
                      : () => move(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                for (int i = 0; i < 7; i++)
                  Expanded(
                    child: Center(
                      child: Text(
                        week[i],
                        style: AppTheme.sans(
                          size: 13,
                          weight: FontWeight.w600,
                          color: color(i),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            for (int row = 0; row < 6; row++)
              SizedBox(
                height: 44,
                child: Row(
                  children: [
                    for (int c = 0; c < 7; c++)
                      Expanded(child: cell(row * 7 + c)),
                  ],
                ),
              ),
            if (solar != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '${fallback ? "윤달이 없어 평달 적용 · " : ""}양력 ${solar.year}년 ${solar.month}월 ${solar.day}일',
                  style: AppTheme.sans(size: 13, weight: FontWeight.w600),
                ),
              ),
            if (!widget.inline) ...[
            const SizedBox(height: 6),
            GradientButton(
              label: asSolar ? '양력으로 변환해 선택' : '$year년 $month월 $day일 선택 완료',
              icon: Icons.check,
              gold: false,
              onPressed: future(year, month, day)
                  ? null
                  : () => Navigator.pop(context, (
                      date: asSolar ? solar! : DateTime(year, month, day),
                      asSolar: asSolar,
                    )),
            ),
            ],
          ],
        );
    if (widget.inline) return content;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: content,
      ),
    );
  }
}
