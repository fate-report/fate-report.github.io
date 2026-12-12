// 2단계: 질문 5개 판정 규칙 시험. v2 = REMODEL.md 4장 규칙 + 2026-12-08 사용자 승인 보완 5가지.
// 실제 앱 코드는 건드리지 않는다. 엔진(lib/)을 불러서 쓰기만 한다.
// 실행 (repo 폴더에서):
//   dart --packages=.dart_tool/package_config.json design-lab/tests/stage2/question_rules.dart <출력폴더>
import 'dart:io';
import 'dart:math';
import 'package:fate_report/compat/compat_engine.dart';
import 'package:fate_report/compat/relations.dart';
import 'package:fate_report/manseryeok/birth_place.dart';
import 'package:fate_report/manseryeok/ganzhi.dart' show branchHiddenStems;
import 'package:fate_report/manseryeok/saju_calculator.dart';
import 'package:fate_report/manseryeok/solar_term_table.dart';

// 기본 기준 시각: 2026-12-08 (KST). 결과를 다시 돌려도 같게 하려고 기본값으로 고정하되, 인자로 변경 가능.
final now = DateTime(2026, 12, 8, 12, 0);
const termNames = ['입춘', '경칩', '청명', '입하', '망종', '소서', '입추', '백로', '한로', '입동', '대설', '소한'];
const groupOrder = ['비겁', '식상', '재성', '관성', '인성'];
const groupPlain = {'비겁': '나 자신', '식상': '표현', '재성': '현실·돈', '관성': '책임', '인성': '생각'};

String? _validHourPillar(SajuResult s) {
  final hp = s.hourPillar;
  if (s.hourUnknown || hp == null || hp.length < 2) return null;
  return hp;
}

// ── 십성 묶음 (일간 기준 오행 관계) ──
String groupOf(String me, String el) {
  if (el == me) return '비겁';
  if (elementGenerates[me] == el) return '식상';
  if (elementControls[me] == el) return '재성';
  if (elementControls[el] == me) return '관성';
  return '인성';
}

class Person {
  final int id, y, mo, d;
  final int? h, mi;
  final String place, gender;
  Person(this.id, this.y, this.mo, this.d, this.h, this.mi, this.place, this.gender);
  String get label => '$y-${mo.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')} '
      '${h == null ? '시간모름' : '${h.toString().padLeft(2, '0')}:${mi.toString().padLeft(2, '0')}'} $place';
  SajuResult calc(bool on) => SajuCalculator.calculate(
      year: y, month: mo, day: d, hour: h, minute: mi, placeName: place, applyLocalTime: on, gender: gender);
}

// ── 앞으로 12달 (지금 달 포함, 절기 기준) ──
class Month {
  final String name, stem, branch; // name: "1월 5일 소한부터" 또는 "2027년 1월 5일 소한부터"
  final int sajuYear; // 이 달이 속한 사주 해 (입춘 기준)
  Month(this.name, this.stem, this.branch, this.sajuYear);
}

List<Month> next12Months([DateTime? ref]) {
  final baseNow = ref ?? now;
  final out = <Month>[];
  // 모든 절입 시각 중 baseNow 이전 마지막 것부터 12개 (연도 하드코딩 제거)
  final starts = <(DateTime, int)>[];
  final minY = max(solarTermFirstYear, baseNow.year - 1);
  final maxY = min(solarTermLastYear, baseNow.year + 2);
  for (var y = minY; y <= maxY; y++) {
    for (var k = 0; k < 12; k++) {
      final t = DateTime.utc(1970).add(Duration(minutes: solarTermKstMinutes[(y - solarTermFirstYear) * 12 + k]));
      starts.add((DateTime(t.year, t.month, t.day, t.hour, t.minute), k));
    }
  }
  starts.sort((a, b) => a.$1.compareTo(b.$1));
  final firstIdx = starts.lastIndexWhere((s) => !s.$1.isAfter(baseNow));
  if (firstIdx < 0) return out;
  for (var i = firstIdx; i < firstIdx + 12 && i < starts.length; i++) {
    final t = starts[i].$1;
    final probe = t.add(const Duration(days: 3));
    final r = SajuCalculator.calculate(
        year: probe.year, month: probe.month, day: probe.day, hour: 12, minute: 0, placeName: '서울', applyLocalTime: false);
    final yPrefix = t.year == baseNow.year ? '' : '${t.year}년 ';
    out.add(Month('$yPrefix${t.month}월 ${t.day}일 ${termNames[starts[i].$2]}부터', r.monthPillar[0], r.monthPillar[1],
        SajuCalculator.activeSeunYear(probe)));
  }
  return out;
}

