import 'ganzhi.dart';
import 'birth_place.dart';
import 'dst_correction.dart';
import 'solar_terms.dart';
import 'lunar_converter.dart';

/// 사주 계산 결과 (K01~K05, K08, K09 메타데이터 포함).
class SajuResult {
  final String yearPillar;
  final String monthPillar;
  final String dayPillar;
  final String? hourPillar; // 시간 모름이면 null
  final String dayMaster; // 일간
  final bool hourUnknown;

  final String yearPillarHanja;
  final String monthPillarHanja;
  final String dayPillarHanja;
  final String? hourPillarHanja;

  final String daeunSummary; // K04 대운 흐름
  final List<String> boundaryWarnings; // K05/K08 경계 주의사항

  const SajuResult({
    required this.yearPillar,
    required this.monthPillar,
    required this.dayPillar,
    required this.hourPillar,
    required this.dayMaster,
    required this.hourUnknown,
    required this.yearPillarHanja,
    required this.monthPillarHanja,
    required this.dayPillarHanja,
    required this.hourPillarHanja,
    this.daeunSummary = '',
    this.boundaryWarnings = const [],
  });

  bool get hasBoundaryWarning => boundaryWarnings.isNotEmpty;

  /// 3주 6글자(년·월·일간 + 년·월·일지 본기) 오행 분포 산출 (K06, K07-R3 C항목 전용)
  Map<String, int> get sixCharElements {
    final counts = <String, int>{'목': 0, '화': 0, '토': 0, '금': 0, '수': 0};
    for (final p in [yearPillar, monthPillar, dayPillar]) {
      if (p.length >= 2) {
        final sEl = stemElements[p[0]];
        final bEl = branchElements[p[1]];
        if (sEl != null) counts[sEl] = (counts[sEl] ?? 0) + 1;
        if (bEl != null) counts[bEl] = (counts[bEl] ?? 0) + 1;
      }
    }
    return counts;
  }

  /// 4주 8글자 본기 오행 분포 (시주가 확정된 경우 시주 천간·지지까지 포함, 시주 미상이면 3주 6글자)
  Map<String, int> get displayElements {
    final counts = Map<String, int>.from(sixCharElements);
    final hp = hourPillar;
    if (!hourUnknown && hp != null && hp.length >= 2) {
      final sEl = stemElements[hp[0]];
      final bEl = branchElements[hp[1]];
      if (sEl != null) counts[sEl] = (counts[sEl] ?? 0) + 1;
      if (bEl != null) counts[bEl] = (counts[bEl] ?? 0) + 1;
    }
    return counts;
  }

  /// 화면 표시용 오행 기준 총 글자 수 (시주 포함 시 8, 미상 시 6)
  int get displayElementCharCount =>
      (!hourUnknown && hourPillar != null && hourPillar!.length >= 2) ? 8 : 6;

  /// 프롬프트 K04/K09 슬롯에 주입할 상세 명식 구조 요약 생성
  String toDetailedSlotText({String gender = 'female'}) {
    if (dayPillar.length < 2) return '(명식 미확정)';
    final dm = dayMaster.isNotEmpty ? dayMaster : dayPillar[0];

    String describePillar(String label, String? p, {bool isDay = false}) {
      if (p == null || p.length < 2) return '$label: (미상/제외)';
      final stem = p[0];
      final branch = p[1];
      final hanja = pillarToHanja(p);
      final sEl = stemElements[stem] ?? '';
      final bEl = branchElements[branch] ?? '';
      final stemTenGod = isDay ? '본원(일간)' : calculateTenGod(dm, stem);
      final hidden = branchHiddenStems[branch] ?? const [];
      final hiddenDesc = hidden
          .map((h) => '$h(${calculateTenGod(dm, h)})')
          .join('·');
      final stage12 = calculateTwelveStage(dm, branch);
      return '$label: $p($hanja) [천간:$stem($sEl/$stemTenGod) | 지지:$branch(본기:$bEl, 지장간:$hiddenDesc, 12운성:$stage12)]';
    }

    final elMap = sixCharElements;
    final elText = elMap.entries.map((e) => '${e.key}${e.value}').join(' / ');
    final warnText = boundaryWarnings.isEmpty
        ? '없음 (정상 확정)'
        : boundaryWarnings.join(' | ');
    final kst = SajuCalculator.nowKst();
    final sajuYear = SajuCalculator.activeSeunYear(kst);
    final activeSeunGanji = SajuCalculator.seunPillarOfYear(sajuYear);
    final calThisGanji = SajuCalculator.seunPillarOfYear(kst.year);
    final calNextGanji = SajuCalculator.seunPillarOfYear(kst.year + 1);
    final temporalLine = (sajuYear == kst.year)
        ? '현재 연도(올해)는 ${kst.year}년($calThisGanji년 세운)이며, 내년은 ${kst.year + 1}년($calNextGanji년 세운)입니다.'
        : '현재 양력 연도는 ${kst.year}년이나 입춘 전이므로 사주 세운 기준은 직전 $sajuYear년($activeSeunGanji년 세운) 적용 구간입니다. 입춘 이후 ${kst.year}년 세운은 $calThisGanji년, 내년 ${kst.year + 1}년 세운은 $calNextGanji년입니다.';
    final pinpointFacts = _buildPinpointTargetFacts(kst, dm);

    return '''
- 확정 4주: $yearPillar($yearPillarHanja)년 $monthPillar($monthPillarHanja)월 $dayPillar($dayPillarHanja)일 ${hourUnknown || hourPillar == null ? '(시간 미상 — 3주 6글자 기준)' : '$hourPillar($hourPillarHanja)시'} (기준 일간: $dm / ${stemElements[dm] ?? ''})
  • ${describePillar('년주', yearPillar)}
  • ${describePillar('월주', monthPillar)}
  • ${describePillar('일주', dayPillar, isDay: true)}
  • ${describePillar('시주', hourUnknown ? null : hourPillar)}
- 3주 6글자 본기 오행 분포(시주·지장간 제외, K07-R3 기준): $elText
- 대운 흐름(K04): ${daeunSummary.isEmpty ? '(미산출)' : daeunSummary}
- [🎯 원국·세운·월운 핵심 타격점 요약 (질문 직답용 정량 근거)]:
$pinpointFacts
- K05/K08 경계 점검: $warnText
- [시간 기준점 락 (K03·K10)]: $temporalLine''';
  }

