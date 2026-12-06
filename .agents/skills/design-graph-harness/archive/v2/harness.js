#!/usr/bin/env node
/**
 * 디자인 그래프 하네스의 결정론적 검사기.
 *   node harness.js validate           그래프 구조 검사
 *   node harness.js score <file.json>  심사 점수를 잠그고 통과 여부 계산
 *   node harness.js selftest           검사기 자체 시험
 *
 * 점수 판정을 AI의 말이 아니라 코드로 하기 위한 파일이다.
 */
const fs = require('fs');
const path = require('path');

const loadGraph = () =>
  JSON.parse(fs.readFileSync(path.join(__dirname, 'graph.json'), 'utf8'));

const MAKERS = new Set([
  'designer_popular', 'designer_boutique', 'designer_signature',
  'creative_director', 'flutter_builder',
]);

function validateGraph(g) {
  const errors = [];
  const byId = new Map(g.nodes.map((n) => [n.id, n]));
  if (byId.size !== g.nodes.length) errors.push('노드 id가 중복됨');
  if (!byId.has(g.start)) errors.push('시작 노드 없음');
  if (!byId.has(g.end)) errors.push('끝 노드 없음');

  for (const e of g.edges) {
    if (!byId.has(e.from)) errors.push(`없는 노드에서 출발: ${e.from}`);
    if (!byId.has(e.to)) errors.push(`없는 노드로 도착: ${e.to}`);
    if (e.loop && !(g.limits[e.loop] > 0)) errors.push(`반복 제한 없음: ${e.from}->${e.to}`);
  }
  if (errors.length) return errors;

  const out = (edges) => {
    const m = new Map(g.nodes.map((n) => [n.id, []]));
    edges.forEach((e) => m.get(e.from).push(e.to));
    return m;
  };
  const reach = (from, adj) => {
    const seen = new Set([from]);
    const stack = [from];
    while (stack.length) {
      for (const t of adj.get(stack.pop())) {
        if (!seen.has(t)) { seen.add(t); stack.push(t); }
      }
    }
    return seen;
  };

  // 모든 노드는 시작에서 닿고, 끝까지 갈 수 있어야 한다.
  const all = out(g.edges);
  const fromStart = reach(g.start, all);
  for (const n of g.nodes) {
    if (!fromStart.has(n.id)) errors.push(`시작에서 닿지 않음: ${n.id}`);
    if (!reach(n.id, all).has(g.end)) errors.push(`끝까지 못 감: ${n.id}`);
  }

  // 표시된 되돌림 간선을 빼면 순환이 없어야 한다 (무한 반복 방지).
  const forward = out(g.edges.filter((e) => !e.loop));
  const state = new Map();
  const visit = (id) => {
    if (state.get(id) === 1) { errors.push(`표시되지 않은 순환: ${id}`); return; }
    if (state.get(id) === 2) return;
    state.set(id, 1);
    forward.get(id).forEach(visit);
    state.set(id, 2);
  };
  g.nodes.forEach((n) => visit(n.id));

  // 같은 그룹은 서로의 결과를 볼 수 없다 (독립성).
  const groups = {};
  g.nodes.filter((n) => n.group).forEach((n) => {
    (groups[n.group] = groups[n.group] || []).push(n.id);
  });
  for (const e of g.edges) {
    const a = byId.get(e.from);
    const b = byId.get(e.to);
    if (a.group && a.group === b.group) errors.push(`같은 그룹끼리 연결됨: ${e.from}->${e.to}`);
  }
  for (const [name, ids] of Object.entries(groups)) {
    const next = ids.map((id) =>
      g.edges.filter((e) => e.from === id).map((e) => e.to).sort().join(','));
    if (new Set(next).size !== 1) errors.push(`그룹 ${name}의 다음 노드가 서로 다름`);
  }

  // 만든 역할은 심사할 수 없다.
  (groups.judges || []).forEach((id) => {
    if (MAKERS.has(byId.get(id).role)) errors.push(`제작자가 심사함: ${id}`);
  });
  g.nodes.filter((n) => n.id === 'evaluate_live' || n.id === 'full_walkthrough').forEach((n) => {
    if (MAKERS.has(n.role)) errors.push(`제작자가 평가함: ${n.id}`);
  });

  // 비평은 점수 잠금 뒤에만 가능하다.
  const beforeCritique = reach('blind_pack', forward);
  if (!beforeCritique.has('lock_scores')) errors.push('심사 뒤 점수 잠금이 없음');
  const judgesReach = reach('lock_scores', forward);
  (groups.judges || []).forEach((id) => {
    if (judgesReach.has(id)) errors.push(`점수 잠금 뒤에 심사가 있음: ${id}`);
  });
  if (!judgesReach.has('critique_after_lock')) errors.push('잠금 뒤 비평이 없음');

  // 출시 직전은 반드시 사람의 승인이어야 한다.
  const toEnd = g.edges.filter((e) => e.to === g.end);
  if (toEnd.length !== 1 || byId.get(toEnd[0].from).kind !== 'human' || toEnd[0].when !== 'approved') {
    errors.push('출시는 사람의 승인 하나로만 들어와야 함');
  }
  // 출시 경로에서 사람 승인과 사주 엔진 검사를 건너뛸 수 없다.
  for (const must of ['human_concept', 'engine_guard', 'human_test', 'human_release']) {
    const cut = g.edges.filter((e) => e.from !== must && e.to !== must);
    if (reach(g.start, out(cut)).has(g.end)) errors.push(`출시 경로가 ${must}를 건너뜀`);
  }
  return errors;
}