// ── Q2 연애 달 ──
(String, int) q2(SajuResult s, List<Month> months) {
  final me = stemElement[s.dayPillar[0]]!;
  final db = s.dayPillar[1];
  var best = -99, bestName = '', bestHarm = false;
  for (final m in months) {
    var sc = 0;
    if (isHarmony(m.branch, db)) sc += 2;
    final gs = groupOf(me, stemElement[m.stem]!), gb = groupOf(me, branchMainElement[m.branch]!);
    // v2: 연애 별(재성·관성) 글자 하나당 +1 (천간·지지 따로, 최대 +2)
    if (gs == '재성' || gs == '관성') sc += 1;
    if (gb == '재성' || gb == '관성') sc += 1;
    if (isClash(m.branch, db)) sc -= 2;
    // v2: 점수가 같으면 일지와 합인 달을 먼저, 그다음 빠른 달
    final harm = isHarmony(m.branch, db);
    if (sc > best || (sc == best && harm && !bestHarm)) { best = sc; bestName = m.name; bestHarm = harm; }
  }
  return (bestName, best);
}

// ── Q3 반복 고민 ──
Map<String, int> groups(SajuResult s) {
  final me = stemElement[s.dayPillar[0]]!;
  final hp = _validHourPillar(s);
  final chars = <String>[
    stemElement[s.yearPillar[0]]!, branchMainElement[s.yearPillar[1]]!,
    stemElement[s.monthPillar[0]]!, branchMainElement[s.monthPillar[1]]!,
    branchMainElement[s.dayPillar[1]]!,
    if (hp != null) ...[stemElement[hp[0]]!, branchMainElement[hp[1]]!],
  ];
  final c = {for (final g in groupOrder) g: 0};
  for (final e in chars) { c[groupOf(me, e)] = c[groupOf(me, e)]! + 1; }
  return c;
}

// v2 동점 깨기용: 천간 + 지지 속 숨은 글자(지장간) 전부를 센 묶음 수
Map<String, int> hiddenGroups(SajuResult s) {
  final me = stemElement[s.dayPillar[0]]!;
  final hp = _validHourPillar(s);
  final stems = <String>[s.yearPillar[0], s.monthPillar[0], if (hp != null) hp[0]];
  final branches = <String>[s.yearPillar[1], s.monthPillar[1], s.dayPillar[1], if (hp != null) hp[1]];
  for (final b in branches) { stems.addAll(branchHiddenStems[b]!); }
  final c = {for (final g in groupOrder) g: 0};
  for (final st in stems) { final g = groupOf(me, stemElement[st]!); c[g] = c[g]! + 1; }
  return c;
}

