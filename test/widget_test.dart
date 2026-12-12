import 'package:flutter_test/flutter_test.dart';

import 'package:fate_report/main.dart';
import 'package:fate_report/content/copy.dart';
import 'package:fate_report/manseryeok/saju_calculator.dart';
import 'package:fate_report/manseryeok/saju_explainer.dart';
import 'package:fate_report/manseryeok/solar_terms.dart';
import 'package:fate_report/manseryeok/lunar_converter.dart';
import 'package:fate_report/manseryeok/birth_place.dart';
import 'package:fate_report/compat/compat_engine.dart';
import 'package:fate_report/models/models.dart';
import 'package:fate_report/services/prompt_builder.dart';
import 'package:fate_report/services/mock_data.dart';

void main() {
  test('만세력 일주 기준일 검산 (1900-01-01=갑술, 2000-01-01=무오, 2026-11-16=갑오)', () {
    final s1900 = SajuCalculator.calculate(year: 1900, month: 1, day: 1);
    expect(s1900.dayPillar, '갑술');

    final s2000 = SajuCalculator.calculate(year: 2000, month: 1, day: 1);
    expect(s2000.dayPillar, '무오');

    final s2026 = SajuCalculator.calculate(year: 2026, month: 11, day: 16);
    expect(s2026.dayPillar, '갑오');
    expect(s2026.yearPillar, '병오');
  });

  test('정밀 24절기 절입 시각 검산 (2025 입춘 2/3, 2026 입춘 당일 시간 경계, 2026 경칩 3/5)', () {
    // 2025년 입춘은 2월 3일 밤 11시경이므로 2025-02-03은 절입일이 3일이어야 함
    final ipchun2025 = SolarTerms.entryTimeKst(2025, 0);
    expect(ipchun2025.month, 2);
    expect(ipchun2025.day, 3);

    // 2026년 2월 4일 입춘 시각(약 05:00 KST) 전후 출생자의 년주·월주 분기 검증
    final beforeIpchun2026 = SajuCalculator.calculate(
      year: 2026,
      month: 2,
      day: 4,
      hour: 2,
      minute: 30,
      applyLocalTime: false,
    );
    expect(beforeIpchun2026.yearPillar, '을사');
    expect(beforeIpchun2026.monthPillar, '기축');

    final afterIpchun2026 = SajuCalculator.calculate(
      year: 2026,
      month: 2,
      day: 4,
      hour: 6,
      minute: 30,
      applyLocalTime: false,
    );
    expect(afterIpchun2026.yearPillar, '병오');
    expect(afterIpchun2026.monthPillar, '경인');

    // 2026년 경칩은 3월 5일 밤 11시경이므로 3월 5일 절입일 확인
    final gyeongchip2026 = SolarTerms.entryTimeKst(2026, 1);
    expect(gyeongchip2026.month, 3);
    expect(gyeongchip2026.day, 5);
  });

  test('한국 표준 음력 평달·윤달(1987·1995·2012·2017) 및 자정 경계 일주·시주 정합성 검산', () {
    final reg1995 = LunarConverter.toSolar(1995, 8, 15, isLeapMonth: false);
    expect(reg1995?.solarDate, DateTime(1995, 9, 9));

    final leap1995 = LunarConverter.toSolar(1995, 8, 15, isLeapMonth: true);
    expect(leap1995?.solarDate, DateTime(1995, 10, 9));

    // 한국 표준(KST) 음력 기준: 1987-07-01(초하루 8/24), 2012-03-01윤(4/21), 2017-05-01윤(6/24)
    expect(LunarConverter.toSolar(1987, 7, 1)?.solarDate, DateTime(1987, 8, 24));
    expect(
      LunarConverter.toSolar(2012, 3, 1, isLeapMonth: true)?.solarDate,
      DateTime(2012, 4, 21),
    );
    expect(
      LunarConverter.toSolar(2017, 5, 1, isLeapMonth: true)?.solarDate,
      DateTime(2017, 6, 24),
    );

    // 1988년 서머타임 기간 새벽 00:20 서울 출생 -> 보정 후 전날(7/14) 22:48 해시(경오일 정해시)
    final dstMidnight = SajuCalculator.calculate(
      year: 1988,
      month: 7,
      day: 15,
      hour: 0,
      minute: 20,
      placeName: '서울',
      applyLocalTime: true,
    );
    expect(dstMidnight.dayPillar, '경오');
    expect(dstMidnight.hourPillar, '정해');

    // 1958년(UTC+8:30) 부산(+6분) 23:55 출생 -> 진태양시 다음날 00:01 조자시(일주도 다음날로 이동)
    final posMidnight = SajuCalculator.calculate(
      year: 1958,
      month: 5,
      day: 1,
      hour: 23,
      minute: 55,
      placeName: '부산',
      applyLocalTime: true,
    );
    final nextDayNoon = SajuCalculator.calculate(
      year: 1958,
      month: 5,
      day: 2,
      hour: 12,
      minute: 0,
      applyLocalTime: false,
    );
    expect(posMidnight.dayPillar, nextDayNoon.dayPillar);
    expect(posMidnight.hourPillar?[1], '자');

    // 고령(85세 이상) 대운이 '초년 대운 진입 전'으로 오표기되지 않는지 검증
    final elder = SajuCalculator.calculate(
      year: 1938,
      month: 5,
      day: 10,
      gender: 'male',
    );
    expect(elder.daeunSummary.contains('초년 대운 진입 전'), false);
    expect(elder.daeunSummary.contains('★'), true);
  });

  test('K07-R3 궁합 정량 채점 엔진(64/54 신호등, -4~+4 시주) 및 JEV 코드 사후 검증기 검산', () {
    final me = SajuCalculator.calculate(
      year: 2000,
      month: 1,
      day: 1, // 기묘년 병자월 무오일
      gender: 'male',
    );
    final partner = SajuCalculator.calculate(
      year: 2026,
      month: 11,
      day: 16, // 병오년 기해월 갑오일
      gender: 'female',
    );
    final comp = CompatEngine.compute(
      me: me,
      partner: partner,
      calendarClear: true,
    );
    expect(comp.compatibilityAvailable, true);
    expect(comp.detailedScores['A. 관계의 중심축'], 20); // 오-오 자형 예외(-5)

    // 시간 미상 사용자일 때 AI가 HIGH를 뱉어도 JevHarnessValidator가 MEDIUM(partial)으로 강제 클램핑하는지 검증
    final u = UserProfile(birthTimeUnknown: true);
    final res = AnalysisResult.fromJson({
      'confidenceLevel': 'HIGH',
      'resultTitle': '테스트',
      'keyPoint': '핵심',
      'briefingBody': '올해 2024년(갑진년) 흐름은 좋습니다.',
      'resultSummary': '요약',
      'auditFooter': '[적용 기준: K04, K09 | 확신도: HIGH (높음)]',
    }, user: u);
    expect(res.confidenceStatus, ConfidenceStatus.partial);
    expect(res.auditFooter.contains('MEDIUM(보통)'), true);
    expect(res.auditFooter.contains('(높음)'), false);
    expect(res.briefingBody.contains('2024년'), false);
    expect(res.briefingBody.contains('갑진년'), false);
  });

  test('PromptBuilder 자유 질문 과녁 타격, 입춘 전 시점 분리 및 K01~K10 마스터 엔진 검증', () {
    final sys = PromptBuilder.systemInstruction();
    expect(sys.contains('[K01]'), true);
    expect(sys.contains('[K07-R3]'), true);
    expect(sys.contains('[K09]'), true);
    expect(sys.contains('[K10]'), true);

    // 2027-01-15(입춘 전) 시점 락이 '2027년 병오(丙午)년'으로 연도와 간지를 혼동하지 않는지 검증
    final preIpchunLock = PromptBuilder.buildTemporalLockBlock(
      now: DateTime(2027, 1, 15, 12, 0),
    );
    expect(preIpchunLock.contains('2027년 병오(丙午)년'), false);
    expect(preIpchunLock.contains('입춘 전'), true);

    // 2026-12-12(연말) 시점 락이 지나간 달(1~11월) 추천 금지 및 2027년 중심 안내를 포함하는지 검증
    final yearEndLock = PromptBuilder.buildTemporalLockBlock(
      now: DateTime(2026, 12, 12, 16, 0),
    );
    expect(yearEndLock.contains('이미 지나간 과거'), true);
    expect(yearEndLock.contains('다가오는 2027년'), true);

    // 2027년 입춘 이후(2027-03-01) '올해 2026년(병오년)' 환각 + 백틱/삼중별표 + 괄호 한자용어 자동 정제 검증
    final cleaned2027 = JevHarnessValidator.sanitizeText(
      '지민님(무토 일간)은 올해 2026년(병오년) 11월(해월)에 ***핵심*** `일간` 화(火) 흐름을 보세요.',
      now: DateTime(2027, 3, 1, 12, 0),
    );
    expect(cleaned2027.contains('2026년'), false);
    expect(cleaned2027.contains('병오년'), false);
    expect(cleaned2027.contains('`'), false);
    expect(cleaned2027.contains('***'), false);
    expect(cleaned2027.contains('무토 일간'), false);
    expect(cleaned2027.contains('해월'), false);
    expect(cleaned2027.contains('(火)'), false);

    final user = UserProfile(
      userName: '지민',
      birthDate: DateTime(1995, 5, 15),
    );
    user.applySaju(
      SajuCalculator.calculate(year: 1995, month: 5, day: 15, hour: 14, minute: 30),
    );
    final prompt = PromptBuilder.buildGeneral(
      user: user,
      category: AnalysisCategory.basic,
      userQuestion: '올해 10월에 이직해도 될까요?',
    );
    expect(prompt.contains('0순위 절대 타겟 과녁'), true);
    expect(prompt.contains('이직·직장 도메인 급소 조준'), true);
    expect(prompt.contains('questionCorePoint'), true);
    expect(prompt.contains('골드 밑줄'), true);

    // 질문 없이 카테고리만 선택했을 때도 카테고리별 맞춤 초점 및 밑줄 강조 규칙이 작동하는지 검증
    final patternPrompt = PromptBuilder.buildGeneral(
      user: user,
      category: AnalysisCategory.pattern,
      userQuestion: '',
    );
    expect(patternPrompt.contains('반복 패턴 · 일 · 돈 · 관계 핵심 초점'), true);
    expect(patternPrompt.contains('핵심 밑줄 강조 규칙'), true);

    // 일상 단어('생각', '먼저', '좋아')가 포함된 재물 질문이 연애 속마음 모드로 오작동하지 않는지 검증
    final moneyWithCommonWords = PromptBuilder.buildGeneral(
      user: user,
      category: AnalysisCategory.pattern,
      userQuestion: '요즘 생각이 많고 돈이 안 모이는데 뭘 먼저 하면 좋아요?',
    );
    expect(moneyWithCommonWords.contains('재물·투자·창업 도메인 급소 조준'), true);
    expect(moneyWithCommonWords.contains('연애 속마음·연락·재회 도메인 급소 조준'), false);

    // 결과 화면 2단 타이밍 스냅샷 및 두 사람 관계 타이밍 스냅샷 정량 산출 검증
    final snap = user.toSaju().buildTimingSnapshot(now: DateTime(2026, 12, 13));
    expect(snap.coreWeaponLabel.isNotEmpty, true);
    expect(snap.missingAreaLabel.isNotEmpty, true);
    expect(snap.goodMonths.isNotEmpty, true);

    final partnerSaju = SajuCalculator.calculate(
      year: 1994,
      month: 4,
      day: 12,
      hour: 10,
      minute: 15,
    );
    final coupleSnap = user
        .toSaju()
        .buildCoupleTimingSnapshot(partnerSaju, now: DateTime(2026, 12, 13));
    expect(coupleSnap.myCoreLabel.isNotEmpty, true);
    expect(coupleSnap.partnerCoreLabel.isNotEmpty, true);
    expect(coupleSnap.goodMonths.isNotEmpty, true);

    final mockRes = MockData.general(
      user: user,
      category: AnalysisCategory.basic,
      userQuestion: '올해 10월에 이직해도 될까요?',
    );
    expect(mockRes.briefingBody.isNotEmpty, true);
    expect(const FateReportApp(), isA<FateReportApp>());
  });

  test('출생지역 전국 161개 시·군 경도표·복합어/자치구/구지명 검색·진태양시 보정 검산', () {
    expect(birthPlaces.length, 161);
    final uniqueNames = birthPlaces.map((p) => p.name).toSet();
    expect(uniqueNames.length, birthPlaces.length);

    for (final p in birthPlaces) {
      expect(p.longitude, inInclusiveRange(124.5, 131.5));
      expect(birthPlaceGroups.contains(p.group), true);
    }

    // 기존 16개 도시 100% 하위 호환 및 접미사·복합어·자치구·구지명·동명 구분 검증
    expect(findBirthPlace('서울')?.longitude, closeTo(126.978, 0.001));
    expect(findBirthPlace('수원시')?.name, '수원');
    expect(findBirthPlace('양구')?.name, '양구');
    expect(findBirthPlace('양구군')?.name, '양구');
    expect(findBirthPlace('경기 광주')?.region, '경기');
    expect(findBirthPlace('강원 고성')?.region, '강원');
    expect(findBirthPlace('경남 고성')?.region, '경남');
    expect(findBirthPlace('분당')?.name, '성남');
    expect(findBirthPlace('마산')?.name, '창원');
    expect(findBirthPlace('성남')?.matchesQuery('판교'), true);

    // 신규 복합어·도명 전체·자치구·구지명 검색 검증
    expect(findBirthPlace('경기도 용인시')?.name, '용인');
    expect(findBirthPlace('서울 강남구')?.name, '서울');
    expect(findBirthPlace('해운대구')?.name, '부산');
    expect(findBirthPlace('여천')?.name, '여수');
    expect(findBirthPlace('삼천포')?.name, '사천');
    expect(findBirthPlace('충청남도 천안')?.name, '천안');
    expect(findBirthPlace('용인')?.matchesQuery('경기도 용인시'), true);

    // 동서 경도차에 따른 진태양시 보정 순서 검증 (울릉 > 포항 > 서울 > 신안)
    final ulleung = trueSolarOffsetMinutes('울릉');
    final pohang = trueSolarOffsetMinutes('포항');
    final seoul = trueSolarOffsetMinutes('서울');
    final sinan = trueSolarOffsetMinutes('신안');
    expect(ulleung, greaterThan(pohang));
    expect(pohang, greaterThan(seoul));
    expect(seoul, greaterThan(sinan));
  });

  test('STEP 2 초보자 명식 해설 엔진·4주 8글자 오행 교정·12시진 프리뷰 검산', () {
    final fullSaju = SajuCalculator.recalculateWithManualPillars(
      yearPillar: '임오',
      monthPillar: '계축',
      dayPillar: '무술',
      hourPillar: '경신',
      gender: 'male',
      birthDate: DateTime(2003, 1, 15),
    );
    // K07-R3용 6글자 분포는 그대로 유지하고, 화면 표시용은 시주(경신 금2) 포함 8글자 반영
    expect(fullSaju.sixCharElements['금'], 0);
    expect(fullSaju.displayElements, {'목': 0, '화': 1, '토': 3, '금': 2, '수': 2});
    expect(fullSaju.displayElementCharCount, 8);

    final easy = SajuExplainer.explain(fullSaju, userName: '주용욱');
    expect(easy.dayMasterBadge.contains('무토'), true);
    expect(easy.dayMasterStory.startsWith('주용욱님은'), true);
    expect(easy.elementScopeLabel, '4주 8글자 기준');
    expect(easy.elementStory.contains('흙(토) 기운(3개)'), true);
    expect(easy.elementStory.contains('나무(목)'), true);
    expect(easy.currentDaeunBadge, isNotNull);
    expect(easy.daeunTimeline.isNotEmpty, true);

    // 시간 미상일 때는 3주 6글자 기준 자동 전환 검증
    final noHourSaju = SajuCalculator.calculate(
      year: 2003,
      month: 1,
      day: 15,
      gender: 'male',
    );
    expect(noHourSaju.displayElementCharCount, 6);
    expect(
      SajuExplainer.explain(noHourSaju).elementScopeLabel.contains('3주 6글자'),
      true,
    );

    // 12시진 및 진태양시 자정 경계 프리뷰 검증 (00:15 서울 = 조자시, 23:45 서울 = 야자시)
    final afternoon = SajuExplainer.describeSijin(
      hour24: 16,
      minute: 20,
      placeName: '서울',
      applyLocalTime: true,
    );
    expect(afternoon.sijinLabel, '신시(申時)');
    expect(afternoon.adjustedTimeText, '15:48');
    expect(afternoon.crossedToPrevDay, false);

    final joJasi = SajuExplainer.describeSijin(
      hour24: 0,
      minute: 15,
      placeName: '서울',
      applyLocalTime: true,
    );
    expect(joJasi.crossedToPrevDay, true);
    expect(joJasi.sijinLabel, '조자시(早子時)');

    final yaJasi = SajuExplainer.describeSijin(
      hour24: 23,
      minute: 45,
      placeName: '서울',
      applyLocalTime: true,
    );
    expect(yaJasi.crossedToPrevDay, false);
    expect(yaJasi.sijinLabel, '야자시(夜子時)');
  });
}