  String _buildPinpointTargetFacts(DateTime kst, String dm) {
    const harmonyMap = {
      '자': '축', '축': '자', '인': '해', '해': '인', '묘': '술', '술': '묘',
      '진': '유', '유': '진', '사': '신', '신': '사', '오': '미', '미': '오',
    };
    const clashMap = {
      '자': '오', '오': '자', '축': '미', '미': '축', '인': '신', '신': '인',
      '묘': '유', '유': '묘', '진': '술', '술': '진', '사': '해', '해': '사',
    };

    final mBr = monthPillar.length >= 2 ? monthPillar[1] : '';
    final dBr = dayPillar.length >= 2 ? dayPillar[1] : '';

    // 1) 십성 5그룹 분포 산출 (천간 + 지지 본기)
    final groupCounts = <String, int>{
      '비겁(자존심·주체성·경쟁)': 0,
      '식상(표현력·실행·수익창출)': 0,
      '재성(현실감각·재물·결과)': 0,
      '관성(직장·책임·명예·규율)': 0,
      '인성(문서·계약·학업·수용력)': 0,
    };
    void addTenGodCount(String tg) {
      if (tg == '비견' || tg == '겁재') {
        groupCounts['비겁(자존심·주체성·경쟁)'] = groupCounts['비겁(자존심·주체성·경쟁)']! + 1;
      } else if (tg == '식신' || tg == '상관') {
        groupCounts['식상(표현력·실행·수익창출)'] = groupCounts['식상(표현력·실행·수익창출)']! + 1;
      } else if (tg == '편재' || tg == '정재') {
        groupCounts['재성(현실감각·재물·결과)'] = groupCounts['재성(현실감각·재물·결과)']! + 1;
      } else if (tg == '편관' || tg == '정관') {
        groupCounts['관성(직장·책임·명예·규율)'] = groupCounts['관성(직장·책임·명예·규율)']! + 1;
      } else if (tg == '편인' || tg == '정인') {
        groupCounts['인성(문서·계약·학업·수용력)'] = groupCounts['인성(문서·계약·학업·수용력)']! + 1;
      }
    }

    final pillars = [
      yearPillar,
      monthPillar,
      dayPillar,
      if (!hourUnknown && hourPillar != null) hourPillar!,
    ];
    for (int i = 0; i < pillars.length; i++) {
      final p = pillars[i];
      if (p.length >= 2) {
        if (i != 2) addTenGodCount(calculateTenGod(dm, p[0]));
        final mainHidden = (branchHiddenStems[p[1]] ?? const ['']).first;
        if (mainHidden.isNotEmpty) addTenGodCount(calculateTenGod(dm, mainHidden));
      }
    }

    final sortedGroups = groupCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final strongest = sortedGroups.first;
    final zeroGroups = groupCounts.entries
        .where((e) => e.value == 0)
        .map((e) => e.key)
        .toList();

    // 2) 현재 월부터 앞으로 12개월 중 연애·관계(일지)와 일·직장·환경(월지) 타이밍을 분리 추출하여
    //    연애 질문에 직장 이직수가 억지로 섞이거나 '인월·해월' 같은 낯선 한자월이 노출되지 않게 한다.
    final relGood = <String>[];
    final relCaution = <String>[];
    final workGood = <String>[];
    final workCaution = <String>[];
    for (int offset = 0; offset < 12; offset++) {
      final totalM = (kst.month - 1) + offset;
      final y = kst.year + (totalM ~/ 12);
      final m = (totalM % 12) + 1;
      final mLabel = (y == kst.year) ? '올해 $m월' : '$y년 $m월';
      final mBrIdx = (m == 1) ? 11 : (m - 2);
      final targetBranch = SolarTerms.monthBranchOrder[mBrIdx];
      if (harmonyMap[dBr] == targetBranch) {
        relGood.add('$mLabel(마음 열림·인연·합의 성사 유리)');
      }
      if (harmonyMap[mBr] == targetBranch) {
        workGood.add('$mLabel(직장·문서·계약·안정 유리)');
      }
      if (clashMap[dBr] == targetBranch) {
        relCaution.add('$mLabel(감정 기복·서운함·관계 마찰 주의)');
      }
      if (clashMap[mBr] == targetBranch) {
        workCaution.add('$mLabel(업무 분주함·환경 변화·이직/이동수)');
      }
    }

    return '''  • 핵심 무기 십성: ${strongest.key}(${strongest.value}개) | 보완 필요(0개) 영역: ${zeroGroups.isEmpty ? '오행·십성 고름' : zeroGroups.join(', ')}
  • 앞으로 12개월 연애·인간관계 타이밍(일지 기준): [유리한 달: ${relGood.isEmpty ? '고른 흐름' : relGood.join(', ')}] / [감정·말투 주의 달: ${relCaution.isEmpty ? '큰 충돌 없음' : relCaution.join(', ')}]
  • 앞으로 12개월 일·직장·재물·환경 타이밍(월지 기준): [문서·안정 유리 달: ${workGood.isEmpty ? '고른 흐름' : workGood.join(', ')}] / [변동·이동·분주한 달: ${workCaution.isEmpty ? '큰 변동 없음' : workCaution.join(', ')}]''';
  }