// v2 규칙:
//  A. 1등이 하나이고 3개 이상 → "○○ 너무 셈"
//  B. 1등이 3개 이상인데 동점 → 숨은 글자까지 세서 하나가 앞서면 "○○ 너무 셈"
//  C. 빈 묶음(0개)이 하나 → "○○ 없음". 여러 개 → 숨은 글자 수가 가장 적은 하나가 있으면 "○○ 없음"
//  D. 그래도 못 정하면 → "고르게 퍼짐" (한쪽으로 쏠리지 않은 사람)
String q3(SajuResult s) {
  final c = groups(s), h = hiddenGroups(s);
  final mx = c.values.reduce(max);
  final tops = groupOrder.where((g) => c[g] == mx).toList();
  if (mx >= 3 && tops.length == 1) return '${groupPlain[tops.first]} 너무 셈';
  if (mx >= 3) {
    final hm = tops.map((g) => h[g]!).reduce(max);
    final w = tops.where((g) => h[g] == hm).toList();
    if (w.length == 1) return '${groupPlain[w.first]} 너무 셈';
  }
  final zeros = groupOrder.where((g) => c[g] == 0).toList();
  if (zeros.length == 1) return '${groupPlain[zeros.first]} 없음';
  if (zeros.length > 1) {
    final hm = zeros.map((g) => h[g]!).reduce(min);
    final w = zeros.where((g) => h[g] == hm).toList();
    if (w.length == 1) return '${groupPlain[w.first]} 없음';
    // 빈 묶음이 여럿이고 못 고르면: 글자가 몰린 두 묶음으로 답한다 (고르게 퍼진 게 아니므로)
    final two = (groupOrder.toList()..sort((a, b) => c[b]!.compareTo(c[a]!))).take(2).toList();
    return '${groupPlain[two[0]]}·${groupPlain[two[1]]} 두 쪽에 쏠림';
  }
  return '고르게 퍼짐';
}

// ── Q4 타고난 나 ──
String q4(SajuResult s) {
  final c = {'목': 0, '화': 0, '토': 0, '금': 0, '수': 0};
  final hp = _validHourPillar(s);
  for (final p in [s.yearPillar, s.monthPillar, s.dayPillar, if (hp != null) hp]) {
    c[stemElement[p[0]]!] = c[stemElement[p[0]]!]! + 1;
    c[branchMainElement[p[1]]!] = c[branchMainElement[p[1]]!]! + 1;
  }
  final mx = c.values.reduce(max);
  final tops = c.keys.where((k) => c[k] == mx).toList();
  if (tops.length == 1) return '${s.dayPillar[0]} + ${tops.first}';
  // v2: 동점이면 숨은 글자(지장간)까지 센 수 → 그래도 같으면 태어난 달(계절) 오행
  final season = branchMainElement[s.monthPillar[1]]!;
  final hc = {for (final k in tops) k: 0};
  for (final p in [s.yearPillar, s.monthPillar, s.dayPillar, if (hp != null) hp]) {
    for (final st in [p[0], ...branchHiddenStems[p[1]]!]) { final e = stemElement[st]!; if (hc.containsKey(e)) hc[e] = hc[e]! + 1; }
  }
  final hm = hc.values.reduce(max);
  final w = tops.where((k) => hc[k] == hm).toList();
  if (w.length == 1) return '${s.dayPillar[0]} + ${w.first}';
  if (w.contains(season)) return '${s.dayPillar[0]} + $season';
  // 일간 자신의 오행이 최다 동점 후보(w) 안에 포함될 때만 일간 오행 우선, 아니면 최다 후보 첫 번째 반환
  final dmEl = stemElement[s.dayPillar[0]]!;
  if (w.contains(dmEl)) return '${s.dayPillar[0]} + $dmEl';
  return '${s.dayPillar[0]} + ${w.first}';
}

// ── Q5 새로 시작 ──
String q5(SajuResult s, List<Month> months, String seunBranch) {
  if (isClash(seunBranch, s.monthPillar[1]) || isClash(seunBranch, s.dayPillar[1])) return '다지는 해';
  for (final m in months) {
    if (isHarmony(m.branch, s.monthPillar[1])) return m.name;
  }
  return '해당 달 없음';
}

