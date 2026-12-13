import '../widgets/fox.dart';
import '../widgets/question_guide.dart';
import '../widgets/shore.dart';
import '../widgets/moon.dart';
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

/// 입력 화면: 기본정보 → 명식확인(K04/K08 게이트 & 직접 수정 지원) → 질문 (3단계)
class InputScreen extends StatefulWidget {
  final AnalysisCategory category;
  const InputScreen({super.key, required this.category});

  @override
  State<InputScreen> createState() => _InputScreenState();
}

class _InputScreenState extends State<InputScreen> {
  final _basicForm = GlobalKey<_PersonFormState>();
  int _step = 0;
  int _lastPillar = 2;
  FoxAction _inputAction = FoxAction.welcome;
  int _inputEvent = 0;
  bool _movingForward = true;
  AppState? _appState;
  late final UserProfile _user;
  late final PartnerProfile _partner;
  final TextEditingController _questionCtrl = TextEditingController();

  /// '연애·속마음(love)' 카테고리에서 상대방 정보 함께 입력 여부 (솔로/상대 생일 미상 지원)
  bool _includePartnerInLove = true;

  bool get _categoryAllowsPartner => categoryList
      .firstWhere((c) => c.category == widget.category)
      .needsPartner;

  bool get _effectiveNeedsPartner {
    if (widget.category == AnalysisCategory.compatibility) return true;
    if (widget.category == AnalysisCategory.love) return _includePartnerInLove;
    return false;
  }

  @override
  void initState() {
    super.initState();
    try {
      _appState = Provider.of<AppState>(context, listen: false);
    } catch (_) {}
    _user = _appState?.user ?? UserProfile();
    _partner = _appState?.partnerFor(widget.category) ?? PartnerProfile();
    InputDraft.restoreInto(
      _user,
      _partner,
      category: widget.category,
      restoreUser:
          _user.birthDate == null &&
          _user.gender.isEmpty &&
          !_user.manualOverride,
    );
    final extras = InputDraft.readUiExtras(category: widget.category);
    _questionCtrl.text =
        _appState?.questionFor(widget.category) ?? extras.userQuestion;
    _appState?.setQuestion(widget.category, _questionCtrl.text);
    if (extras.includePartnerInLove != null) {
      _includePartnerInLove = extras.includePartnerInLove!;
    }
    _questionCtrl.addListener(_onQuestionChanged);
  }

  void _onQuestionChanged() {
    _appState?.setQuestion(widget.category, _questionCtrl.text);
    InputDraft.save(
      _user,
      _partner,
      category: widget.category,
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
      category: widget.category,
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
      final match = RegExp(
        r'^(\d{1,2})\s*시(?:\s*(\d{1,2})\s*분?)?$',
      ).firstMatch(s);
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

  void _next() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_step == 0) {
      // 달력 기준에 맞춰 일자 클램핑 보정
      if (_user.birthDate != null) {
        _user.birthDate = _clampDateForCalendar(
          _user.birthDate!,
          _user.calendarType,
        );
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
    if (_step < 2) {
      setState(() {
        _movingForward = true;
        _step++;
      });
    } else {
      Navigator.of(context).push(
        smoothRoute(
          ResultScreen(
            initialPillar: _lastPillar,
            category: widget.category,
            user: _user,
            partner: _effectiveNeedsPartner ? _partner : null,
            userQuestion: _questionCtrl.text.trim(),
          ),
        ),
      );
    }
  }

  void _back() {
    if (_step > 0) {
      setState(() {
        _movingForward = false;
        _step--;
      });
    } else {
      Navigator.of(context).maybePop();
    }
  }

  String? get _missingStep0Reason {
    if (_user.gender.isEmpty) return '나의 성별을 골라 주세요';
    if (_user.birthDate == null) return '나의 생년월일을 달력에서 골라 주세요';
    if (_hasInvalidTimeInput(_user.birthTime, _user.birthTimeUnknown)) {
      return '나의 출생시간을 다시 선택해 주세요';
    }
    if (!_user.birthTimeUnknown && _parseTime(_user.birthTime) == null) {
      return '나의 출생시간을 표시해 주세요';
    }
    if (_effectiveNeedsPartner) {
      if (_partner.partnerGender.isEmpty) return '상대의 성별을 골라 주세요';
      if (_partner.partnerBirthDate == null) {
        return '상대의 생년월일을 달력에서 골라 주세요';
      }
      if (_hasInvalidTimeInput(
        _partner.partnerBirthTime,
        _partner.partnerBirthTimeUnknown,
      )) {
        return '상대의 출생시간을 다시 선택해 주세요';
      }
      if (!_partner.partnerBirthTimeUnknown &&
          _parseTime(_partner.partnerBirthTime) == null) {
        return '상대의 출생시간을 표시해 주세요';
      }
    }
    return null;
  }

  bool get _canProceed => _step == 0 ? _missingStep0Reason == null : true;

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
                  if (MediaQuery.viewInsetsOf(context).bottom == 0)
                    ProcessHeader(title, _step, _back)
                  else
                    Row(
                      children: [
                        IconButton(
                          onPressed: () {
                            FocusScope.of(context).unfocus();
                          },
                          icon: const Icon(Icons.keyboard_hide_outlined),
                          tooltip: '키보드 닫기',
                        ),
                        Text(title, style: AppTheme.serif(size: 16)),
                      ],
                    ),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey(_step),
                      padding: const EdgeInsets.fromLTRB(18, 3, 18, 22),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: MediaQuery.disableAnimationsOf(context)
                              ? 1.0
                              : 0.0,
                          end: 1.0,
                        ),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        builder: (context, t, child) => Opacity(
                          opacity: t,
                          child: Transform.translate(
                            offset: Offset(
                              (_movingForward ? 12 : -12) * (1 - t),
                              0,
                            ),
                            child: child,
                          ),
                        ),
                        child: _buildStep(),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 15),
                    child: _step == 0
                        ? Opacity(
                            opacity: 1.0,
                            child: GradientButton(
                              label: _missingStep0Reason ?? '명식 계산하기',
                              icon: _canProceed
                                  ? Icons.auto_awesome
                                  : Icons.info_outline,
                              gold: false,
                              onPressed: _canProceed
                                  ? _next
                                  : () {
                                      final msg = _missingStep0Reason;
                                      if (msg == null) return;
                                      if (widget.category ==
                                          AnalysisCategory.basic) {
                                        FocusScope.of(context).unfocus();
                                        _basicForm.currentState
                                            ?.revealMissing();
                                        return;
                                      }
                                      ScaffoldMessenger.of(context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(content: Text('먼저 $msg.')),
                                        );
                                    },
                            ),
                          )
                        : Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: SoftOutlineButton(
                                  label: '이전',
                                  onPressed: _back,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 4,
                                child: GradientButton(
                                  label: _step == 1 ? '맞아요, 다음으로' : '리포트 받기',
                                  icon: _step == 2 ? Icons.auto_awesome : null,
                                  gold: false,
                                  onPressed: _canProceed ? _next : null,
                                ),
                              ),
                            ],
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

  Widget _buildStep() {
    switch (_step) {
      case 0:
        return _StepBasicInfo(
          formKey: _basicForm,
          action: _inputAction,
          event: _inputEvent,
          react: (action) {
            _inputAction = action;
            _inputEvent++;
          },
          editing: MediaQuery.viewInsetsOf(context).bottom > 0,
          category: widget.category,
          user: _user,
          partner: _categoryAllowsPartner ? _partner : null,
          includePartnerInLove: _includePartnerInLove,
          onIncludePartnerChanged: (v) {
            setState(() {
              _includePartnerInLove = v;
            });
          },
          onChanged: () => setState(() {}),
        );
      case 1:
        return _StepConfirm(
          initialPillar: _lastPillar,
          onPillar: (i) => _lastPillar = i,
          user: _user,
          partner: _effectiveNeedsPartner ? _partner : null,
          onChanged: () => setState(() {}),
        );
      default:
        return _StepQuestion(
          editing: MediaQuery.viewInsetsOf(context).bottom > 0,
          category: widget.category,
          controller: _questionCtrl,
          hasPartner: _effectiveNeedsPartner,
          relationStatus: _partner.relationStatus,
        );
    }
  }
}

