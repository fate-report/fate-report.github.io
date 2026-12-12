#!/usr/bin/env node
/**
 * 한국 표준시(Asia/Seoul, KST) 기준 음력→양력 변환 테이블 생성 및 검증기 (1920~2035).
 *
 * - Node.js 내장 V8/ICU 한국 단기 음력(en-u-ca-dangi, timeZone: Asia/Seoul)을 기준으로
 *   1920~2035년 전체 1,434개 음력월(평달 1,392 + 윤달 42)의 초하루 오프셋·윤달 월·윤달 직전 평달 일수를 생성한다.
 * - 실행:
 *     node scripts/gen_lunar_table.js check
 *     node scripts/gen_lunar_table.js write lib/manseryeok/lunar_converter.dart
 */
'use strict';

const fs = require('fs');

const FIRST_YEAR = 1920;
const LAST_YEAR = 2035;

function buildKoreanLunarData() {
  const fmt = new Intl.DateTimeFormat('en-u-ca-dangi', {
    timeZone: 'Asia/Seoul',
    year: 'numeric',
    month: 'numeric',
    day: 'numeric',
  });

  const months = new Map();
  const leapMonthOfYear = {};
  const startMs = Date.UTC(FIRST_YEAR, 0, 1, 3, 0, 0); // 12:00 KST
  const endMs = Date.UTC(LAST_YEAR + 1, 2, 1, 3, 0, 0);

  for (let ms = startMs; ms <= endMs; ms += 86400000) {
    const parts = fmt.formatToParts(new Date(ms));
    let ly = 0, rawM = '', ld = 0;
    for (const p of parts) {
      if (p.type === 'relatedYear') ly = Number(p.value);
      else if (p.type === 'month') rawM = p.value;
      else if (p.type === 'day') ld = Number(p.value);
    }
    if (ly < FIRST_YEAR || ly > LAST_YEAR) continue;
    const isLeap = rawM.endsWith('bis');
    const lm = Number(rawM.replace('bis', ''));
    if (isLeap) leapMonthOfYear[ly] = lm;
    const key = `${ly}-${lm}-${isLeap ? 'L' : 'R'}`;
    const iso = new Date(ms).toISOString().slice(0, 10);
    const solarMidUtc = Date.UTC(Number(iso.slice(0, 4)), Number(iso.slice(5, 7)) - 1, Number(iso.slice(8, 10)));
    const cur = months.get(key);
    if (!cur) {
      months.set(key, { ly, lm, isLeap, startIso: iso, startUtc: solarMidUtc, days: 1 });
    } else {
      cur.days++;
    }
  }

  const monthStartOffsets = {};
  const regDaysBeforeLeap = {};
  for (let y = FIRST_YEAR; y <= LAST_YEAR; y++) {
    const jan1Utc = Date.UTC(y, 0, 1);
    const arr = [];
    for (let m = 1; m <= 12; m++) {
      const info = months.get(`${y}-${m}-R`);
      if (!info) throw new Error(`Missing regular month ${y}-${m}`);
      arr.push(Math.round((info.startUtc - jan1Utc) / 86400000));
    }
    monthStartOffsets[y] = arr;
    if (leapMonthOfYear[y]) {
      const lm = leapMonthOfYear[y];
      const regInfo = months.get(`${y}-${lm}-R`);
      const leapInfo = months.get(`${y}-${lm}-L`);
      if (!regInfo || !leapInfo) throw new Error(`Missing leap pair ${y}-${lm}`);
      regDaysBeforeLeap[y] = regInfo.days;
      const expectedLeapStart = regInfo.startUtc + regInfo.days * 86400000;
      if (expectedLeapStart !== leapInfo.startUtc) {
        throw new Error(`Gap between regular and leap month in ${y}-${lm}`);
      }
    }
  }

  return { months, monthStartOffsets, leapMonthOfYear, regDaysBeforeLeap };
}