// v2: 질문 판정 및 엔진 신호등 모두 실제 점수 분포 기준(64/54)으로 동기화
String sig(CompatComputation c) => !c.compatibilityAvailable
    ? '보류'
    : c.compatibilityScore >= 64 ? '잘 맞아요' : c.compatibilityScore <= 53 ? '많이 달라요' : '맞춰 가면 돼요';

// 각 항목 기본점(A 25, B 11, C 12, D 10) 대비 증감 비율로 순위를 매겨 기본점 비율 편향(A 71% vs C 48%)을 제거
String hiLo(CompatComputation c) {
  if (!c.compatibilityAvailable) return '보류';
  const baselines = {
    'A. 관계의 중심축': 25,
    'B. 생각과 표현 방식': 11,
    'C. 부족한 부분 보완': 12,
    'D. 생활과 장기 안정성': 10,
  };
  final items = c.detailedScores.entries
      .where((e) => e.key != '시주 보정' && c.maxScores[e.key] != null && c.maxScores[e.key]! > 0)
      .toList();
  if (items.isEmpty) return '보류';
  double deltaRatio(MapEntry<String, int> e) {
    final base = baselines[e.key] ?? 0;
    return (e.value - base) / c.maxScores[e.key]!;
  }
  items.sort((a, b) {
    final cmp = deltaRatio(b).compareTo(deltaRatio(a));
    return cmp != 0 ? cmp : a.key.compareTo(b.key);
  });
  String short(String k) => k.substring(0, 1);
  return '높음 ${short(items.first.key)} / 낮음 ${short(items.last.key)}';
}

List<Person> makePeople(int n, int seed, {int unknownEvery = 6}) {
  final rnd = Random(seed);
  final ps = <Person>[];
  for (var i = 0; i < n; i++) {
    final b = DateTime(1985).add(Duration(minutes: rnd.nextInt(21 * 365 * 24 * 60)));
    final place = birthPlaces[rnd.nextInt(birthPlaces.length)].name;
    final unknown = i % unknownEvery == unknownEvery - 1;
    ps.add(Person(i + 1, b.year, b.month, b.day, unknown ? null : b.hour, unknown ? null : b.minute, place,
        rnd.nextBool() ? 'male' : 'female'));
  }
  return ps;
}

void tally(StringBuffer out, String title, Iterable<String> xs) {
  final m = <String, int>{};
  for (final x in xs) { m[x] = (m[x] ?? 0) + 1; }
  final e = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  final n = xs.length;
  out.writeln('### $title (총 $n)');
  for (final kv in e) {
    out.writeln('- ${kv.key}: ${kv.value} (${(kv.value * 100 / n).toStringAsFixed(0)}%)');
  }
  out.writeln();
}