class _StepBasicInfo extends StatelessWidget {
  final AnalysisCategory category;
  final UserProfile user;
  final PartnerProfile? partner;
  final bool includePartnerInLove;
  final ValueChanged<bool> onIncludePartnerChanged;
  final VoidCallback onChanged;

  final bool editing;
  final GlobalKey<_PersonFormState> formKey;
  final FoxAction action;
  final int event;
  final ValueChanged<FoxAction> react;
  const _StepBasicInfo({
    required this.action,
    required this.event,
    required this.react,
    required this.formKey,
    required this.editing,
    required this.category,
    required this.user,
    required this.partner,
    required this.includePartnerInLove,
    required this.onIncludePartnerChanged,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final showPartnerToggle = category == AnalysisCategory.love;
    final showPartnerForm =
        partner != null &&
        (category == AnalysisCategory.compatibility ||
            (category == AnalysisCategory.love && includePartnerInLove));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!editing)
          GuideNote(
            category == AnalysisCategory.basic &&
                    user.birthDate == null &&
                    user.gender.isNotEmpty
                ? '달력에서 태어난 날을\n먼저 골라 주세요.'
                : user.birthTimeUnknown
                ? '시간은 비워 둘게요.\n세 기둥으로 읽어 드릴게요.'
                : user.birthDate == null
                ? '기억나는 만큼 알려주세요.\n시간을 몰라도 괜찮아요.'
                : user.birthTime == null
                ? '태어난 시간도 기억하시나요?'
                : category == AnalysisCategory.basic && user.birthPlace != null
                ? '태어난 곳까지 적었어요.\n네 기둥을 펼쳐 볼까요?'
                : '태어난 시간과 지역을\n한 번 더 확인해 주세요.',
            title: '태어난 날과 시간',
            action: action,
            event: event,
          ),
        _PersonForm(
          key: formKey,
          label: '',
          name: user.userName,
          gender: user.gender,
          date: user.birthDate,
          calendar: user.calendarType,
          time: user.birthTime,
          timeUnknown: user.birthTimeUnknown,
          place: user.birthPlace,
          applyLocalTime: user.applyLocalTime,
          onName: (v) {
            if (user.userName.trim().isEmpty && v.trim().isNotEmpty) {
              react(FoxAction.choice);
            }
            user.userName = v;
            onChanged();
          },
          onGender: (v) {
            react(FoxAction.choice);
            user.gender = v;
            user.manualOverride = false;
            onChanged();
          },
          onDate: (v) {
            react(FoxAction.birth);
            user.birthDate = v;
            user.manualOverride = false;
            onChanged();
          },
          onCalendar: (v) {
            react(FoxAction.choice);
            user.calendarType = v;
            if (user.birthDate != null) {
              user.birthDate = _InputScreenState._clampDateForCalendar(
                user.birthDate!,
                v,
              );
            }
            user.manualOverride = false;
            onChanged();
          },
          onTime: (v) {
            react(FoxAction.time);
            user.birthTime = v;
            user.manualOverride = false;
            onChanged();
          },
          onTimeUnknown: (v) {
            react(FoxAction.listen);
            user.birthTimeUnknown = v;
            user.manualOverride = false;
            onChanged();
          },
          onPlace: (v) {
            react(FoxAction.birth);
            user.birthPlace = v;
            user.manualOverride = false;
            onChanged();
          },
          onApplyLocalTime: (v) {
            react(FoxAction.choice);
            user.applyLocalTime = v;
            user.manualOverride = false;
            onChanged();
          },
        ),
        if (showPartnerToggle) ...[
          const SizedBox(height: 16),
          SoftCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '상대방 정보 입력 여부',
                  style: AppTheme.sans(
                    size: 13,
                    weight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 10),
                _Choice(
                  options: const {
                    'with_partner': '상대방과 함께 분석',
                    'solo': '솔로 · 내 연애운만 보기',
                  },
                  value: includePartnerInLove ? 'with_partner' : 'solo',
                  onChanged: (v) =>
                      onIncludePartnerChanged(v == 'with_partner'),
                ),
              ],
            ),
          ),
        ],
        if (showPartnerForm) ...[
          const SizedBox(height: 22),
          Text(
            '상대방 명식 정보',
            style: AppTheme.serif(
              size: 20,
              weight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 14),
          _RelationSelector(
            value: partner!.relationStatus,
            onChanged: (v) {
              partner!.relationStatus = v;
              onChanged();
            },
          ),
          const SizedBox(height: 16),
          _PersonForm(
            label: '',
            name: partner!.partnerName,
            gender: partner!.partnerGender,
            date: partner!.partnerBirthDate,
            calendar: partner!.partnerCalendarType,
            time: partner!.partnerBirthTime,
            timeUnknown: partner!.partnerBirthTimeUnknown,
            place: partner!.partnerBirthPlace,
            applyLocalTime: partner!.partnerApplyLocalTime,
            onName: (v) {
              partner!.partnerName = v;
              onChanged();
            },
            onGender: (v) {
              partner!.partnerGender = v;
              partner!.partnerManualOverride = false;
              onChanged();
            },
            onDate: (v) {
              partner!.partnerBirthDate = v;
              partner!.partnerManualOverride = false;
              onChanged();
            },
            onCalendar: (v) {
              partner!.partnerCalendarType = v;
              if (partner!.partnerBirthDate != null) {
                partner!.partnerBirthDate =
                    _InputScreenState._clampDateForCalendar(
                      partner!.partnerBirthDate!,
                      v,
                    );
              }
              partner!.partnerManualOverride = false;
              onChanged();
            },
            onTime: (v) {
              partner!.partnerBirthTime = v;
              partner!.partnerManualOverride = false;
              onChanged();
            },
            onTimeUnknown: (v) {
              partner!.partnerBirthTimeUnknown = v;
              partner!.partnerManualOverride = false;
              onChanged();
            },
            onPlace: (v) {
              partner!.partnerBirthPlace = v;
              partner!.partnerManualOverride = false;
              onChanged();
            },
            onApplyLocalTime: (v) {
              partner!.partnerApplyLocalTime = v;
              partner!.partnerManualOverride = false;
              onChanged();
            },
          ),
        ],
      ],
    );
  }
}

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

  const _PersonForm({
    super.key,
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
  });

  @override
  State<_PersonForm> createState() => _PersonFormState();
}