  /// 결과 화면 2단 [핵심 강점 · 다가오는 타이밍 한눈에 보기] 카드용 쉬운 한국어 정량 스냅샷
  ({
    String coreWeaponLabel,
    String missingAreaLabel,
    List<({String monthLabel, String tag})> goodMonths,
    List<({String monthLabel, String tag})> cautionMonths,
  }) buildTimingSnapshot({DateTime? now, bool romanceOnly = false}) {
    final kst = SajuCalculator.nowKst(now);
    final dm = dayMaster.isNotEmpty
        ? dayMaster
        : (dayPillar.isNotEmpty ? dayPillar[0] : '');
    if (dm.isEmpty || dayPillar.length < 2) {
      return (
        coreWeaponLabel: '균형 잡힌 중심 기운',
        missingAreaLabel: '치우침 없이 고른 편',
        goodMonths: const [],
        cautionMonths: const [],
      );
    }

    const harmonyMap = {
      '자': '축', '축': '자', '인': '해', '해': '인', '묘': '술', '술': '묘',
      '진': '유', '유': '진', '사': '신', '신': '사', '오': '미', '미': '오',
    };
    const clashMap = {
      '자': '오', '오': '자', '축': '미', '미': '축', '인': '신', '신': '인',
      '묘': '유', '유': '묘', '진': '술', '술': '진', '사': '해', '해': '사',
    };

    const plainGroupNames = {
      '비겁': '주도권 · 단단한 내 중심',
      '식상': '표현력 · 실행 · 성과 창출',
      '재성': '현실 감각 · 재물 · 마무리',
      '관성': '책임감 · 직장 · 신뢰 평판',
      '인성': '문서 · 계약 · 깊은 통찰력',
    };

    final counts = <String, int>{
      '비겁': 0,
      '식상': 0,
      '재성': 0,
      '관성': 0,
      '인성': 0,
    };
    void addTg(String tg) {
      if (tg == '비견' || tg == '겁재') {
        counts['비겁'] = counts['비겁']! + 1;
      } else if (tg == '식신' || tg == '상관') {
        counts['식상'] = counts['식상']! + 1;
      } else if (tg == '편재' || tg == '정재') {
        counts['재성'] = counts['재성']! + 1;
      } else if (tg == '편관' || tg == '정관') {
        counts['관성'] = counts['관성']! + 1;
      } else if (tg == '편인' || tg == '정인') {
        counts['인성'] = counts['인성']! + 1;
      }
    }

    final pillars = [
      yearPillar,
      monthPillar,
      dayPillar,
      if (!hourUnknown && hourPillar != null) hourPillar!,
    ];
    for (int i = 0; i < pillars.length; i++) {
      final p = pillars[i];
      if (p.length >= 2) {
        if (i != 2) addTg(calculateTenGod(dm, p[0]));
        final mainHidden = (branchHiddenStems[p[1]] ?? const ['']).first;
        if (mainHidden.isNotEmpty) addTg(calculateTenGod(dm, mainHidden));
      }
    }

    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topKey = sorted.first.key;
    final zeros = counts.entries
        .where((e) => e.value == 0)
        .map((e) => plainGroupNames[e.key] ?? e.key)
        .toList();

    final mBr = monthPillar.length >= 2 ? monthPillar[1] : '';
    final dBr = dayPillar.length >= 2 ? dayPillar[1] : '';
    final good = <({String monthLabel, String tag})>[];
    final caution = <({String monthLabel, String tag})>[];

    for (int offset = 0; offset < 12; offset++) {
      final totalM = (kst.month - 1) + offset;
      final y = kst.year + (totalM ~/ 12);
      final m = (totalM % 12) + 1;
      final mLabel = (y == kst.year) ? '올해 $m월' : '$y년 $m월';
      final mBrIdx = (m == 1) ? 11 : (m - 2);
      final targetBranch = SolarTerms.monthBranchOrder[mBrIdx];

      final hitDayGood = harmonyMap[dBr] == targetBranch;
      final hitMonthGood = harmonyMap[mBr] == targetBranch;
      if (hitDayGood && hitMonthGood) {
        good.add((
          monthLabel: mLabel,
          tag: romanceOnly ? '새 인연 · 만남 활짝' : '인연·직장 성사',
        ));
      } else if (hitDayGood) {
        good.add((
          monthLabel: mLabel,
          tag: romanceOnly ? '설렘 · 호감 깊어짐' : '인연·합의 유리',
        ));
      } else if (hitMonthGood) {
        good.add((
          monthLabel: mLabel,
          tag: romanceOnly ? '모임 · 소개 인연 유리' : '직장·문서 안정',
        ));
      }

      final hitDayClash = clashMap[dBr] == targetBranch;
      final hitMonthClash = clashMap[mBr] == targetBranch;
      if (hitDayClash && hitMonthClash) {
        caution.add((
          monthLabel: mLabel,
          tag: romanceOnly ? '감정 기복 · 성급함 주의' : '관계·환경 큰 변동',
        ));
      } else if (hitDayClash) {
        caution.add((
          monthLabel: mLabel,
          tag: romanceOnly ? '서운함 · 감정 기복 주의' : '관계·감정기복 주의',
        ));
      } else if (hitMonthClash) {
        if (!romanceOnly) {
          caution.add((monthLabel: mLabel, tag: '이직·환경 변화수'));
        }
      }
    }

    return (
      coreWeaponLabel: plainGroupNames[topKey] ?? topKey,
      missingAreaLabel:
          zeros.isEmpty ? '다섯 기운이 고르게 분포됨' : zeros.take(2).join(' · '),
      goodMonths: good,
      cautionMonths: caution,
    );
  }

  /// 두 사람(궁합 · 상대 포함 연애) 전용 배우자·감정궁 합·충 월별 관계 타이밍 스냅샷
  ({
    String myCoreLabel,
    String partnerCoreLabel,
    List<({String monthLabel, String tag})> goodMonths,
    List<({String monthLabel, String tag})> cautionMonths,
  }) buildCoupleTimingSnapshot(SajuResult partner, {DateTime? now}) {
    final kst = SajuCalculator.nowKst(now);
    final mySnap = buildTimingSnapshot(now: kst, romanceOnly: true);
    final pSnap = partner.buildTimingSnapshot(now: kst, romanceOnly: true);

    const harmonyMap = {
      '자': '축', '축': '자', '인': '해', '해': '인', '묘': '술', '술': '묘',
      '진': '유', '유': '진', '사': '신', '신': '사', '오': '미', '미': '오',
    };
    const clashMap = {
      '자': '오', '오': '자', '축': '미', '미': '축', '인': '신', '신': '인',
      '묘': '유', '유': '묘', '진': '술', '술': '진', '사': '해', '해': '사',
    };

    final myDayBr = dayPillar.length >= 2 ? dayPillar[1] : '';
    final pDayBr = partner.dayPillar.length >= 2 ? partner.dayPillar[1] : '';
    final good = <({String monthLabel, String tag})>[];
    final caution = <({String monthLabel, String tag})>[];

    for (int offset = 0; offset < 12; offset++) {
      final totalM = (kst.month - 1) + offset;
      final y = kst.year + (totalM ~/ 12);
      final m = (totalM % 12) + 1;
      final mLabel = (y == kst.year) ? '올해 $m월' : '$y년 $m월';
      final mBrIdx = (m == 1) ? 11 : (m - 2);
      final targetBranch = SolarTerms.monthBranchOrder[mBrIdx];

      final myGood = harmonyMap[myDayBr] == targetBranch;
      final pGood = harmonyMap[pDayBr] == targetBranch;
      if (myGood && pGood) {
        good.add((monthLabel: mLabel, tag: '두 사람 마음이 깊이 통함'));
      } else if (pGood) {
        good.add((monthLabel: mLabel, tag: '상대 마음이 열리는 달'));
      } else if (myGood) {
        good.add((monthLabel: mLabel, tag: '대화와 화해가 잘 풀림'));
      }

      final myClash = clashMap[myDayBr] == targetBranch;
      final pClash = clashMap[pDayBr] == targetBranch;
      if (myClash && pClash) {
        caution.add((monthLabel: mLabel, tag: '둘 다 예민해져 말투 주의'));
      } else if (pClash) {
        caution.add((monthLabel: mLabel, tag: '상대가 예민해지는 달'));
      } else if (myClash) {
        caution.add((monthLabel: mLabel, tag: '내 서운함이 커지기 쉬움'));
      }
    }

    return (
      myCoreLabel: mySnap.coreWeaponLabel,
      partnerCoreLabel: pSnap.coreWeaponLabel,
      goodMonths: good,
      cautionMonths: caution,
    );
  }
}

