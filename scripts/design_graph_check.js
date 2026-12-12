#!/usr/bin/env node
// 디자인 리모델링 그래프 하네스 검증기
// 사용: node scripts/design_graph_check.js [--stage S0|S1|S2|S3|S4|S5]
// 1) graph.json 구조 검증  2) 지정 단계(또는 존재하는 전 단계) 산출물 계약 검증
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const g = JSON.parse(fs.readFileSync(path.join(root, '.agents/skills/design-remodel-harness/graph.json'), 'utf8'));
const out = path.join(root, g.outputs_dir);
const errs = [];
const ok = [];
const fail = (m) => errs.push(m);

// ── 1. 그래프 구조 ──
const ids = new Set(g.nodes.map((n) => n.id));
const agentOf = Object.fromEntries(g.nodes.map((n) => [n.id, n.agent]));
for (const n of g.nodes) {
  if (!fs.existsSync(path.join(root, '.claude/agents', `${n.agent}.md`))) fail(`에이전트 정의 없음: ${n.agent}`);
}
for (const e of g.debate_edges) {
  if (!ids.has(e.from) || !ids.has(e.to)) fail(`엣지 노드 불명: ${e.from}->${e.to}`);
}
const experts = g.nodes.filter((n) => n.kind === 'expert').map((n) => n.id);
for (const x of experts) {
  const outDeg = g.debate_edges.filter((e) => e.from === x).length;
  const inDeg = g.debate_edges.filter((e) => e.to === x).length;
  if (outDeg < 2) fail(`${x}: 비평 의무 엣지 2개 미만`);
  if (inDeg < 2) fail(`${x}: 받는 비평 2개 미만`);
}
// 단계 순서가 DAG(+제한 루프)인지
const order = g.stages.map((s) => s.id);
for (const s of g.stages) if (s.on_fail && order.indexOf(s.on_fail) >= order.indexOf(s.id)) fail(`${s.id}: 루프 대상이 앞 단계가 아님`);
if (!errs.length) ok.push(`그래프 구조 OK (노드 ${g.nodes.length}, 대립 엣지 ${g.debate_edges.length}, 단계 ${g.stages.length})`);

// ── 2. 산출물 계약 ──
const read = (f) => (fs.existsSync(path.join(out, f)) ? fs.readFileSync(path.join(out, f), 'utf8') : null);
const pages = g.pages.map((p) => p.id);
const want = process.argv.includes('--stage') ? [process.argv[process.argv.indexOf('--stage') + 1]] : order;

const checks = {
  S0() {
    const t = read('S0_feature_ledger.md');
    if (!t) return fail('S0 원장 없음');
    const f = new Set(t.match(/\bF\d{2,3}\b/g) || []);
    if (f.size < 20) fail(`S0: F-ID ${f.size}개 (20개 이상 필요)`);
    else ok.push(`S0 F-ID ${f.size}개`);
  },
  S1() {
    const ledger = new Set((read('S0_feature_ledger.md') || '').match(/\bF\d{2,3}\b/g) || []);
    for (const x of experts) {
      const t = read(`S1_${agentOf[x]}.md`);
      if (!t) { fail(`S1 없음: ${agentOf[x]}`); continue; }
      const miss = pages.filter((p) => !t.includes(p));
      if (miss.length) fail(`S1 ${agentOf[x]}: 페이지 누락 ${miss.join(',')}`);
      const used = new Set(t.match(/\bF\d{2,3}\b/g) || []);
      if (ledger.size && used.size === 0) fail(`S1 ${agentOf[x]}: F-ID 매핑 없음`);
      else ok.push(`S1 ${agentOf[x]}: 페이지 ${pages.length - miss.length}/${pages.length}, F-ID ${used.size}`);
    }
  },
  S2() {
    for (const id of ['N0', ...experts]) {
      const t = read(`S2_${agentOf[id]}_critique.md`);
      if (!t) { fail(`S2 없음: ${agentOf[id]}`); continue; }
      const n = (t.match(/심각도\s*[:：]/g) || []).length;
      const need = g.debate_edges.filter((e) => e.from === id).length * g.critique_contract.min_objections_per_edge;
      if (n < need) fail(`S2 ${agentOf[id]}: 비평 ${n}개 < 필요 ${need}`);
      else ok.push(`S2 ${agentOf[id]}: 비평 ${n}개 (≥${need})`);
    }
  },
  S3() {
    for (const x of experts) {
      const t = read(`S3_${agentOf[x]}_rebuttal.md`);
      if (!t) { fail(`S3 없음: ${agentOf[x]}`); continue; }
      const n = (t.match(/\b(ACCEPT|REVISE|DEFEND)\b/g) || []).length;
      if (n < 2) fail(`S3 ${agentOf[x]}: 응답 ${n}개`);
      else ok.push(`S3 ${agentOf[x]}: 응답 ${n}개`);
    }
  },
  S4() {
    const t = read('S4_decision_record.md');
    if (!t) return fail('S4 결정 기록 없음');
    const miss = pages.filter((p) => !t.includes(p));
    if (miss.length) fail(`S4: 결정 없는 페이지 ${miss.join(',')}`);
    if (!/R[1-6]/.test(t)) fail('S4: 적용 규칙(R#) 표기 없음');
    if (!/소수 의견|dissent/i.test(t)) fail('S4: 소수 의견 기록 없음');
    if (!miss.length) ok.push('S4 전 페이지 결정 완료');
  },
  S5() {
    const t = read('S5_gate_report.md');
    if (!t) return fail('S5 게이트 보고 없음');
    for (const gid of Object.keys(g.gates)) {
      const m = t.match(new RegExp(`${gid}[^\\n]*?(PASS|FAIL)`));
      if (!m) fail(`S5: ${gid} 판정 없음`);
      else if (m[1] === 'FAIL') fail(`S5: ${gid} FAIL → S3 루프 필요`);
      else ok.push(`S5 ${gid} PASS`);
    }
  },
};
for (const s of want) if (checks[s]) checks[s]();

ok.forEach((m) => console.log('✔', m));
errs.forEach((m) => console.log('✘', m));
process.exit(errs.length ? 1 : 0);