function verifyAnchors(data) {
  const { months } = data;
  const probe = (y, m, d, isLeap) => {
    const info = months.get(`${y}-${m}-${isLeap ? 'L' : 'R'}`);
    if (!info) return null;
    const dt = new Date(info.startUtc + (d - 1) * 86400000);
    return { iso: dt.toISOString().slice(0, 10), maxDays: info.days };
  };

  // 한국천문연구원(KASI) 공식 기준 검증 앵커
  const anchors = [
    ['1995-08-15 평달(추석)', [1995, 8, 15, false], '1995-09-09'],
    ['1995-08-15 윤8월', [1995, 8, 15, true], '1995-10-09'],
    ['1982-04-01 윤4월(평4월 29일 소월)', [1982, 4, 1, true], '1982-05-23'],
    ['1982-05-01 평5월(충돌 없음 확인)', [1982, 5, 1, false], '1982-06-21'],
    ['1987-06-01 한국 윤6월', [1987, 6, 1, true], '1987-07-26'],
    ['1987-07-01 평7월', [1987, 7, 1, false], '1987-08-24'],
    ['1987-08-15 추석', [1987, 8, 15, false], '1987-10-07'],
    ['2006-07-01 윤7월(평7월 30일 대월)', [2006, 7, 1, true], '2006-08-24'],
    ['2012-03-01 한국 윤3월', [2012, 3, 1, true], '2012-04-21'],
    ['2012-04-08 부처님오신날', [2012, 4, 8, false], '2012-05-28'],
    ['2017-05-01 한국 윤5월', [2017, 5, 1, true], '2017-06-24'],
    ['2017-08-15 추석', [2017, 8, 15, false], '2017-10-04'],
    ['2020-04-01 윤4월', [2020, 4, 1, true], '2020-05-23'],
    ['2023-02-01 윤2월', [2023, 2, 1, true], '2023-03-22'],
    ['2025-06-01 윤6월', [2025, 6, 1, true], '2025-07-25'],
    ['2026-01-01 설날', [2026, 1, 1, false], '2026-02-17'],
  ];

  let failCount = 0;
  for (const [label, args, exp] of anchors) {
    const got = probe(...args);
    const ok = got && got.iso === exp;
    if (!ok) failCount++;
    console.log(`${ok ? 'PASS' : 'FAIL'} | ${label}: ${got?.iso ?? 'null'} (expected ${exp}, maxDays=${got?.maxDays})`);
  }
  console.log(`Total months: ${months.size} | Leap years: ${Object.keys(data.leapMonthOfYear).length} | Anchor failures: ${failCount}`);
  if (failCount > 0) process.exit(1);
}