/// 만세력 계산기.
/// 계산만 담당 (AI 관여 없음). 60갑자 순환 + 정밀 절입 시각 기준 년·월주 + K04 대운 + K05/K08 경계 감지.
class SajuCalculator {
  /// 기준일: 양력 1900-01-01 은 '갑술일'(甲戌日).
  /// 甲(0), 戌(10) → 60갑자 인덱스 = 10.
  static final DateTime _refDateUtc = DateTime.utc(1900, 1, 1);
  static const int _refDayIndex = 10;

  /// 한국 표준시(KST, UTC+9) 기준 현재 시각 반환 (타임존 무관 단일 기준)
  static DateTime nowKst([DateTime? overrideNow]) {
    if (overrideNow != null) {
      return overrideNow.year >= 2026
          ? overrideNow
          : DateTime(
              2026,
              overrideNow.month,
              overrideNow.day,
              overrideNow.hour,
              overrideNow.minute,
            );
    }
    final utc = DateTime.now().toUtc();
    final kst = utc.add(const Duration(hours: 9));
    final y = kst.year >= 2026 ? kst.year : 2026;
    return DateTime(y, kst.month, kst.day, kst.hour, kst.minute);
  }

  /// K03 입춘 기준 현재 적용되는 세운 연도 반환
  static int activeSeunYear(DateTime kst) {
    final beforeIpchun = SolarTerms.isBeforeIpchun(
      kst.year,
      kst.month,
      kst.day,
      hour: kst.hour,
      minute: kst.minute,
    );
    return beforeIpchun ? (kst.year - 1) : kst.year;
  }

  /// 특정 연도의 K03 세운 간지 반환 (예: 2026 -> '병오(丙午)')
  static String seunPillarOfYear(int year) {
    final idx = ((year - 4) % 60 + 60) % 60;
    return '${ganzhiFromIndex(idx)}(${ganzhiHanjaFromIndex(idx)})';
  }

  /// 특정 연도의 양력 1~12월 절기 기준 월운(月運) 간지 조견표 생성 (사용자가 '몇 월', '상반기/하반기', '이번 달/다음 달' 질문 시 정밀 대응용)
  static String buildYearlyMonthPillars(int year, {String? dayMaster}) {
    // 양력 각 월 중순(15일) 기준 절기월 간지 산출:
    // 1월(축월, 직전년 년간 기준), 2월(인월, 당해 년간 기준) ~ 12월(자월, 당해 년간 기준)
    final curYearIdx = ((year - 4) % 60 + 60) % 60;
    final curYearStem = heavenlyStems[curYearIdx % 10];
    final prevYearIdx = ((year - 5) % 60 + 60) % 60;
    final prevYearStem = heavenlyStems[prevYearIdx % 10];

    final items = <String>[];
    for (int m = 1; m <= 12; m++) {
      // 양력 m월의 절기월 인덱스: 1월=11(축), 2월=0(인), 3월=1(묘) ... 12월=10(자)
      final mBrIdx = (m == 1) ? 11 : (m - 2);
      final yStem = (m == 1) ? prevYearStem : curYearStem;
      final mStem = _monthStem(yStem, mBrIdx);
      final mBranch = SolarTerms.monthBranchOrder[mBrIdx];
      final pillar = '$mStem$mBranch';
      final hanja = pillarToHanja(pillar);
      final tenGod = (dayMaster != null && dayMaster.isNotEmpty)
          ? '(${calculateTenGod(dayMaster, mStem)}/${calculateTenGod(dayMaster, (branchHiddenStems[mBranch] ?? const ['']).first)})'
          : '';
      items.add('$m월=$pillar($hanja)$tenGod');
    }
    return items.join(', ');
  }

  /// 음력/윤달 여부를 반영하여 실제 양력 생년월일로 변환
  static DateTime resolveSolarBirthDate(
    DateTime rawDate,
    String calendarType,
  ) {
    if (calendarType == 'lunar' || calendarType == 'lunar_leap') {
      final conv = LunarConverter.toSolar(
        rawDate.year,
        rawDate.month,
        rawDate.day,
        isLeapMonth: calendarType == 'lunar_leap',
      );
      if (conv != null) return conv.solarDate;
    }
    return rawDate;
  }

  /// 한국 표준 만세력 기준 만 나이 및 연 나이(세는나이) 단일 계산
  static (int manAge, int koreanAge) calculateAges(
    DateTime rawBirthDate,
    String calendarType, {
    DateTime? now,
  }) {
    final kst = nowKst(now);
    final solarBirth = resolveSolarBirthDate(rawBirthDate, calendarType);
    final koreanAge = (kst.year - solarBirth.year + 1).clamp(1, 120);
    final beforeBirthday = kst.month < solarBirth.month ||
        (kst.month == solarBirth.month && kst.day < solarBirth.day);
    final manAge =
        (kst.year - solarBirth.year - (beforeBirthday ? 1 : 0)).clamp(0, 120);
    return (manAge, koreanAge);
  }