const median = (xs) => {
  const s = [...xs].sort((a, b) => a - b);
  const m = Math.floor(s.length / 2);
  return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2;
};

function scoreRound(g, input) {
  const judges = g.nodes.filter((n) => n.group === 'judges' && !n.veto_only).map((n) => n.id);
  const keys = Object.keys(g.criteria);
  const gate = g.concept_gate;
  const errors = [];
  const { candidates, anchor, scores, vetoes = [] } = input;

  if (!candidates.includes(anchor)) errors.push('기준 시안(anchor)이 후보에 없음');
  for (const j of judges) {
    for (const c of candidates) {
      for (const k of keys) {
        const v = scores[j] && scores[j][c] && scores[j][c][k];
        if (!Number.isFinite(v) || v < 1 || v > 10) errors.push(`점수 누락/오류: ${j}.${c}.${k}`);
      }
    }
  }
  for (const v of vetoes) {
    if (!g.vetoes.includes(v.code)) errors.push(`없는 거부 코드: ${v.code}`);
    if (!candidates.includes(v.candidate)) errors.push(`없는 후보 거부: ${v.candidate}`);
    if (!v.evidence) errors.push(`거부 근거 없음: ${v.candidate}/${v.code}`);
  }
  if (errors.length) return { status: 'INVALID', errors, results: [] };

  const results = candidates.map((c) => {
    const med = {};
    const flags = [];
    for (const k of keys) {
      const vals = judges.map((j) => scores[j][c][k]);
      med[k] = median(vals);
      if (Math.max(...vals) - Math.min(...vals) >= gate.disagreement_flag) flags.push(k);
    }
    const total = keys.reduce((sum, k) => sum + (med[k] * g.criteria[k].weight) / 10, 0);
    const vetoed = vetoes.filter((v) => v.candidate === c).map((v) => v.code);
    const pass = total >= gate.min_total && med.desire >= gate.min_desire &&
      keys.every((k) => med[k] >= gate.min_each) && vetoed.length === 0;
    return { candidate: c, total: Math.round(total * 10) / 10, medians: med, vetoed, disagreement: flags, pass };
  });

  // 일부러 섞어 둔 "거절된 시안"이 통과하면 심사단이 너무 후한 것이므로 이번 회차는 무효다.
  if (results.find((r) => r.candidate === anchor).pass) {
    return { status: 'INVALID', errors: ['거절된 기준 시안이 통과함: 심사가 너무 후함'], results };
  }
  const passed = results.filter((r) => r.candidate !== anchor && r.pass)
    .sort((a, b) => b.total - a.total);
  return passed.length
    ? { status: 'PASS', winner: passed[0].candidate, errors: [], results }
    : { status: 'FAIL', errors: [], results };
}