class _PersonFormState extends State<_PersonForm> {
  final _genderKey = GlobalKey();
  void revealMissing() {
    if (widget.gender.isEmpty) {
      final item = _genderKey.currentContext;
      if (item != null) {
        Scrollable.ensureVisible(
          item,
          alignment: .32,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 250),
        );
      }
    } else if (widget.date == null) {
      _showBirthCalendarSheet(context);
    } else {
      _showAnimatedTimePicker(context);
    }
  }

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
      final mTag = (calendarType == 'lunar_leap' && conv.isLeapMonthApplied)
          ? '윤${d.month}월'
          : '${d.month}월';
      return '음력 ${d.year}년 $mTag ${d.day}일 → 양력 ${sd.year}년 ${sd.month}월 ${sd.day}일 ($w요일)';
    }
    return '음력 ${d.year}년 ${d.month}월 ${d.day}일';
  }

  Future<void> _showBirthCalendarSheet(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final selected =
        await showModalBottomSheet<({DateTime date, bool asSolar})>(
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
    if (parsed == null) return '시간 선택';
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
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 12,
            ),
            backgroundColor: AppColors.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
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
                      '시·군·구 검색',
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
                  Flexible(
                    child: SizedBox(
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
                                          ? AppColors.primary.withValues(
                                              alpha: 0.08,
                                            )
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
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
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
        : '날짜 선택';
    final dateSummary = hasDate
        ? _formatDateSummary(widget.date!, widget.calendar)
        : null;

    return Leaf(
      padding: const EdgeInsets.fromLTRB(17, 9, 17, 19),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.label.isNotEmpty) ...[
            Text(
              widget.label,
              style: AppTheme.serif(size: 16, weight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              _fieldLabel('이름'),
              const SizedBox(width: 24),
              Expanded(
                child: TextField(
                  controller: _nameCtrl,
                  textInputAction: TextInputAction.done,
                  cursorColor: brass,
                  decoration: _dec('별명도 좋아요 · 선택'),
                  onChanged: widget.onName,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _fieldLabel('성별'),
              const SizedBox(width: 24),
              Expanded(
                child: _Choice(
                  key: _genderKey,
                  options: const {'male': '남성', 'female': '여성'},
                  value: widget.gender,
                  onChanged: widget.onGender,
                ),
              ),
            ],
          ),
          if (widget.gender.isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '대운의 방향을 계산할 때 필요해요.',
              style: AppTheme.sans(
                size: 12.5,
                color: AppColors.primarySoft,
                height: 1.4,
              ),
            ),
          ],
          const Divider(color: rim, height: 24),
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
                final leapM = LunarConverter.leapMonthOfYear(widget.date!.year);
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
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final date = _BirthField(
                label: '생년월일',
                value: dateDisplayText,
                filled: hasDate,
                icon: Icons.calendar_month_outlined,
                open: () => _showBirthCalendarSheet(context),
              );
              final time = _BirthField(
                label: '출생시간',
                value: widget.timeUnknown
                    ? '시각 미상'
                    : _formatDisplayTime(widget.time),
                icon: Icons.access_time_outlined,
                filled: !widget.timeUnknown && widget.time != null,
                open: widget.timeUnknown
                    ? null
                    : () => _showAnimatedTimePicker(context),
              );
              if (constraints.maxWidth < 272 ||
                  MediaQuery.textScalerOf(context).scale(14) > 15) {
                return Column(
                  children: [date, const SizedBox(height: 8), time],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: date),
                  const SizedBox(width: 9),
                  Expanded(child: time),
                ],
              );
            },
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
          ],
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
                      color: AppColors.mutedForeground,
                      width: 1.3,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    visualDensity: VisualDensity.compact,
                    onChanged: (v) => widget.onTimeUnknown(v ?? false),
                  ),
                  Expanded(
                    child: Text(
                      '출생시간 모름 (3주 6글자 기준 분석)',
                      style: AppTheme.sans(
                        size: 13,
                        color: AppColors.mutedForeground,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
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
                final displayTitle =
                    (selectedPlace.region == selectedPlace.name ||
                        selectedPlace.name.startsWith(
                          '${selectedPlace.region} ',
                        ))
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
                borderRadius: BorderRadius.circular(9),
                onTap: () => _showBirthPlacePicker(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: hasPlace ? AppColors.gold : rim),
                    color: const Color(0xfffbfaf6),
                    borderRadius: BorderRadius.circular(10),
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
          if (findBirthPlace(widget.place) == null &&
              widget.applyLocalTime) ...[
            const SizedBox(height: 6),
            Text(
              '고르지 않으면 서울 기준으로 태어난 시간을 보정해요.',
              style: AppTheme.sans(
                size: 12.5,
                color: AppColors.primarySoft,
                height: 1.4,
              ),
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
                      color: AppColors.mutedForeground,
                      width: 1.3,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    visualDensity: VisualDensity.compact,
                    onChanged: (v) => widget.onApplyLocalTime(v ?? true),
                  ),
                  Expanded(
                    child: Text(
                      '지역시(진태양시) 보정 적용',
                      style: AppTheme.sans(
                        size: 13,
                        color: AppColors.mutedForeground,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _dec(String hint, {Widget? prefixIcon}) => InputDecoration(
    hintText: hint,
    hintStyle: AppTheme.sans(size: 13.5, color: AppColors.mutedForeground),
    prefixIcon: prefixIcon,
    filled: false,
    enabledBorder: const UnderlineInputBorder(
      borderSide: BorderSide(color: rim),
    ),
    focusedBorder: const UnderlineInputBorder(
      borderSide: BorderSide(color: brass, width: 1.6),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
  );
}

class _BirthField extends StatelessWidget {
  final String label, value;
  final bool filled;
  final IconData icon;
  final VoidCallback? open;
  const _BirthField({
    required this.label,
    required this.value,
    required this.filled,
    required this.icon,
    required this.open,
  });
  @override
  Widget build(BuildContext context) {
    final active = open != null;
    final duration = Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 180,
    );
    return Semantics(
      button: true,
      enabled: active,
      child: AnimatedContainer(
        duration: duration,
        width: double.infinity,
        decoration: BoxDecoration(
          color: filled
              ? const Color(0xfffff9ed)
              : active
              ? const Color(0xfffcfaf5)
              : const Color(0xfff4f2ec),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: filled ? const Color(0xffc7a26b) : rim),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(11),
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(11, 11, 9, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        icon,
                        color: active ? brass : AppColors.mutedForeground,
                        size: 17,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          label,
                          style: AppTheme.sans(
                            size: 12.5,
                            weight: FontWeight.w600,
                            color: AppColors.primarySoft,
                          ),
                        ),
                      ),
                      if (active)
                        const Icon(
                          Icons.expand_more_rounded,
                          color: brass,
                          size: 17,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AnimatedSwitcher(
                    duration: duration,
                    child: Text(
                      value,
                      key: ValueKey(value),
                      style: AppTheme.sans(
                        size: 14.5,
                        weight: filled ? FontWeight.w700 : FontWeight.w500,
                        height: 1.4,
                        color: filled
                            ? AppColors.primary
                            : AppColors.mutedForeground,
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

class _Choice extends StatelessWidget {
  final Map<String, String> options;
  final String value;
  final ValueChanged<String> onChanged;
  const _Choice({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) {
    final idx = options.keys.toList().indexOf(value);
    final motion = Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 220,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xfff3efe6),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: rim, width: .7),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: TweenAnimationBuilder<double>(
          key: ValueKey(idx < 0),
          duration: motion,
          curve: Curves.easeOutCubic,
          tween: Tween<double>(end: idx.toDouble()),
          builder: (context, pos, child) {
            final n = options.length;
            final x = pos < 0 ? idx.toDouble() : pos;
            return Stack(
              children: [
                if (idx >= 0)
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment(
                        -1 + 2 * x / (options.length - 1),
                        0,
                      ),
                      child: FractionallySizedBox(
                        widthFactor: 1 / options.length,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(9),
                            gradient: AppGradients.primaryBtn,
                            border: Border.all(
                              color: const Color(0xffb08b55),
                              width: 1,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x221d3241),
                                blurRadius: 5,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (bounds) {
                    final left = (x / n).clamp(0.0, 1.0);
                    final right = ((x + 1) / n).clamp(0.0, 1.0);
                    return LinearGradient(
                      colors: const [
                        AppColors.primarySoft,
                        AppColors.goldLight,
                        AppColors.goldLight,
                        AppColors.primarySoft,
                      ],
                      stops: [left, left, right, right],
                    ).createShader(bounds);
                  },
                  child: Row(
                    children: [
                      for (final e in options.entries)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: value == e.key,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                splashFactory: NoSplash.splashFactory,
                                highlightColor: Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                                onTap: () => onChanged(e.key),
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minHeight: 44,
                                  ),
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                    vertical: 5,
                                  ),
                                  child: DefaultTextStyle(
                                    style: AppTheme.sans(
                                      size: 13.5,
                                      height: 1.42,
                                      letterSpacing: -.3,
                                      weight: e.key == value
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: e.key == value
                                          ? AppColors.goldLight
                                          : AppColors.primarySoft,
                                    ),
                                    child: Text(
                                      e.value,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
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
          Text(
            '관계 상태',
            style: AppTheme.serif(size: 15, weight: FontWeight.w700),
          ),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.accent.withValues(alpha: 0.12)
                        : AppColors.muted.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: active ? AppColors.accent : Colors.transparent,
                    ),
                  ),
                  child: Text(
                    o,
                    style: AppTheme.sans(
                      size: 13,
                      weight: FontWeight.w600,
                      color: active
                          ? AppColors.accent
                          : AppColors.mutedForeground,
                      height: 1,
                    ),
                  ),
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
  final int initialPillar;
  final ValueChanged<int> onPillar;
  const _StepConfirm({
    required this.initialPillar,
    required this.onPillar,
    required this.user,
    required this.partner,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final mySaju = user.toSaju();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PillarConfirmCard(
          primary: true,
          initialPillar: initialPillar,
          onPillar: onPillar,
          title: user.userName.trim().isEmpty
              ? '나의 사주팔자'
              : '${user.userName}님의 명식',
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
            title:
                '상대의 명식 (${partner!.partnerName.isEmpty ? "상대" : partner!.partnerName})',
            personName: partner!.partnerName,
            saju: partner!.toSaju(),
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
              label: '상대 명식 직접 수정',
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
          backgroundColor: const Color(0xfffffefa),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text(
            label,
            style: AppTheme.serif(size: 16, weight: FontWeight.w700),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '60갑자에 존재하는 한글 2글자 간지(예: 갑자, 병인, 무오)로 입력하세요.\n시간 미상이면 시주를 비워두세요.',
                  style: AppTheme.sans(
                    size: 12,
                    color: AppColors.mutedForeground,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: yCtrl,
                  style: AppTheme.sans(
                    size: 16,
                    weight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                  decoration: const InputDecoration(labelText: '년주 (예: 경진)'),
                ),
                TextField(
                  controller: mCtrl,
                  style: AppTheme.sans(
                    size: 16,
                    weight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                  decoration: const InputDecoration(labelText: '월주 (예: 무인)'),
                ),
                TextField(
                  controller: dCtrl,
                  style: AppTheme.sans(
                    size: 16,
                    weight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                  decoration: const InputDecoration(labelText: '일주 (예: 갑오)'),
                ),
                TextField(
                  controller: hCtrl,
                  style: AppTheme.sans(
                    size: 16,
                    weight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                  decoration: const InputDecoration(
                    labelText: '시주 (선택, 비우면 시간 미상)',
                  ),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    style: AppTheme.sans(
                      size: 12,
                      weight: FontWeight.w600,
                      color: Colors.redAccent,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                '취소',
                style: AppTheme.sans(
                  size: 14,
                  weight: FontWeight.w500,
                  color: AppColors.primary,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                final y = yCtrl.text.trim();
                final m = mCtrl.text.trim();
                final d = dCtrl.text.trim();
                final h = hCtrl.text.trim();
                if (!isValidGanzhiPillar(y)) {
                  setDialogState(
                    () => errorMsg = '년주("$y")가 유효한 60갑자 한글 2글자가 아닙니다.',
                  );
                  return;
                }
                if (!isValidGanzhiPillar(m)) {
                  setDialogState(
                    () => errorMsg = '월주("$m")가 유효한 60갑자 한글 2글자가 아닙니다.',
                  );
                  return;
                }
                if (!isValidGanzhiPillar(d)) {
                  setDialogState(
                    () => errorMsg = '일주("$d")가 유효한 60갑자 한글 2글자가 아닙니다.',
                  );
                  return;
                }
                if (h.isNotEmpty && !isValidGanzhiPillar(h)) {
                  setDialogState(
                    () => errorMsg =
                        '시주("$h")가 유효한 60갑자 한글 2글자가 아닙니다. (모르면 비워두세요)',
                  );
                  return;
                }
                onSave(y, m, d, h);
                Navigator.of(ctx).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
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
  final bool editing;
  const _StepQuestion({
    required this.editing,
    required this.category,
    required this.controller,
    this.hasPartner = false,
    this.relationStatus = '연애 중',
  });

  @override
  Widget build(BuildContext context) {
    final examples = _examples(category);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (category == AnalysisCategory.basic)
          QuestionGuide(controller, compact: editing)
        else if (!editing)
          const GuideNote(
            '한 가지만 적어도 좋아요.\n비워 두면 전체 흐름을 볼게요.',
            listening: true,
            title: '어떤 이야기를\n나눠 볼까요?',
          ),
        Leaf(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.edit_outlined, size: 16, color: brass),
                  const SizedBox(width: 7),
                  Text(
                    '나의 질문 · 선택',
                    style: AppTheme.sans(
                      size: 13,
                      color: brass,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const Divider(height: 21, color: rim),
              TextField(
                controller: controller,
                maxLines: 4,
                cursorColor: brass,
                style: AppTheme.serif(
                  size: 16,
                  weight: FontWeight.w600,
                  color: AppColors.primary,
                  height: 1.55,
                ),
                decoration: InputDecoration(
                  hintText: '요즘 마음에 걸리는 일은…',
                  hintStyle: AppTheme.sans(
                    size: 14,
                    color: AppColors.mutedForeground,
                    height: 1.5,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          '예시 질문 추가',
          style: AppTheme.sans(size: 13, weight: FontWeight.w700, color: brass),
        ),
        const SizedBox(height: 8),
        for (final ex in examples) ...[
          InkWell(
            onTap: () {
              final old = controller.text.trimRight();
              if (old.split('\n').contains(ex)) return;
              controller.text = old.isEmpty ? ex : '$old\n$ex';
              controller.selection = TextSelection.collapsed(
                offset: controller.text.length,
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      ex,
                      style: AppTheme.sans(size: 14, height: 1.55),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(Icons.add_rounded, color: brass, size: 20),
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: rim),
        ],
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
        return [leadChip, '우리 잘 맞는 점과 부딪히는 지점은?', '다툼을 줄이고 편하게 지내는 대화법은?'];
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
              '숫자를 누르거나 위아래로 움직여 선택하세요.',
              style: AppTheme.sans(size: 11, color: AppColors.mutedForeground),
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
            child: Text(
              '초기화',
              style: AppTheme.sans(
                size: 14,
                weight: FontWeight.w500,
                color: AppColors.primary,
              ),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            '취소',
            style: AppTheme.sans(
              size: 14,
              weight: FontWeight.w500,
              color: AppColors.primary,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: () {
            widget.onConfirm(_hour24, _minuteIdx);
            Navigator.of(context).pop();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            textStyle: AppTheme.sans(size: 14, weight: FontWeight.w700),
            minimumSize: const Size(106, 46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text('선택 완료'),
        ),
      ],
    );
  }
}

/// STEP 2 명식 확인 카드 — 4주 팩트 + 대화체 초보자 쉬운 해설 + 접힘식 전체 대운표
class _PillarConfirmCard extends StatefulWidget {
  final String title;
  final String personName;
  final SajuResult saju;
  final VoidCallback onEdit;
  final bool isManualOverride;
  final VoidCallback? onResetAuto;

  final bool primary;
  final int initialPillar;
  final ValueChanged<int>? onPillar;
  const _PillarConfirmCard({
    this.initialPillar = 2,
    this.onPillar,
    this.primary = false,
    required this.title,
    required this.personName,
    required this.saju,
    required this.onEdit,
    this.isManualOverride = false,
    this.onResetAuto,
  });

  @override
  State<_PillarConfirmCard> createState() => _PillarConfirmCardState();
}

class _PillarConfirmCardState extends State<_PillarConfirmCard> {
  late int selected = widget.initialPillar;
  bool _showDetails = false;

  static const Map<String, Color> _elementColors = {
    '목': Color(0xFF5A8F69),
    '화': Color(0xFFC96B59),
    '토': Color(0xFFC9A646),
    '금': Color(0xFF7B8499),
    '수': Color(0xFF3E6C93),
  };

  @override
  Widget build(BuildContext context) {
    final saju = widget.saju;
    final easy = SajuExplainer.explain(saju, userName: widget.personName);

    final items = [
      ('년주', saju.yearPillar, saju.yearPillarHanja),
      ('월주', saju.monthPillar, saju.monthPillarHanja),
      ('일주', saju.dayPillar, saju.dayPillarHanja),
      (
        '시주',
        saju.hourUnknown ? '—' : (saju.hourPillar ?? '—'),
        saju.hourUnknown ? '' : (saju.hourPillarHanja ?? ''),
      ),
    ];

    final infoLines = <String>[
      if (saju.hourUnknown) '출생시간을 몰라 시주는 계산에서 제외했습니다 (3주 6글자 기준 분석).',
      ...saju.boundaryWarnings,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GuideNote(
          [
            '년주 ${items[0].$2}는 태어난 해예요.\n입춘이 해의 기준이에요.',
            '월주 ${items[1].$2}는 태어난 달로,\n절기를 기준으로 나눠요.',
            '일주 ${items[2].$2}의 윗글자${items[2].$3.isEmpty ? "" : " ‘${items[2].$3.characters.first}’"}\n나를 뜻하는 ‘일간’이에요.',
            items[3].$3.isEmpty
                ? '시주는 비워 뒀어요.\n나머지 여섯 글자로 봐요.'
                : '시주 ${items[3].$2}는 태어난 때예요.\n하루를 열둘로 나눠 봐요.',
          ][selected],
          gaze: selected,
          reading: true,
          title: widget.primary ? '네 기둥을 읽는 법' : widget.title,
        ),
        Leaf(
          padding: const EdgeInsets.fromLTRB(15, 5, 15, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. 헤더 + 수정 버튼
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      widget.personName.isEmpty
                          ? '기둥을 눌러 뜻을 살펴보세요'
                          : widget.title,
                      style: AppTheme.sans(
                        size: 13,
                        weight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.isManualOverride && widget.onResetAuto != null)
                        TextButton(
                          onPressed: widget.onResetAuto,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            minimumSize: const Size(44, 44),
                          ),
                          child: Text(
                            '자동 복원',
                            style: AppTheme.sans(
                              size: 13,
                              weight: FontWeight.w600,
                              color: AppColors.mutedForeground,
                              height: 1,
                            ),
                          ),
                        ),
                      TextButton.icon(
                        onPressed: widget.onEdit,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          minimumSize: const Size(44, 44),
                        ),
                        icon: const Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: AppColors.goldInk,
                        ),
                        label: Text(
                          '수정',
                          style: AppTheme.sans(
                            size: 13.5,
                            weight: FontWeight.w700,
                            color: AppColors.goldInk,
                            height: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),

              Row(
                children: items.indexed.map((entry) {
                  final (i, e) = entry;
                  final day = i == selected;
                  final known = e.$3.isNotEmpty;
                  final ink = day ? Colors.white : AppColors.primary;
                  final gold = day ? AppColors.goldLight : brass;
                  return Expanded(
                    child: StaggeredReveal(
                      index: i,
                      staggerMs: 65,
                      child: Semantics(
                        button: true,
                        selected: day,
                        child: InkWell(
                          key: ValueKey('pillar-$i'),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(42),
                            bottom: Radius.circular(10),
                          ),
                          onTap: () {
                            setState(() => selected = i);
                            widget.onPillar?.call(i);
                          },
                          child: AnimatedContainer(
                            duration: Duration(
                              milliseconds:
                                  MediaQuery.disableAnimationsOf(context)
                                  ? 0
                                  : 240,
                            ),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              gradient: day ? AppGradients.primaryBtn : null,
                              color: day
                                  ? AppColors.primary
                                  : known
                                  ? parchment
                                  : Colors.white,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(42),
                                bottom: Radius.circular(10),
                              ),
                              border: Border.all(
                                color: day ? AppColors.gold : rim,
                              ),
                            ),
                            child: CustomPaint(
                              foregroundPainter: day
                                  ? const Etching(vertical: true)
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  0,
                                  14,
                                  0,
                                  18,
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      e.$1,
                                      style: AppTheme.sans(
                                        size: 12,
                                        color: gold,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    Container(
                                      color: gold.withValues(alpha: .45),
                                      height: 1,
                                      width: 23,
                                      margin: const EdgeInsets.symmetric(
                                        vertical: 9,
                                      ),
                                    ),
                                    for (final ch
                                        in known ? e.$3.characters : ['·', '·'])
                                      Text(
                                        ch,
                                        style: AppTheme.serif(
                                          size: 29,
                                          color: known
                                              ? ink
                                              : AppColors.mutedForeground,
                                          height: 1.24,
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Text(
                                      known ? e.$2 : '미상',
                                      style: AppTheme.sans(
                                        size: 13,
                                        weight: FontWeight.w600,
                                        color: known
                                            ? ink
                                            : AppColors.mutedForeground,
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
                  );
                }).toList(),
              ),
              const SizedBox(height: 4),
              Stack(
                alignment: Alignment.center,
                children: [
                  const Divider(color: rim, height: 1),
                  AnimatedAlign(
                    alignment: Alignment(-.75 + selected * .5, 0),
                    duration: Duration(
                      milliseconds: MediaQuery.disableAnimationsOf(context)
                          ? 0
                          : 230,
                    ),
                    child: const ColoredBox(
                      color: Color(0xfffffefa),
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4),
                        child: Icon(Icons.auto_awesome, size: 16, color: brass),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              // 3. 쉽게 풀어 읽는 나의 명식 (대화체 해설)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '나를 상징하는 기운',
                      style: AppTheme.sans(
                        size: 12,
                        color: brass,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      easy.dayMasterBadge,
                      style: AppTheme.serif(size: 18, height: 1.5),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      easy.dayMasterStory,
                      style: AppTheme.sans(
                        size: 13.2,
                        color: AppColors.primary,
                        height: 1.55,
                      ),
                    ),

                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1, color: AppColors.muted),
                    ),

                    // 3-2) 오행 밸런스 (4주 8글자 / 시주 미상 시 3주 6글자)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '내 사주의 5가지 기운',
                          style: AppTheme.sans(
                            size: 12,
                            weight: FontWeight.w700,
                            color: AppColors.mutedForeground,
                          ),
                        ),
                        Text(
                          easy.elementScopeLabel,
                          style: AppTheme.sans(
                            size: 11,
                            color: AppColors.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: easy.elementCounts.entries.map((entry) {
                        final key = entry.key;
                        final count = entry.value;
                        final ratio = easy.totalChars > 0
                            ? (count / easy.totalChars)
                            : 0.0;
                        final barColor =
                            _elementColors[key] ?? AppColors.primary;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      key,
                                      style: AppTheme.sans(
                                        size: 11.5,
                                        weight: FontWeight.w700,
                                        color: count == 0
                                            ? AppColors.mutedForeground
                                            : barColor,
                                      ),
                                    ),
                                    Text(
                                      '$count',
                                      style: AppTheme.sans(
                                        size: 11.5,
                                        weight: FontWeight.w700,
                                        color: count == 0
                                            ? AppColors.mutedForeground
                                            : AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Container(
                                  height: 6,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: AppColors.muted,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween<double>(begin: 0, end: ratio),
                                    duration: const Duration(milliseconds: 450),
                                    curve: Curves.easeOutCubic,
                                    builder: (ctx, val, child) =>
                                        FractionallySizedBox(
                                          alignment: Alignment.centerLeft,
                                          widthFactor: val.clamp(0.0, 1.0),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: barColor,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                          ),
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      easy.elementStory,
                      style: AppTheme.sans(
                        size: 12.8,
                        color: AppColors.primary,
                        height: 1.55,
                      ),
                    ),

                    // 3-3) 현재 10년 대운 쉬운 풀이
                    if (easy.currentDaeunBadge != null &&
                        easy.currentDaeunStory != null) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: AppColors.muted),
                      ),
                      Row(
                        children: [
                          const Icon(
                            Icons.timeline_rounded,
                            size: 15,
                            color: AppColors.gold,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '지금 지나가는 10년 흐름 · ${easy.currentDaeunBadge}',
                              style: AppTheme.sans(
                                size: 12,
                                weight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        easy.currentDaeunStory!,
                        style: AppTheme.sans(
                          size: 12.8,
                          color: AppColors.primary,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // 4. 접힘식 전체 대운 흐름 · 만세력 상세 보기
              if (saju.daeunSummary.isNotEmpty) ...[
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => _showDetails = !_showDetails),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          easy.daeunDirectionLabel.isEmpty
                              ? '전체 대운 흐름 · 만세력 상세 보기'
                              : '전체 대운 흐름 보기 (${easy.daeunDirectionLabel})',
                          style: AppTheme.sans(
                            size: 12,
                            weight: FontWeight.w600,
                            color: AppColors.mutedForeground,
                          ),
                        ),
                        AnimatedRotation(
                          turns: _showDetails ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 220),
                          child: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: AppColors.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedCrossFade(
                  firstChild: const SizedBox.shrink(),
                  secondChild: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (easy.daeunTimeline.isNotEmpty)
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: easy.daeunTimeline.map((item) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: item.isCurrent
                                      ? AppColors.primary
                                      : AppColors.muted,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${item.pillar}(${item.hanja})',
                                      style: AppTheme.sans(
                                        size: 12,
                                        weight: FontWeight.w700,
                                        color: item.isCurrent
                                            ? AppColors.goldLight
                                            : AppColors.primary,
                                        height: 1.1,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.isCurrent
                                          ? '${item.ageRange} · 현재'
                                          : item.ageRange,
                                      style: AppTheme.sans(
                                        size: 10.5,
                                        color: item.isCurrent
                                            ? Colors.white70
                                            : AppColors.mutedForeground,
                                        height: 1.1,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        const SizedBox(height: 8),
                        Text(
                          '• 원문 대운표: ${saju.daeunSummary}',
                          style: AppTheme.sans(
                            size: 11.2,
                            color: AppColors.mutedForeground,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  crossFadeState: _showDetails
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 240),
                ),
              ],
            ],
          ),
        ),
        if (infoLines.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.noticeBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.info_outline,
                    size: 17,
                    color: AppColors.mutedForeground,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: infoLines
                        .map(
                          (w) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              w,
                              style: AppTheme.sans(
                                size: 12,
                                color: AppColors.mutedForeground,
                                height: 1.45,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _BirthCalendar extends StatefulWidget {
  final DateTime initial;
  final String calendar;
  const _BirthCalendar({required this.initial, required this.calendar});

  @override
  State<_BirthCalendar> createState() => _BirthCalendarState();
}

class _BirthCalendarState extends State<_BirthCalendar> {
  late int year = widget.initial.year.clamp(1920, lastYear);
  late int month = widget.initial.month;
  late int preferredDay = widget.initial.day;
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
            if (v != null) {
              setState(() {
                update(v);
                month = month.clamp(1, lastMonth(year));
              });
            }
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
    int day = preferredDay.clamp(1, maxDay);
    while (day > 1 && future(year, month, day)) {
      day--;
    }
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
      final selected = !disabled && number == day;
      return Semantics(
        button: true,
        enabled: !disabled,
        selected: selected,
        label: '$year년 $month월 $number일',
        child: InkResponse(
          key: ValueKey('birth-day-$number'),
          radius: 22,
          onTap: disabled ? null : () => setState(() => preferredDay = number),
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

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
            Row(
              children: [
                IconButton(
                  tooltip: '이전 달',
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
        ),
      ),
    );
  }
}