  static SajuResult calculate({
    required int year,
    required int month,
    required int day,
    int? hour,
    int? minute,
    String? placeName,
    bool applyLocalTime = true,
    String gender = 'female',
    String calendarType = 'solar',
  }) {
    final hourUnknown = hour == null;
    final warnings = <String>[];

    int sYear = year;
    int sMonth = month;
    int sDay = day;

    final isLunar = calendarType == 'lunar' || calendarType == 'lunar_leap';
    final isLeapReq = calendarType == 'lunar_leap';

    if (isLunar) {
      final conv = LunarConverter.toSolar(
        year,
        month,
        day,
        isLeapMonth: isLeapReq,
      );
      if (conv != null) {
        sYear = conv.solarDate.year;
        sMonth = conv.solarDate.month;
        sDay = conv.solarDate.day;
        final effLunarDay = conv.wasDayClamped ? 29 : day;
        if (conv.wasDayClamped) {
          warnings.add(
            '[음력 소월(29일) 자동 보정] 해당 음력 월은 29일까지 있는 작은달(小月)이므로 29일 기준으로 양력 $sYear년 $sMonth월 $sDay일로 변환했습니다.',
          );
        }
        if (conv.isLeapMonthApplied) {
          warnings.add(
            '[음력 윤달→양력 자동 변환 완료] 음력 $year년 윤$month월 $effLunarDay일 → 양력 $sYear년 $sMonth월 $sDay일로 정밀 변환했습니다.',
          );
        } else if (isLeapReq) {
          final leapM = LunarConverter.leapMonthOfYear(year);
          warnings.add(
            '[음력 윤달 주의] $year년에는 윤$month월이 없어(${leapM != null ? "윤$leapM월만 존재" : "윤달 없는 해"}), 음력 $year년 $month월 $effLunarDay일 평달 기준(양력 $sYear년 $sMonth월 $sDay일)으로 변환했습니다.',
          );
        } else if (conv.hasLeapMonthInSameMonth) {
          warnings.add(
            '[음력·윤달 경계 확인] 음력 $year년 $month월 $effLunarDay일 → 양력 $sYear년 $sMonth월 $sDay일(평달 기준)로 변환했습니다. $year년은 윤$month월이 존재하는 해이므로 윤달 출생이시라면 STEP 1에서 [음력(윤달)]을 선택해 주세요.',
          );
        } else {
          warnings.add(
            '[음력→양력 자동 변환 완료] 음력 $year년 $month월 $effLunarDay일 → 양력 $sYear년 $sMonth월 $sDay일로 자동 변환하여 계산했습니다.',
          );
        }
      } else {
        warnings.add(
          '[음력 입력 주의] 음력 변환 범위(1920~2035년) 밖의 날짜입니다. STEP 2에서 만세력 글자를 직접 확인·수정해 주세요.',
        );
      }
    }

    // 1) 기본 일시 및 서머타임/진태양시(역사적 표준자오선 127.5°E/135.0°E 포함) 보정
    final rawDt = DateTime(sYear, sMonth, sDay, hour ?? 12, minute ?? 0);
    final dstDt = hourUnknown ? rawDt : applyDstCorrection(rawDt);
    // 절기 판정(연주·월주·대운수)용 시각: 태어난 '순간'을 절입 시각표와 같은 기준(UTC+9)으로 맞춘 시각.
    // - 절입은 전국 어디서나 같은 순간에 일어나므로, 태어난 곳 경도 보정은 여기에 쓰지 않는다
    //   (경도 보정은 일주·시주에만 쓴다).
    // - 1908~1911년·1954.3.21~1961.8.9 출생은 당시 시계가 UTC+8:30이었으므로 30분을 더해 UTC+9로 맞춘다.
    final termDt = hourUnknown
        ? rawDt
        : dstDt.add(Duration(
            minutes:
                ((koreaMeridian - standardMeridianForDate(dstDt)) * 4).round(),
          ));
    DateTime solarDt = dstDt;
    if (!hourUnknown && applyLocalTime) {
      final offset = trueSolarOffsetMinutes(placeName, birthDate: dstDt);
      solarDt = dstDt.add(Duration(minutes: offset.round()));
      if (findBirthPlace(placeName) == null) {
        warnings.add('출생지를 고르지 않아 서울 기준으로 태어난 시간을 보정했어요. 다른 지역에서 태어났다면 출생지를 골라 주세요.');
      }
    }

    if (!hourUnknown && isDst(rawDt)) {
      warnings.add(
        '[서머타임 1시간 자동 보정] 대한민국 서머타임 시행 기간 출생으로 1시간을 차감하여 계산했습니다.',
      );
    }
    if (!hourUnknown) {
      final dstNote = dstTransitionNote(rawDt);
      if (dstNote != null) warnings.add(dstNote);
    }

    // K05/K08 절입 시각 전후 24시간(또는 시간 미상일 때 해당 날짜 가능한 KST 구간 내 절입 여부) 경계 점검
    int earliestShift = 0;
    int latestShift = 0;
    if (hourUnknown) {
      final samples = [
        DateTime(sYear, sMonth, sDay, 0, 0),
        DateTime(sYear, sMonth, sDay, 12, 0),
        DateTime(sYear, sMonth, sDay, 23, 59),
      ];
      final shifts = samples.map((t) {
        final dtAfterDst = applyDstCorrection(t);
        final mShift =
            ((koreaMeridian - standardMeridianForDate(dtAfterDst)) * 4).round();
        return dtAfterDst.difference(t).inMinutes + mShift;
      }).toList();
      earliestShift = shifts.reduce((a, b) => a < b ? a : b);
      latestShift = shifts.reduce((a, b) => a > b ? a : b);
    }
    final termWarn = SolarTerms.checkTermBoundaryWarning(
      termDt.year,
      termDt.month,
      termDt.day,
      hour: hourUnknown ? null : termDt.hour,
      minute: hourUnknown ? null : termDt.minute,
      earliestShiftMinutes: earliestShift,
      latestShiftMinutes: latestShift,
    );
    if (termWarn != null) {
      warnings.add('[절기 경계] $termWarn');
    }

    // 2) 일주(日柱) 및 자정/자시(23:00~01:00) 경계 정합성 처리
    // - 1908~1911년·1954~1961년(UTC+8:30) 동부 지역(+보정)으로 진태양시가 자정을 넘어 다음날 조자시로 진입한 경우:
    //   일주 날짜도 반드시 다음날(solarDt)을 따라야 일주와 시주가 분리되지 않는다.
    // - 서머타임(-1h)이나 진태양시 보정으로 실제 태양시가 전날 22:59 이전(해시 등)으로 넘어간 경우:
    //   일주 날짜도 반드시 보정된 날짜(solarDt)를 따라야 일주와 시주가 분리되지 않는다.
    // - 실제 태양시가 23:00~23:59(자시)인 경우:
    //   • 표준시(dstDt)가 이미 자정(00:00) 이후(예: 00:15 KST -> 진태양시 전날 23:43)이면 조자시(朝子時)이므로 당일(dstDt) 일주를 사용한다.
    //   • 표준시(dstDt)가 자정 이전(예: 23:40 KST -> 진태양시 당일 23:08)이면 야자시/정자시 경계 구간이다.
    int dayYear = sYear;
    int dayMonth = sMonth;
    int dayDay = sDay;
    bool crossedToNextDay = false;

    if (!hourUnknown) {
      final solarDateOnly = DateTime(solarDt.year, solarDt.month, solarDt.day);
      final dstDateOnly = DateTime(dstDt.year, dstDt.month, dstDt.day);
      if (solarDateOnly.isAfter(dstDateOnly)) {
        dayYear = solarDt.year;
        dayMonth = solarDt.month;
        dayDay = solarDt.day;
        crossedToNextDay = true;
      } else if (solarDt.hour < 23 && solarDateOnly.isBefore(dstDateOnly)) {
        // 진태양시 보정 후 전날 해시(21:00~22:59) 이전으로 넘어간 경우
        dayYear = solarDt.year;
        dayMonth = solarDt.month;
        dayDay = solarDt.day;
      } else {
        // 서머타임 보정만으로도 자정 이전으로 넘어간 경우(예: 00:30 DST -> 전날 23:30) dstDt 날짜를 따른다
        dayYear = dstDt.year;
        dayMonth = dstDt.month;
        dayDay = dstDt.day;
      }
    }

    final daysDiff =
        DateTime.utc(dayYear, dayMonth, dayDay).difference(_refDateUtc).inDays;
    final dayIdx = ((_refDayIndex + daysDiff) % 60 + 60) % 60;
    final dayStem = heavenlyStems[dayIdx % 10];
    final dayBranch = earthlyBranches[dayIdx % 12];

    // 3) 년주(年柱) & 4) 월주(月柱): 정밀 절입 시각(입춘·12절기 시·분) 기준 산출
    // 절입 시각표(UTC+9)와 같은 기준인 termDt로 비교한다. (경도 보정 시각 solarDt를 쓰면
    // 절입 직후 수십 분 안에 태어난 사람의 월주·연주가 전 달·전 해로 잘못 판정된다.)
    final effYear = hourUnknown ? sYear : termDt.year;
    final effMonth = hourUnknown ? sMonth : termDt.month;
    final effDay = hourUnknown ? sDay : termDt.day;
    final effHour = hourUnknown ? 12 : termDt.hour;
    final effMin = hourUnknown ? 0 : termDt.minute;

    final monthBr = SolarTerms.monthBranchIndex(
      effYear,
      effMonth,
      effDay,
      hour: effHour,
      minute: effMin,
    );
    final beforeIpchun = SolarTerms.isBeforeIpchun(
      effYear,
      effMonth,
      effDay,
      hour: effHour,
      minute: effMin,
    );
    final sajuYear = beforeIpchun ? (effYear - 1) : effYear;

    // 1864년이 갑자년(년간지 index 0). (year-4)%60 공식 사용.
    final yearIdx = ((sajuYear - 4) % 60 + 60) % 60;
    final yearStem = heavenlyStems[yearIdx % 10];
    final yearBranch = earthlyBranches[yearIdx % 12];

    final monthBranchStr = SolarTerms.monthBranchOrder[monthBr];
    final monthStem = _monthStem(yearStem, monthBr);

    // 5) 시주(時柱): 시지(2시간 단위) + 시두법(일간 기준, K01)
    String? hourStem;
    String? hourBranchStr;
    if (!hourUnknown) {
      final rawHourBrIdx = _hourBranchIndex(dstDt.hour);
      final corrHourBrIdx = _hourBranchIndex(solarDt.hour);
      hourBranchStr = earthlyBranches[corrHourBrIdx];

      // 자정 이전 밤 자시(진태양시 23:00~23:59 이면서 dstDt가 23시대인 야자시 구간):
      // 야자시법에서는 일주는 당일(dayStem)을 유지하되 시주 천간은 다음날 일간(nextDayStem)의 시두법을 적용하고,
      // 정자시법에서는 일주와 시주 모두 다음날 일주(nextDayPillar) 기준으로 넘어간다.
      final isNightJasiBeforeMidnight =
          solarDt.hour == 23 && dstDt.hour == 23;
      if (isNightJasiBeforeMidnight) {
        final nextDayIdx = (dayIdx + 1) % 60;
        final nextDayStem = heavenlyStems[nextDayIdx % 10];
        final nextDayPillar = ganzhiFromIndex(nextDayIdx);
        // 야자시 표준 시두법(익일 일간 기준 자시 천간) 적용
        hourStem = _hourStem(nextDayStem, corrHourBrIdx);
        final yajaHourPillar = hourStem + hourBranchStr;
        final sameDayHourPillar =
            _hourStem(dayStem, corrHourBrIdx) + hourBranchStr;
        warnings.add(
          '[야자시·정자시 경계] 밤 23시~24시 자시 출생입니다. 야자시 기준(${dayStem + dayBranch}일 $yajaHourPillar시)으로 계산되었으며, 정자시(23시 일주 변경) 기준으로는 [${nextDayPillar}일 $yajaHourPillar시], 당일 시두법 기준으로는 [${dayStem + dayBranch}일 $sameDayHourPillar시]가 됩니다. 사용하시는 만세력 기준에 맞춰 STEP 2에서 직접 수정할 수 있습니다.',
        );
      } else {
        hourStem = _hourStem(dayStem, corrHourBrIdx);
        if (crossedToNextDay) {
          final hh = solarDt.hour.toString().padLeft(2, '0');
          final mm = solarDt.minute.toString().padLeft(2, '0');
          warnings.add(
            '[자정 경계(+보정)] 진태양시 보정 후 자정을 넘어 다음날(${solarDt.month}월 ${solarDt.day}일 $hh:$mm) 조자시(${dayStem + dayBranch}일 ${hourStem + hourBranchStr}시)로 확정되었습니다.',
          );
        } else if (dstDt.hour == 0 && solarDt.hour == 23) {
          warnings.add(
            '[조자시(00:00~00:31) 확인] 자정(00:00) 이후 출생으로 진태양시 보정 후에도 당일 조자시(${dayStem + dayBranch}일 ${hourStem + hourBranchStr}시)로 확정되었습니다.',
          );
        }
      }

      // K05/K08 시지 경계(보정 전후 시지 변동) 점검
      if (rawHourBrIdx != corrHourBrIdx) {
        final rawStemBase = (dstDt.hour == 23 && !crossedToNextDay)
            ? heavenlyStems[((dayIdx + 1) % 60) % 10]
            : dayStem;
        final rawPillar =
            _hourStem(rawStemBase, rawHourBrIdx) + earthlyBranches[rawHourBrIdx];
        final corrPillar = hourStem + hourBranchStr;
        final shiftMin = solarDt.difference(dstDt).inMinutes.abs();
        warnings.add(
          '[시지 경계] 출생시각이 시지 경계 $shiftMin분 이내여서 표준시($rawPillar시)와 진태양시 보정($corrPillar시) 간 시주가 다릅니다.',
        );
      }
    }

    // 6) 대운(大運) 산출 (K04 순역행 공식 + 정밀 절입 시각 간격)
    final daeunText = buildDaeunSummary(
      yearStem: yearStem,
      monthPillar: monthStem + monthBranchStr,
      gender: gender,
      birthYear: effYear,
      birthMonth: effMonth,
      birthDay: effDay,
      birthHour: effHour,
      birthMinute: effMin,
      // 나이는 절기 판정 시각(termDt)이 아니라 실제 양력 생일로 센다.
      // (1954~61년 12월 31일 밤 출생은 termDt가 다음 해로 넘어갈 수 있다)
      ageBirthYear: sYear,
      ageBirthMonth: sMonth,
      ageBirthDay: sDay,
    );

    final yPillar = yearStem + yearBranch;
    final mPillar = monthStem + monthBranchStr;
    final dPillar = dayStem + dayBranch;
    final hPillar = hourUnknown ? null : (hourStem! + hourBranchStr!);

    return SajuResult(
      yearPillar: yPillar,
      monthPillar: mPillar,
      dayPillar: dPillar,
      hourPillar: hPillar,
      dayMaster: dayStem,
      hourUnknown: hourUnknown,
      yearPillarHanja: pillarToHanja(yPillar),
      monthPillarHanja: pillarToHanja(mPillar),
      dayPillarHanja: pillarToHanja(dPillar),
      hourPillarHanja: hPillar == null ? null : pillarToHanja(hPillar),
      daeunSummary: daeunText,
      boundaryWarnings: warnings,
    );
  }

