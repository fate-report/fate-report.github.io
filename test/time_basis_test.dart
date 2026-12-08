// 시간 기준 회귀 테스트 (2026-12-07)
// - 절기(연주·월주·대운수)는 태어난 '순간'으로 판정한다. 태어난 곳 경도 보정은 일주·시주에만 쓴다.
// - 1954.3.21~1961.8.9 출생은 당시 시계가 UTC+8:30이었으므로 절입 시각표(UTC+9)와 30분 차이를 맞춘다.
// - 서머타임 기간은 IANA 시간대 데이터베이스·한국어 위키백과와 같게 둔다 (1954년 없음, 1987~88년은 2시 시작·3시 종료).
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:fate_report/manseryeok/dst_correction.dart';
import 'package:fate_report/manseryeok/saju_calculator.dart';
import 'package:fate_report/manseryeok/saju_explainer.dart';
import 'package:fate_report/manseryeok/solar_terms.dart';

SajuResult _calc(DateTime t, {String place = '서울', bool local = true}) =>
    SajuCalculator.calculate(
      year: t.year,
      month: t.month,
      day: t.day,
      hour: t.hour,
      minute: t.minute,
      placeName: place,
      applyLocalTime: local,
    );

void main() {
  test('절입 직후 출생은 경도 보정을 켜도 새 달이다 (2024 청명)', () {
    final cheongmyeong = SolarTerms.entryTimeKst(2024, 2);
    for (final after in [1, 5, 20, 31]) {
      final t = cheongmyeong.add(Duration(minutes: after));
      expect(_calc(t, local: true).monthPillar, '무진', reason: '+$after분, 보정 켬');
      expect(_calc(t, local: false).monthPillar, '무진', reason: '+$after분, 보정 끔');
      expect(_calc(t, place: '제주').monthPillar, '무진', reason: '+$after분, 제주');
    }
    final before = cheongmyeong.subtract(const Duration(minutes: 1));
    expect(_calc(before).monthPillar, '정묘');
  });

  test('입춘 직후 출생은 경도 보정을 켜도 새 해다 (2024 입춘)', () {
    final ipchun = SolarTerms.entryTimeKst(2024, 0);
    final t = ipchun.add(const Duration(minutes: 10));
    final r = _calc(t, place: '제주');
    expect(r.yearPillar, '갑진');
    expect(r.monthPillar, '병인');
  });

  test('같은 순간에 태어나면 어디서 태어났든 연주·월주가 같다 (무작위 2000명)', () {
    final rnd = Random(7);
    const places = ['서울', '부산', '제주', '강릉', '광주'];
    for (var i = 0; i < 2000; i++) {
      final t = DateTime(1930)
          .add(Duration(minutes: rnd.nextInt(95 * 365 * 24 * 60)));
      final off = _calc(t, local: false);
      for (final p in places) {
        final on = _calc(t, place: p);
        expect(on.yearPillar, off.yearPillar, reason: '$t $p');
        expect(on.monthPillar, off.monthPillar, reason: '$t $p');
      }
    }
  });

  test('1954~1961년(UTC+8:30) 출생은 30분을 맞춰 절기를 판정한다', () {
    // 1958년 경칩(서머타임 기간 아님) 절입 시각(UTC+9)보다 시계로 10분 이른 시각
    // = 실제로는 절입 20분 뒤이므로 새 달(묘월)이다.
    final gyeongchip1958 = SolarTerms.entryTimeKst(1958, 1);
    final clock = gyeongchip1958.subtract(const Duration(minutes: 10));
    expect(_calc(clock, local: false).monthPillar[1], '묘');
    expect(_calc(clock, local: true).monthPillar[1], '묘');
    // 시계로 40분 이른 시각 = 실제로는 절입 10분 전이므로 아직 인월이다.
    final earlier = gyeongchip1958.subtract(const Duration(minutes: 40));
    expect(_calc(earlier, local: false).monthPillar[1], '인');
  });

  test('서머타임 기간은 공식 기록과 같다', () {
    // 1954년은 서머타임이 없었다
    expect(isDst(DateTime(1954, 6, 15, 13)), isFalse);
    // 1987년: 5월 10일 2시 시작, 10월 11일 3시 종료
    expect(isDst(DateTime(1987, 5, 10, 1, 30)), isFalse);
    expect(isDst(DateTime(1987, 5, 10, 3)), isTrue);
    expect(isDst(DateTime(1987, 10, 11, 2, 30)), isTrue);
    expect(isDst(DateTime(1987, 10, 11, 3)), isFalse);
    // 1955년: 9월 8일 24시 종료
    expect(isDst(DateTime(1955, 9, 8, 23, 30)), isTrue);
    expect(isDst(DateTime(1955, 9, 9, 0, 30)), isFalse);
  });

  test('서머타임이 시작·끝나는 애매한 시간에는 안내가 붙는다', () {
    final repeated = _calc(DateTime(1987, 10, 11, 2, 30));
    expect(repeated.boundaryWarnings.any((w) => w.contains('서머타임 종료')), isTrue);
    final skipped = _calc(DateTime(1988, 5, 8, 2, 20));
    expect(skipped.boundaryWarnings.any((w) => w.contains('서머타임 시작')), isTrue);
    final normal = _calc(DateTime(1987, 7, 1, 14));
    expect(normal.boundaryWarnings.any((w) => w.contains('서머타임 시작') || w.contains('서머타임 종료')), isFalse);
  });

  test('입력 미리보기도 서머타임을 반영해 엔진과 같은 시주를 보인다', () {
    // 1987-07-01 14:00 서울 → 서머타임 -60분 → 경도 -32분 → 12:28 오시
    final preview = SajuExplainer.describeSijin(
      hour24: 14,
      minute: 0,
      placeName: '서울',
      birthDate: DateTime(1987, 7, 1),
    );
    expect(preview.adjustedTimeText, '12:28');
    expect(preview.sijinLabel, startsWith('오시'));
    final engine = _calc(DateTime(1987, 7, 1, 14));
    expect(engine.hourPillar![1], '오');
  });

  test('서머타임 시작 때 건너뛴 시각은 표준시 기록으로 계산한다', () {
    // 1987-05-10 02:30은 서머타임 시계에 없던 시각 → 표준시 02:30 → 서울 -32분 → 01:58 축시
    expect(isDst(DateTime(1987, 5, 10, 2, 30)), isFalse);
    final r = _calc(DateTime(1987, 5, 10, 2, 30));
    expect(r.hourPillar![1], '축');
    expect(r.boundaryWarnings.any((w) => w.contains('표준시 기록으로')), isTrue);
  });

  test('대운 요약의 나이는 실제 생일로 센다 (1955년 12월 31일 밤)', () {
    // 1955년(UTC+8:30) 12-31 23:45 → 절기 판정 시각은 다음 해 00:15지만, 나이는 1955년생 기준
    final r = _calc(DateTime(1955, 12, 31, 23, 45));
    final age = SajuCalculator.nowKst().year - 1955 + 1;
    expect(r.daeunSummary, contains('연 $age세'));
  });

  test('음력 생일 미리보기도 양력 날짜로 서머타임을 판정한다', () {
    // 음력 1987-04-15 = 양력 5월 중순(서머타임 기간). 음력 날짜 그대로(4월 15일)면 서머타임 아님.
    final solar = SajuCalculator.resolveSolarBirthDate(DateTime(1987, 4, 15), 'lunar');
    expect(isDst(DateTime(solar.year, solar.month, solar.day, 14)), isTrue);
    expect(isDst(DateTime(1987, 4, 15, 14)), isFalse);
    final preview = SajuExplainer.describeSijin(
      hour24: 14,
      minute: 0,
      placeName: '서울',
      birthDate: DateTime(1987, 4, 15),
      calendarType: 'lunar',
    );
    expect(preview.adjustedTimeText, '12:28');
  });

  test('시주 경계 안내 문장은 실제 보정 분을 쓴다 (제주 34분)', () {
    // 제주(-34분): 15:20 → 14:46, 신시 → 미시로 바뀜
    final r = _calc(DateTime(2000, 6, 10, 15, 20), place: '제주');
    final w = r.boundaryWarnings.firstWhere((w) => w.contains('시지 경계'));
    expect(w, contains('34분'));
  });
}