void main(List<String> args) {
  final dir = args.isNotEmpty ? args[0] : '.';
  final months = next12Months(now);
  // v2: 앞으로 12달 중 가장 많은 달이 속한 사주 해의 세운을 쓴다 (동점 시 더 빠른 해 우선)
  final yc = <int, int>{};
  for (final m in months) { yc[m.sajuYear] = (yc[m.sajuYear] ?? 0) + 1; }
  final sortedYears = yc.entries.toList()
    ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
  final seunYear = sortedYears.first.key;
  final seunBranch = SajuCalculator.seunPillarOfYear(seunYear)[1];
  final out = StringBuffer();
  out.writeln('기준일 2026-12-08 · 세운 $seunYear ${SajuCalculator.seunPillarOfYear(seunYear)}');
  out.writeln('앞으로 12달: ${months.map((m) => '${m.name}(${m.stem}${m.branch})').join(', ')}');
  out.writeln();

  for (final run in [('30명', makePeople(30, 2026)), ('3000명', makePeople(3000, 7))]) {
    final ps = run.$2;
    final rows = StringBuffer('번호\t생일\t성별\t사주(연월일시)\tQ2 연애달\tQ3 반복고민\tQ4 타고난나\tQ5 새출발\t보정끄면 달라지는 질문\n');
    final a2 = <String>[], a2h = <String>[], a3 = <String>[], a4 = <String>[], a5 = <String>[], changed = <String>[];
    for (final p in ps) {
      final on = p.calc(true), off = p.calc(false);
      final r = [q2(on, months).$1, q3(on), q4(on), q5(on, months, seunBranch)];
      final o = [q2(off, months).$1, q3(off), q4(off), q5(off, months, seunBranch)];
      a2.add(r[0]); a2h.add(months.firstWhere((m) => isHarmony(m.branch, on.dayPillar[1])).name == r[0] ? '합 달과 같음' : '합 달과 다름'); a3.add(r[1]); a4.add(r[2].split(' + ')[1]); a5.add(r[3] == '다지는 해' ? '다지는 해' : '달 하나');
      final diff = [for (var i = 0; i < 4; i++) if (r[i] != o[i]) 'Q${i + 2}'];
      changed.add(diff.isEmpty ? '같음' : diff.join('+'));
      rows.writeln([p.id, p.label, p.gender == 'male' ? '남' : '여',
        '${on.yearPillar} ${on.monthPillar} ${on.dayPillar} ${on.hourPillar ?? '--'}', ...r,
        diff.isEmpty ? '-' : [for (var i = 0; i < 4; i++) if (r[i] != o[i]) 'Q${i + 2}: ${o[i]}'].join(' / ')].join('\t'));
    }
    if (run.$1 == '30명') File('$dir/people30.tsv').writeAsStringSync(rows.toString());
    out.writeln('## ${run.$1}');
    tally(out, 'Q2 연애 달', a2);
    tally(out, 'Q2 답이 일지 합 달 하나로만 정해지는가', a2h);
    tally(out, 'Q3 반복 고민', a3);
    tally(out, 'Q4 가장 많은 오행 (일간 10개와 조합)', a4);
    tally(out, 'Q5 새로 시작', a5);
    tally(out, '보정 켬/끔에 따라 답이 바뀐 질문', changed);
  }

  // ── 궁합 30쌍 (+3000쌍) ──
  for (final run in [('30쌍', 30, 11), ('3000쌍', 3000, 13)]) {
    final a = makePeople(run.$2, run.$3), b = makePeople(run.$2, run.$3 + 100);
    final sigs = <String>[], hl = <String>[], scores = <int>[], changed = <String>[];
    final rows = StringBuffer('쌍\t나\t그 사람\t점수\t신호등\t높은·낮은 항목\t보정 끄면\n');
    for (var i = 0; i < run.$2; i++) {
      final c = CompatEngine.compute(me: a[i].calc(true), partner: b[i].calc(true), calendarClear: true);
      final c0 = CompatEngine.compute(me: a[i].calc(false), partner: b[i].calc(false), calendarClear: true);
      sigs.add(sig(c)); hl.add(hiLo(c)); scores.add(c.compatibilityScore);
      changed.add(sig(c) != sig(c0) ? '신호등 바뀜' : (c.compatibilityScore != c0.compatibilityScore ? '점수만 바뀜' : '같음'));
      rows.writeln([i + 1, a[i].label, b[i].label, c.compatibilityScore, sig(c), hiLo(c),
        '${c0.compatibilityScore} ${sig(c0)}'].join('\t'));
    }
    if (run.$2 == 30) File('$dir/pairs30.tsv').writeAsStringSync(rows.toString());
    scores.sort();
    out.writeln('## 궁합 ${run.$1}');
    out.writeln('점수 최저 ${scores.first} · 중간 ${scores[scores.length ~/ 2]} · 최고 ${scores.last}');
    out.writeln();
    tally(out, 'Q1 신호등', sigs);
    tally(out, 'Q1 가장 높은·낮은 항목 (A 중심축, B 표현, C 보완, D 생활)', hl);
    tally(out, '보정 켬/끔', changed);
  }
  File('$dir/summary.md').writeAsStringSync(out.toString());
  print(out.toString());
}