  /// STEP 2에서 사용자가 직접 사주 8글자를 수정했을 때 대운(daeunSummary)과 K01/K02 정합성을 즉시 재계산
  static SajuResult recalculateWithManualPillars({
    required String yearPillar,
    required String monthPillar,
    required String dayPillar,
    String? hourPillar,
    required String gender,
    DateTime? birthDate,
    int? birthHour,
    int? birthMinute,
    String calendarType = 'solar',
  }) {
    final yp = yearPillar.trim();
    final mp = monthPillar.trim();
    final dp = dayPillar.trim();
    final hp = (hourPillar == null || hourPillar.trim().isEmpty)
        ? null
        : hourPillar.trim();
    final dm = dp.isNotEmpty ? dp[0] : '';

    // 음력 생일인 경우 양력으로 먼저 변환하고, 출생시각이 있으면 DST+표준자오선 보정한 termDt로 대운수 계산
    final solarBirth = birthDate != null
        ? resolveSolarBirthDate(birthDate, calendarType)
        : DateTime(1995, 6, 15);
    final rawDt = DateTime(
      solarBirth.year,
      solarBirth.month,
      solarBirth.day,
      birthHour ?? 12,
      birthMinute ?? 0,
    );
    final dstDt = birthHour == null ? rawDt : applyDstCorrection(rawDt);
    final termDt = birthHour == null
        ? rawDt
        : dstDt.add(Duration(
            minutes:
                ((koreaMeridian - standardMeridianForDate(dstDt)) * 4).round(),
          ));

    final daeun = (yp.isNotEmpty && mp.length >= 2)
        ? buildDaeunSummary(
            yearStem: yp[0],
            monthPillar: mp,
            gender: gender,
            birthYear: termDt.year,
            birthMonth: termDt.month,
            birthDay: termDt.day,
            birthHour: termDt.hour,
            birthMinute: termDt.minute,
            ageBirthYear: solarBirth.year,
            ageBirthMonth: solarBirth.month,
            ageBirthDay: solarBirth.day,
          )
        : '';

    final manualWarnings = <String>[
      '[직접 수정 완료] 입력하신 사주 글자를 최우선 기준으로 적용했습니다.',
    ];

    // K02(월두법) 및 K01(시두법) 간지 조합 정합성 참고 안내
    if (yp.length >= 2 && mp.length >= 2 && heavenlyStems.contains(yp[0])) {
      final mBrIdx = SolarTerms.monthBranchOrder.indexOf(mp[1]);
      if (mBrIdx >= 0) {
        final expectedMStem = _monthStem(yp[0], mBrIdx);
        if (expectedMStem != mp[0]) {
          manualWarnings.add(
            '[월주 참고] 입력하신 년간(${yp[0]}) 기준 ${mp[1]}월의 표준 월주는 "$expectedMStem${mp[1]}"이나, 사용자 수동 확정값("$mp")을 우선 적용합니다.',
          );
        }
      }
    }
    if (dp.length >= 2 &&
        hp != null &&
        hp.length >= 2 &&
        heavenlyStems.contains(dp[0])) {
      final hBrIdx = earthlyBranches.indexOf(hp[1]);
      if (hBrIdx >= 0) {
        final expectedHStem = _hourStem(dp[0], hBrIdx);
        if (hBrIdx == 0) {
          final nextDayStem =
              heavenlyStems[(heavenlyStems.indexOf(dp[0]) + 1) % 10];
          final expectedNightStem = _hourStem(nextDayStem, 0);
          if (hp[0] != expectedHStem && hp[0] != expectedNightStem) {
            manualWarnings.add(
              '[시주 참고] 입력하신 일간(${dp[0]}) 기준 자시(子時)의 표준 시주는 조자시 "$expectedHStem자" 또는 야자시 "$expectedNightStem자"이나, 사용자 수동 확정값("$hp")을 우선 적용합니다.',
            );
          }
        } else if (expectedHStem != hp[0]) {
          manualWarnings.add(
            '[시주 참고] 입력하신 일간(${dp[0]}) 기준 ${hp[1]}시의 표준 시주는 "$expectedHStem${hp[1]}"이나, 사용자 수동 확정값("$hp")을 우선 적용합니다.',
          );
        }
      }
    }

    return SajuResult(
      yearPillar: yp,
      monthPillar: mp,
      dayPillar: dp,
      hourPillar: hp,
      dayMaster: dm,
      hourUnknown: hp == null,
      yearPillarHanja: pillarToHanja(yp),
      monthPillarHanja: pillarToHanja(mp),
      dayPillarHanja: pillarToHanja(dp),
      hourPillarHanja: hp == null ? null : pillarToHanja(hp),
      daeunSummary: daeun,
      boundaryWarnings: manualWarnings,
    );
  }

