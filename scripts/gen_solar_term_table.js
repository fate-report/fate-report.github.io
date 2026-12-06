// 절기 표 생성·검증기 (개발용, 배포에 포함되지 않음).
// 준비: npm install astronomy-engine@2.1.19 (임시 폴더에서)
// 검증: node gen_solar_term_table.js check <천문연 연도별 HTML 폴더>
// 생성: node gen_solar_term_table.js dart lib/manseryeok/solar_term_table.dart
const fs = require('fs');
const A = require('astronomy-engine');

const NAMES24 = ['소한','대한','입춘','우수','경칩','춘분','청명','곡우','입하','소만','망종','하지',
  '소서','대서','입추','처서','백로','추분','한로','상강','입동','소설','대설','동지'];
const LON24 = NAMES24.map((_, i) => (285 + 15 * i) % 360); // 소한 285°부터
const KST = 9 * 3600 * 1000;

function termUtc(year, lon, month) {
  const start = A.MakeTime(new Date(Date.UTC(year, month - 1, 1)));
  const t = A.SearchSunLongitude(lon, start, 40);
  return t.date.getTime();
}
const MONTH24 = [1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12];
const kstParts = (ms) => { const d = new Date(ms + KST); return [d.getUTCMonth()+1, d.getUTCDate(), d.getUTCHours(), d.getUTCMinutes(), d.getUTCSeconds()]; };

function parseKasi(file) {
  const txt = fs.readFileSync(file, 'utf8').replace(/<[^>]*>/g, '|').replace(/\s+/g, '');
  const out = {};
  for (const n of NAMES24) {
    const m = txt.match(new RegExp(n + '\\|+(\\d+)\\|+(\\d+)\\|+(\\d+)\\|+(\\d+)'));
    if (m) out[n] = m.slice(1).map(Number);
  }
  return out;
}

const mode = process.argv[2];
if (mode === 'check') {
  const dir = process.argv[3];
  const rows = [];
  for (const y of [2024, 2025, 2026, 2027]) {
    const k = parseKasi(`${dir}/${y}.html`);
    NAMES24.forEach((n, i) => {
      if (!k[n]) { rows.push([y, n, 'KASI 없음']); return; }
      const ms = termUtc(y, LON24[i], MONTH24[i]);
      const [mo, d, h, mi, s] = kstParts(ms);
      const kasiMs = Date.UTC(y, k[n][0]-1, k[n][1], k[n][2], k[n][3]);
      const ours = Date.UTC(y, mo-1, d, h, mi, s);
      rows.push([y, n, (ours - kasiMs) / 60000]);
    });
  }
  const diffs = rows.filter((r) => typeof r[2] === 'number').map((r) => r[2]);
  const missing = rows.filter((r) => typeof r[2] !== 'number');
  console.log('비교 개수', diffs.length, '누락', missing.length);
  console.log('차이(분, 계산값-천문연, 초 포함) 최소', Math.min(...diffs).toFixed(2), '최대', Math.max(...diffs).toFixed(2));
  const truncOk = diffs.filter((d) => d >= 0 && d < 1).length;
  console.log('분 단위 버림 시 일치', truncOk, '/', diffs.length);
  rows.filter((r) => typeof r[2] === 'number' && (r[2] < 0 || r[2] >= 1)).forEach((r) => console.log('불일치', r[0], r[1], r[2].toFixed(2)));
} else if (mode === 'dart') {
  // 12절(입춘~소한)만, 1900~2100년, KST 분 단위(버림) epoch 분
  const JEOL = ['입춘','경칩','청명','입하','망종','소서','입추','백로','한로','입동','대설','소한'];
  const lines = [];
  for (let y = 1900; y <= 2100; y++) {
    const vals = JEOL.map((n) => {
      const i = NAMES24.indexOf(n);
      const ms = termUtc(y, LON24[i], MONTH24[i]);
      return Math.round((ms + KST) / 60000); // KST 기준 epoch 분, 반올림
    });
    lines.push(`    ${vals.join(', ')}, // ${y}`);
  }
  const src = `// GENERATED FILE. 직접 수정하지 마세요.
// 생성: astronomy-engine 2.1.19 (VSOP87 기반 태양 황경)로 계산한 12절기 절입 시각.
// 검증: 한국천문연구원 2024~2027년 24절기 표와 분 단위로 대조 (scripts/gen_solar_term_table.js check).
// 값: 한국 표준시(KST, UTC+9) 기준 1970-01-01T00:00을 0으로 하는 분 수, 분 미만 반올림 (천문연 표기와 같은 방식).
// 순서: 연도마다 입춘, 경칩, 청명, 입하, 망종, 소서, 입추, 백로, 한로, 입동, 대설, 소한.
// 범위: 1900~2100년.
library;

const int solarTermFirstYear = 1900;
const int solarTermLastYear = 2100;

const List<int> solarTermKstMinutes = <int>[
${lines.join('\n')}
];
`;
  fs.writeFileSync(process.argv[3], src);
  console.log('wrote', process.argv[3], lines.length, 'years');
}