function selftest() {
  const g = loadGraph();
  const failures = [];
  const expect = (name, ok) => { if (!ok) failures.push(name); };
  const clone = () => JSON.parse(JSON.stringify(g));

  expect('현재 그래프 통과', validateGraph(g).length === 0);

  let t = clone();
  t.edges = t.edges.filter((e) => !(e.from === 'human_release' && e.to === 'ship'));
  t.edges.push({ from: 'full_walkthrough', to: 'ship', when: 'passed' });
  expect('사람 승인 생략 차단', validateGraph(t).length > 0);

  t = clone();
  t.edges.push({ from: 'judge_visual', to: 'judge_ux' });
  expect('심사자끼리 공유 차단', validateGraph(t).length > 0);

  t = clone();
  t.nodes.find((n) => n.id === 'judge_visual').role = 'designer_boutique';
  expect('제작자 심사 차단', validateGraph(t).length > 0);

  t = clone();
  t.edges.push({ from: 'lock_scores', to: 'blind_pack' });
  expect('제한 없는 반복 차단', validateGraph(t).length > 0);

  t = clone();
  t.edges = t.edges.filter((e) => e.to !== 'engine_guard' && e.from !== 'engine_guard');
  t.edges.push({ from: 'evaluate_live', to: 'full_walkthrough', when: 'passed' });
  expect('사주 엔진 검사 생략 차단', validateGraph(t).length > 0);

  const judges = g.nodes.filter((n) => n.group === 'judges' && !n.veto_only).map((n) => n.id);
  const keys = Object.keys(g.criteria);
  const fill = (map) => Object.fromEntries(judges.map((j) => [j, Object.fromEntries(
    Object.entries(map).map(([c, v]) => [c, Object.fromEntries(keys.map((k) => [k, v]))]))]));

  let r = scoreRound(g, { candidates: ['X', 'Y', 'Q'], anchor: 'Q', scores: fill({ X: 9, Y: 7, Q: 4 }) });
  expect('좋은 시안 승리', r.status === 'PASS' && r.winner === 'X');

  r = scoreRound(g, { candidates: ['X', 'Q'], anchor: 'Q', scores: fill({ X: 9, Q: 9 }) });
  expect('거절 시안 통과 시 회차 무효', r.status === 'INVALID');

  r = scoreRound(g, {
    candidates: ['X', 'Q'], anchor: 'Q', scores: fill({ X: 10, Q: 3 }),
    vetoes: [{ candidate: 'X', code: 'SCARY', by: 'red_team', evidence: '시험용 근거' }],
  });
  expect('치명 결함은 고득점도 탈락', r.status === 'FAIL');

  const low = fill({ X: 9, Q: 3 });
  judges.forEach((j) => { low[j].X.desire = 7; });
  r = scoreRound(g, { candidates: ['X', 'Q'], anchor: 'Q', scores: low });
  expect('해보고 싶음 8점 미만 탈락', r.status === 'FAIL');

  const missing = fill({ X: 9, Q: 3 });
  delete missing[judges[0]].X.desire;
  r = scoreRound(g, { candidates: ['X', 'Q'], anchor: 'Q', scores: missing });
  expect('점수 누락 무효', r.status === 'INVALID');

  return { total: 11, failures };
}

function main() {
  const [cmd, file] = process.argv.slice(2);
  if (cmd === 'validate') {
    const g = loadGraph();
    const errors = validateGraph(g);
    if (errors.length) { errors.forEach((e) => console.error(`FAIL ${e}`)); process.exit(1); }
    console.log(`PASS 그래프 정상: 노드 ${g.nodes.length}개, 연결 ${g.edges.length}개`);
  } else if (cmd === 'score' && file) {
    const result = scoreRound(loadGraph(), JSON.parse(fs.readFileSync(file, 'utf8')));
    console.log(JSON.stringify(result, null, 2));
    if (result.status !== 'PASS') process.exit(1);
  } else if (cmd === 'selftest') {
    const { total, failures } = selftest();
    failures.forEach((f) => console.error(`FAIL ${f}`));
    console.log(`자체 시험 ${total - failures.length}/${total} 통과`);
    if (failures.length) process.exit(1);
  } else {
    console.error('사용법: node harness.js validate | score <file.json> | selftest');
    process.exit(2);
  }
}

if (require.main === module) main();
module.exports = { validateGraph, scoreRound };