  /// K04 대운 방향 및 10년 대운 리스트 생성 (현재 나이 및 현재 해당 대운 핀포인트 표시)
  /// 양년(갑·병·무·경·임) 남 / 음년(을·정·기·신·계) 여 → 순행
  /// 음년 남 / 양년 여 → 역행
  static String buildDaeunSummary({
    required String yearStem,
    required String monthPillar,
    required String gender,
    required int birthYear,
    required int birthMonth,
    required int birthDay,
    int birthHour = 12,
    int birthMinute = 0,
    int? ageBirthYear,
    int? ageBirthMonth,
    int? ageBirthDay,
  }) {
    final isYangYear = stemYang[yearStem] ?? true;
    final isMale = gender == 'male';
    final forward = (isYangYear && isMale) || (!isYangYear && !isMale);
    final dirLabel = forward ? '순행' : '역행';

    final mIdx = ganzhiIndexOf(monthPillar);
    if (mIdx < 0) return '';

    final startAge = SolarTerms.estimateDaeunAge(
      year: birthYear,
      month: birthMonth,
      day: birthDay,
      hour: birthHour,
      minute: birthMinute,
      forward: forward,
    );

    final kst = nowKst();
    final currentYear = kst.year;
    final aY = ageBirthYear ?? birthYear;
    final aM = ageBirthMonth ?? birthMonth;
    final aD = ageBirthDay ?? birthDay;
    final beforeBirthday =
        kst.month < aM || (kst.month == aM && kst.day < aD);
    final manAge = (currentYear - aY - (beforeBirthday ? 1 : 0)).clamp(0, 120);
    final koreanAge = (currentYear - aY + 1).clamp(1, 120);

    String currentDaeunTag = '';
    final pillars = <String>[];
    for (int i = 1; i <= 12; i++) {
      final step = forward ? (mIdx + i) : (mIdx - i);
      final p = ganzhiFromIndex(step);
      final hanja = ganzhiHanjaFromIndex(step);
      final aStart = startAge + (i - 1) * 10;
      final aEnd = aStart + 9;
      // 한국 명리 표준 대운수는 연 나이(세는나이, koreanAge) 기준이므로 koreanAge 단일 기준으로 판정하여
      // 대운 전환 연도(koreanAge == aStart)에 이전 대운이 잘못 선택되는 Off-by-One 버그를 방지한다.
      final isCurrent = koreanAge >= aStart && koreanAge <= aEnd;
      if (isCurrent && currentDaeunTag.isEmpty) {
        final transitionNote = (koreanAge == aStart) ? '·올해 대운 전환기' : '·현재';
        currentDaeunTag = '$p($hanja)[$aStart~$aEnd세$transitionNote]';
        pillars.add('★$p($hanja)[$aStart~$aEnd세$transitionNote]');
      } else {
        pillars.add('$p($hanja)[$aStart~$aEnd세]');
      }
    }
    final activeDesc = currentDaeunTag.isNotEmpty
        ? currentDaeunTag
        : (koreanAge < startAge ? '초년 대운 진입 전' : '고령 대운 구간');
    return '$dirLabel (대운수 $startAge | $currentYear년 현재 만 $manAge세·연 $koreanAge세 → 현재 대운: $activeDesc): ${pillars.join(' → ')}';
  }