function renderDart(data) {
  const { monthStartOffsets, leapMonthOfYear, regDaysBeforeLeap } = data;
  const offsetLines = [];
  for (let y = FIRST_YEAR; y <= LAST_YEAR; y++) {
    offsetLines.push(`    ${y}: [${monthStartOffsets[y].join(', ')}],`);
  }
  const leapLines = Object.entries(leapMonthOfYear).map(([y, m]) => `    ${y}: ${m},`);
  const regEntries = Object.entries(regDaysBeforeLeap).map(([y, d]) => `${y}: ${d}`);
  const regLines = [];
  for (let i = 0; i < regEntries.length; i += 7) {
    regLines.push('    ' + regEntries.slice(i, i + 7).join(', ') + ',');
  }

  return `/// 한국 표준시(Asia/Seoul, KST) 기준 음력→양력 변환 테이블 (1920~2035년, K08 기준).
/// 생성·검증: scripts/gen_lunar_table.js (ICU 한국 단기 음력 en-u-ca-dangi, Asia/Seoul 기준
/// — 1922 윤5월, 1987 윤6월, 2012 윤3월, 2017 윤5월 등 한국천문연구원(KASI) 윤달·대소월 기준 일치).
library;

class LunarConversionResult {
  final DateTime solarDate;
  final bool hasLeapMonthInSameMonth;
  final bool isLeapMonthApplied;
  final bool wasDayClamped;
  const LunarConversionResult({
    required this.solarDate,
    required this.hasLeapMonthInSameMonth,
    this.isLeapMonthApplied = false,
    this.wasDayClamped = false,
  });
}

class LunarConverter {
  /// 각 음력 연도(1920~2035)의 평달 1~12월 초하루(1일)가 양력 1월 1일로부터 며칠째인지 오프셋
  static const Map<int, List<int>> _monthStartOffsets = {
${offsetLines.join('\n')}
  };

  /// 윤달이 존재하는 해와 해당 윤달 월 (한국 표준 KST 기준, 예: 1987: 6 -> 윤6월, 2012: 3 -> 윤3월, 2017: 5 -> 윤5월)
  static const Map<int, int> _leapMonthOfYear = {
${leapLines.join('\n')}
  };

  /// 윤달이 있는 해에서 해당 월의 '평달' 실제 일수 (29일 소월 또는 30일 대월 — 윤달 초하루 오프셋 정밀 산출용)
  static const Map<int, int> _regDaysBeforeLeap = {
${regLines.join('\n')}
  };

  /// 특정 음력 연도의 윤달 월 번호 반환 (윤달이 없으면 null)
  static int? leapMonthOfYear(int lunarYear) => _leapMonthOfYear[lunarYear];

  static int _daysInSolarYear(int y) =>
      ((y % 4 == 0 && y % 100 != 0) || (y % 400 == 0)) ? 366 : 365;

  /// 특정 음력 연·월(평달 또는 윤달)의 실제 최대 일수(29일 소월 / 30일 대월) 반환
  static int maxDaysInLunarMonth(
    int lunarYear,
    int lunarMonth, {
    bool isLeapMonth = false,
  }) {
    final offsets = _monthStartOffsets[lunarYear];
    if (offsets == null || lunarMonth < 1 || lunarMonth > 12) return 30;

    final startOffset = offsets[lunarMonth - 1];
    int nextMonthOffset;
    if (lunarMonth < 12) {
      nextMonthOffset = offsets[lunarMonth];
    } else {
      final nextYearOffsets = _monthStartOffsets[lunarYear + 1];
      nextMonthOffset = nextYearOffsets != null
          ? _daysInSolarYear(lunarYear) + nextYearOffsets[0]
          : startOffset + 30;
    }

    final totalSpan = nextMonthOffset - startOffset;
    final hasLeapHere = _leapMonthOfYear[lunarYear] == lunarMonth;
    if (!hasLeapHere) {
      return totalSpan.clamp(29, 30);
    }

    final regDays = (_regDaysBeforeLeap[lunarYear] ?? 30).clamp(29, 30);
    if (!isLeapMonth) {
      return regDays;
    } else {
      return (totalSpan - regDays).clamp(29, 30);
    }
  }

  /// 음력 생년월일(평달 및 윤달 모두 지원)을 양력 DateTime으로 정밀 변환
  static LunarConversionResult? toSolar(
    int lunarYear,
    int lunarMonth,
    int lunarDay, {
    bool isLeapMonth = false,
  }) {
    final offsets = _monthStartOffsets[lunarYear];
    if (offsets == null ||
        lunarMonth < 1 ||
        lunarMonth > 12 ||
        lunarDay < 1 ||
        lunarDay > 31) {
      return null;
    }

    final hasLeap = _leapMonthOfYear[lunarYear] == lunarMonth;
    final effectiveLeap = isLeapMonth && hasLeap;
    final maxDay = maxDaysInLunarMonth(
      lunarYear,
      lunarMonth,
      isLeapMonth: effectiveLeap,
    );
    final clampedDay = lunarDay > maxDay ? maxDay : lunarDay;
    final wasClamped = lunarDay > maxDay;

    int baseOffset = offsets[lunarMonth - 1];
    if (effectiveLeap) {
      baseOffset += (_regDaysBeforeLeap[lunarYear] ?? 30);
    }

    final offsetDays = baseOffset + (clampedDay - 1);
    final solarUtc =
        DateTime.utc(lunarYear, 1, 1).add(Duration(days: offsetDays));
    return LunarConversionResult(
      solarDate: DateTime(solarUtc.year, solarUtc.month, solarUtc.day),
      hasLeapMonthInSameMonth: hasLeap,
      isLeapMonthApplied: effectiveLeap,
      wasDayClamped: wasClamped,
    );
  }
}
`;
}

const data = buildKoreanLunarData();
const mode = process.argv[2] || 'check';
verifyAnchors(data);
if (mode === 'write') {
  const out = process.argv[3] || 'lib/manseryeok/lunar_converter.dart';
  fs.writeFileSync(out, renderDart(data), 'utf8');
  console.log(`Wrote Korean standard lunar table to ${out}`);
}