  /// 오호둔(K02 월두법): 년간에 따라 인월(寅月)의 월간이 정해지고 순행.
  static String _monthStem(String yearStem, int monthBranchIdx) {
    const startStemByYear = {
      '갑': '병', '기': '병',
      '을': '무', '경': '무',
      '병': '경', '신': '경',
      '정': '임', '임': '임',
      '무': '갑', '계': '갑',
    };
    final startStem = startStemByYear[yearStem]!;
    final startIdx = heavenlyStems.indexOf(startStem);
    final idx = (startIdx + monthBranchIdx) % 10;
    return heavenlyStems[idx];
  }

  /// 시지 인덱스: 23~01시=자(0), 01~03=축(1) ... 2시간 단위 (K01).
  static int _hourBranchIndex(int hour) {
    return (((hour + 1) ~/ 2) % 12);
  }

  /// 시두법(K01): 일간에 따라 자시(子時)의 시간(時干)이 정해지고 순행.
  static String _hourStem(String dayStem, int hourBranchIdx) {
    const startStemByDay = {
      '갑': '갑', '기': '갑',
      '을': '병', '경': '병',
      '병': '무', '신': '무',
      '정': '경', '임': '경',
      '무': '임', '계': '임',
    };
    final startStem = startStemByDay[dayStem]!;
    final startIdx = heavenlyStems.indexOf(startStem);
    final idx = (startIdx + hourBranchIdx) % 10;
    return heavenlyStems[idx];
  }
}
