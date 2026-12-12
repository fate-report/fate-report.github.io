#!/usr/bin/env node
/**
 * Fate Report — Graph Engineering Verification Harness v2 (Zero-BS DAG Runner)
 *
 * 명령어:
 *   node .agents/skills/saju-graph-harness/harness.js validate
 *   node .agents/skills/saju-graph-harness/harness.js selftest
 *   node .agents/skills/saju-graph-harness/harness.js reset
 *   node .agents/skills/saju-graph-harness/harness.js run-oracle
 *   node .agents/skills/saju-graph-harness/harness.js brief <node_id>
 *   node .agents/skills/saju-graph-harness/harness.js submit <node_id> <json_path> --agent <agent_id>
 *   node .agents/skills/saju-graph-harness/harness.js report
 */
'use strict';

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const os = require('os');
const { execFileSync } = require('child_process');

const HARNESS_DIR = __dirname;
const DEFAULT_ROOT = path.resolve(HARNESS_DIR, '..', '..', '..');
const DEFAULT_GRAPH = path.join(HARNESS_DIR, 'graph.json');
const VALID_SEVERITIES = new Set(['CRITICAL', 'HIGH', 'MEDIUM', 'LOW']);
const VALID_DISPOSITIONS = new Set(['CONFIRMED', 'DOWNGRADED', 'MERGED', 'REJECTED_FALSE_POSITIVE']);

class Refuse extends Error {
  constructor(msg) {
    super(msg);
    this.name = 'Refuse';
  }
}
const refuse = (msg) => {
  throw new Refuse(msg);
};

function sha256File(absPath) {
  if (!fs.existsSync(absPath)) refuse(`파일이 존재하지 않습니다: ${absPath}`);
  return crypto.createHash('sha256').update(fs.readFileSync(absPath)).digest('hex').slice(0, 16);
}

function lineCountOf(absPath) {
  return fs.readFileSync(absPath, 'utf8').split(/\r?\n/).length;
}

class GraphHarness {
  constructor({ root = DEFAULT_ROOT, graphPath = DEFAULT_GRAPH, stateDirOverride = null } = {}) {
    this.root = root;
    this.graphPath = graphPath;
    this.graph = JSON.parse(fs.readFileSync(graphPath, 'utf8'));
    this.byId = new Map(this.graph.nodes.map((n) => [n.id, n]));
    this.stateDir = stateDirOverride || path.join(root, this.graph.state_dir);
    this.statePath = path.join(this.stateDir, 'state.json');
    this.logPath = path.join(this.stateDir, 'log.jsonl');
    this.state = fs.existsSync(this.statePath)
      ? JSON.parse(fs.readFileSync(this.statePath, 'utf8'))
      : { graph_version: this.graph.version, nodes: {} };
  }

  node(id) {
    const n = this.byId.get(id);
    if (!n) refuse(`그래프에 정의되지 않은 노드입니다: ${id}`);
    return n;
  }

  st(id) {
    if (!this.state.nodes[id]) {
      this.state.nodes[id] = { status: 'pending', history: [] };
    }
    return this.state.nodes[id];
  }

  save(event) {
    fs.mkdirSync(this.stateDir, { recursive: true });
    fs.writeFileSync(this.statePath, JSON.stringify(this.state, null, 2) + '\n', 'utf8');
    fs.appendFileSync(
      this.logPath,
      JSON.stringify({ at: new Date().toISOString(), ...event }) + '\n',
      'utf8'
    );
  }

  validateGraph() {
    const ids = new Set();
    for (const n of this.graph.nodes) {
      if (!n.id || !n.kind) refuse('모든 노드는 id와 kind가 필요합니다.');
      if (ids.has(n.id)) refuse(`중복 노드 ID: ${n.id}`);
      ids.add(n.id);
    }
    for (const n of this.graph.nodes) {
      for (const dep of n.needs || []) {
        if (!ids.has(dep)) refuse(`노드 ${n.id}가 존재하지 않는 선행 노드 ${dep}를 참조합니다.`);
      }
      for (const f of [...(n.watch_files || []), ...(n.scope_files || [])]) {
        const abs = path.join(this.root, f);
        if (!fs.existsSync(abs)) refuse(`노드 ${n.id}의 감시 대상 파일이 없습니다: ${f}`);
      }
    }
    // 사이클 검사 (DFS)
    const visiting = new Set();
    const visited = new Set();
    const dfs = (id) => {
      if (visiting.has(id)) refuse(`그래프 순환(Cycle) 발견: ${id}`);
      if (visited.has(id)) return;
      visiting.add(id);
      for (const dep of this.node(id).needs || []) dfs(dep);
      visiting.delete(id);
      visited.add(id);
    };
    for (const n of this.graph.nodes) dfs(n.id);
    return { ok: true, node_count: this.graph.nodes.length };
  }

  passed(id) {
    return this.st(id).status === 'passed';
  }

  staleReason(id) {
    const n = this.node(id);
    const s = this.st(id);
    if (s.status !== 'passed') return null;
    if (s.input_hashes) {
      for (const [rel, expectedHash] of Object.entries(s.input_hashes)) {
        const abs = path.join(this.root, rel);
        if (!fs.existsSync(abs)) return `입력 파일 삭제됨: ${rel}`;
        if (sha256File(abs) !== expectedHash) return `통과 후 입력 파일 변경됨: ${rel}`;
      }
    }
    if (s.output_hash && n.output) {
      const absOut = path.join(this.root, n.output);
      if (!fs.existsSync(absOut)) return `결과 파일 삭제됨: ${n.output}`;
      if (sha256File(absOut) !== s.output_hash) return `통과 후 결과 파일이 외부에서 변조됨: ${n.output}`;
    }
    for (const dep of n.needs || []) {
      const depSt = this.st(dep);
      if (depSt.passed_at && s.passed_at && depSt.passed_at > s.passed_at) {
        return `선행 노드(${dep})가 이 노드 이후에 재실행됨`;
      }
      const upstreamStale = this.staleReason(dep);
      if (upstreamStale) return `선행 노드(${dep}) 만료: ${upstreamStale}`;
    }
    return null;
  }

  ensureNeedsMet(n) {
    const unmet = (n.needs || []).filter((d) => !this.passed(d));
    if (unmet.length > 0) {
      refuse(`[DAG 순서 위반] ${n.id} 실행 전 선행 노드가 완료되어야 합니다: ${unmet.join(', ')}`);
    }
    for (const d of n.needs || []) {
      const sr = this.staleReason(d);
      if (sr) refuse(`[만료 차단] 선행 노드 ${d}가 유효하지 않습니다: ${sr}`);
    }
  }

  reset() {
    this.state = { graph_version: this.graph.version, nodes: {} };
    this.save({ cmd: 'reset' });
  }

  recordOraclePass(evidenceRelPath) {
    const n = this.node('oracle_exec');
    const absOut = path.join(this.root, evidenceRelPath || n.output);
    if (!fs.existsSync(absOut)) refuse(`오라클 증거 파일이 생성되지 않았습니다: ${absOut}`);
    const ev = JSON.parse(fs.readFileSync(absOut, 'utf8'));
    if (!ev.runtime_truth || !ev.suites || !ev.watched_file_hashes) {
      refuse('오라클 증거 JSON 스키마가 손상되었습니다.');
    }
    const inputHashes = Object.fromEntries(
      n.watch_files.map((f) => [f, sha256File(path.join(this.root, f))])
    );
    const s = this.st('oracle_exec');
    Object.assign(s, {
      status: 'passed',
      passed_at: new Date().toISOString(),
      input_hashes: inputHashes,
      output_path: path.relative(this.root, absOut).replace(/\\/g, '/'),
      output_hash: sha256File(absOut),
      oracle_findings_count: ev.summary?.total_findings_detected_by_oracle ?? 0,
    });
    s.history.push({ at: s.passed_at, event: 'oracle_passed', findings: s.oracle_findings_count });
    this.save({ cmd: 'run-oracle', findings: s.oracle_findings_count });
    return s;
  }

  brief(id) {
    const n = this.node(id);
    if (n.kind === 'oracle') refuse('oracle_exec 노드는 run-oracle 명령으로 실행합니다.');
    this.ensureNeedsMet(n);

    const oracleOut = this.st('oracle_exec').output_path || this.node('oracle_exec').output;
    const filesToLock = [
      oracleOut,
      ...(n.scope_files || []),
      ...(n.needs || [])
        .map((d) => this.st(d).output_path || this.node(d).output)
        .filter(Boolean),
    ];
    const uniqueFiles = [...new Set(filesToLock)];
    const inputHashes = Object.fromEntries(
      uniqueFiles.map((f) => [f, sha256File(path.join(this.root, f))])
    );

    const briefDir = path.join(this.stateDir, 'briefs');
    fs.mkdirSync(briefDir, { recursive: true });
    const briefPath = path.join(briefDir, `${id}.brief.json`);
    const briefObj = {
      node_id: n.id,
      stage: n.stage,
      kind: n.kind,
      role: n.role,
      title: n.title,
      generated_at: new Date().toISOString(),
      locked_inputs: inputHashes,
      scope_files: n.scope_files || [],
      edges: n.edges || [],
      required_output_path: n.output,
      anti_bs_rules: [
        '문자열 존재 여부만으로 정상 판정 금지 — 실제 경계값·검색어·날짜·수식 추적으로 검증할 것.',
        '모든 finding은 실제 존재하는 file 경로와 유효한 line 번호(1~파일 줄수), 구체적 repro_input, actual, expected, severity(CRITICAL|HIGH|MEDIUM|LOW)를 포함해야 함.',
        '오라클(oracle_evidence.json)이 이미 잡은 항목도 독립 검증하되, 오라클이 놓친 코드 레벨 사각지대를 추가 발굴할 것.',
      ],
    };
    fs.writeFileSync(briefPath, JSON.stringify(briefObj, null, 2) + '\n', 'utf8');

    const s = this.st(id);
    Object.assign(s, {
      status: 'briefed',
      brief_path: path.relative(this.root, briefPath).replace(/\\/g, '/'),
      brief_at: briefObj.generated_at,
      input_hashes: inputHashes,
    });
    s.history.push({ at: briefObj.generated_at, event: 'brief' });
    this.save({ cmd: 'brief', id });
    return briefPath;
  }

  validateFindingItem(f, ctxLabel) {
    if (!f || typeof f !== 'object') refuse(`${ctxLabel}: finding 객체가 올바르지 않습니다.`);
    for (const reqKey of ['id', 'severity', 'title', 'file', 'line', 'repro_input', 'actual', 'expected']) {
      if (f[reqKey] === undefined || f[reqKey] === null || String(f[reqKey]).trim() === '') {
        refuse(`${ctxLabel} [${f.id || 'NO_ID'}]: 필수 필드 누락 (${reqKey})`);
      }
    }
    if (!VALID_SEVERITIES.has(f.severity)) {
      refuse(`${ctxLabel} [${f.id}]: 잘못된 severity (${f.severity})`);
    }
    const relFile = String(f.file).replace(/\\/g, '/');
    const absFile = path.join(this.root, relFile);
    if (!fs.existsSync(absFile)) {
      refuse(`${ctxLabel} [${f.id}]: 존재하지 않는 파일 참조 (${relFile})`);
    }
    const lineNum = Number(f.line);
    const maxLines = lineCountOf(absFile);
    if (!Number.isInteger(lineNum) || lineNum < 1 || lineNum > maxLines) {
      refuse(`${ctxLabel} [${f.id}]: 파일 줄 번호 범위 초과 (${relFile}:${f.line}, 최대 ${maxLines}줄)`);
    }
  }

  submit(id, jsonPath, { agentId } = {}) {
    const n = this.node(id);
    const s = this.st(id);
    this.ensureNeedsMet(n);
    if (!s.input_hashes) {
      refuse(`[절차 위반] ${id} 노드는 먼저 'brief ${id}' 로 입력 해시를 잠근 뒤 제출해야 합니다.`);
    }
    // 입력 해시 변조/만료 확인
    for (const [rel, h] of Object.entries(s.input_hashes)) {
      const abs = path.join(this.root, rel);
      if (!fs.existsSync(abs) || sha256File(abs) !== h) {
        refuse(`[입력 만료] brief 생성 후 입력 파일(${rel})이 변경되었습니다. 다시 brief 를 생성하세요.`);
      }
    }

    if ((n.kind === 'specialist' || n.kind === 'cross_critique') && (!agentId || String(agentId).trim().length < 4)) {
      refuse(`[독립 에이전트 강제] ${id}(${n.kind}) 제출 시 분리된 서브에이전트 ID(--agent <id>)가 필수입니다.`);
    }

    // 에이전트 독립성 검증 (같은 에이전트가 여러 Stage 1 전문가를 겸임하거나 스스로 Stage 2 심판을 보는 행위 차단)
    if (n.kind === 'specialist') {
      for (const other of this.graph.nodes.filter((x) => x.kind === 'specialist' && x.id !== id)) {
        const os = this.st(other.id);
        if (os.agent_id && os.agent_id === agentId) {
          refuse(`[역할 겸임 차단] 에이전트(${agentId})가 이미 ${other.id}를 수행했습니다. Stage 1 노드는 각각 독립 서브에이전트여야 합니다.`);
        }
      }
    }
    if (n.kind === 'cross_critique') {
      for (const sp of this.graph.nodes.filter((x) => x.kind === 'specialist')) {
        const sps = this.st(sp.id);
        if (sps.agent_id && sps.agent_id === agentId) {
          refuse(`[셀프 심판 차단] Stage 1 감사관(${sp.id}: ${agentId})은 Stage 2 교차 비평 심판관을 겸임할 수 없습니다.`);
        }
      }
    }

    const absJson = path.isAbsolute(jsonPath) ? jsonPath : path.join(this.root, jsonPath);
    if (!fs.existsSync(absJson)) refuse(`제출 파일이 없습니다: ${absJson}`);
    const payload = JSON.parse(fs.readFileSync(absJson, 'utf8'));

    if (n.kind === 'specialist') {
      if (!Array.isArray(payload.verified_checks) || payload.verified_checks.length < (n.min_verified_checks || 3)) {
        refuse(`${id}: verified_checks 항목이 최소 ${n.min_verified_checks || 3}개 이상이어야 합니다.`);
      }
      if (!Array.isArray(payload.findings)) {
        refuse(`${id}: findings 배열이 필요합니다.`);
      }
      const seenIds = new Set();
      for (const f of payload.findings) {
        if (seenIds.has(f.id)) refuse(`${id}: 중복 finding ID (${f.id})`);
        seenIds.add(f.id);
        this.validateFindingItem(f, id);
      }
    } else if (n.kind === 'cross_critique') {
      // 모든 Stage 1 finding ID가 빠짐없이 심판(reviews)되었는지 전수 대조
      const stage1Ids = [];
      for (const dep of n.needs) {
        const depPath = path.join(this.root, this.st(dep).output_path || this.node(dep).output);
        const depData = JSON.parse(fs.readFileSync(depPath, 'utf8'));
        for (const f of depData.findings || []) stage1Ids.push(f.id);
      }
      if (!Array.isArray(payload.reviews)) refuse(`${id}: reviews 배열이 필요합니다.`);
      const reviewedMap = new Map();
      for (const r of payload.reviews) {
        if (!r.finding_id || !VALID_DISPOSITIONS.has(r.disposition) || !r.critique || String(r.critique).trim().length < 15) {
          refuse(`${id}: review 항목(${r.finding_id || 'NO_ID'})에 유효한 disposition 또는 충분한 critique 근거(15자+)가 없습니다.`);
        }
        reviewedMap.set(r.finding_id, r);
      }
      const missingIds = stage1Ids.filter((fid) => !reviewedMap.has(fid));
      if (missingIds.length > 0) {
        refuse(`[교차 비평 누락 차단] Stage 1 finding 중 심판되지 않은 항목이 있습니다: ${missingIds.join(', ')}`);
      }
      if (!Array.isArray(payload.cross_edge_findings)) {
        refuse(`${id}: cross_edge_findings 배열(경계 상호작용 추가 발견, 없으면 [])이 필요합니다.`);
      }
      for (const cf of payload.cross_edge_findings) {
        this.validateFindingItem(cf, `${id}:cross_edge`);
      }
    } else if (n.kind === 'synthesis') {
      // Stage 2 에서 CONFIRMED / DOWNGRADED 된 모든 항목 + cross_edge_findings 가 최종 목록에 반영되었는지 확인
      const s2Path = path.join(this.root, this.st('node_stage2_debate').output_path || this.node('node_stage2_debate').output);
      const s2Data = JSON.parse(fs.readFileSync(s2Path, 'utf8'));
      const mustIncludeCount =
        s2Data.reviews.filter((r) => r.disposition === 'CONFIRMED' || r.disposition === 'DOWNGRADED').length +
        (s2Data.cross_edge_findings || []).length;
      if (!Array.isArray(payload.final_findings) || payload.final_findings.length === 0) {
        refuse(`${id}: final_findings 배열이 비어 있습니다.`);
      }
      for (const ff of payload.final_findings) {
        this.validateFindingItem(ff, `${id}:final`);
      }
      // MERGED 가 있을 수 있으므로 source_ids 커버리지로 검증
      const coveredStage1AndEdgeIds = new Set();
      for (const ff of payload.final_findings) {
        coveredStage1AndEdgeIds.add(ff.id);
        for (const sid of ff.source_ids || []) coveredStage1AndEdgeIds.add(sid);
      }
      const requiredIds = [
        ...s2Data.reviews
          .filter((r) => r.disposition === 'CONFIRMED' || r.disposition === 'DOWNGRADED')
          .map((r) => r.finding_id),
        ...(s2Data.cross_edge_findings || []).map((cf) => cf.id),
      ];
      const uncovered = requiredIds.filter((rid) => !coveredStage1AndEdgeIds.has(rid));
      if (uncovered.length > 0) {
        refuse(`[최종 합성 누락 차단] Stage 2 확정 이슈 중 최종 리포트에서 누락된 ID가 있습니다 (총 ${mustIncludeCount}건 중 미반영): ${uncovered.join(', ')}`);
      }
      if (n.report_md) {
        const absMd = path.join(this.root, n.report_md);
        if (!fs.existsSync(absMd) || fs.readFileSync(absMd, 'utf8').trim().length < 500) {
          refuse(`${id}: 최종 마크다운 보고서(${n.report_md})가 없거나 분량이 너무 짧습니다.`);
        }
      }
    }

    // 지정된 공식 output 경로와 다르면 공식 output 경로로 복사 고정
    const canonicalAbs = path.join(this.root, n.output);
    fs.mkdirSync(path.dirname(canonicalAbs), { recursive: true });
    if (path.resolve(absJson) !== path.resolve(canonicalAbs)) {
      fs.writeFileSync(canonicalAbs, JSON.stringify(payload, null, 2) + '\n', 'utf8');
    }

    const passedAt = new Date().toISOString();
    Object.assign(s, {
      status: 'passed',
      passed_at: passedAt,
      agent_id: agentId || 'chair',
      output_path: n.output,
      output_hash: sha256File(canonicalAbs),
      findings_count:
        payload.findings?.length ??
        payload.cross_edge_findings?.length ??
        payload.final_findings?.length ??
        0,
    });
    s.history.push({ at: passedAt, event: 'submitted', agent_id: s.agent_id, findings: s.findings_count });
    this.save({ cmd: 'submit', id, agent_id: s.agent_id, findings: s.findings_count });
    return s;
  }

  report() {
    const lines = [];
    lines.push(`# ${this.graph.name} (v${this.graph.version}) — 그래프 검증 상태 보고서`);
    lines.push('');
    lines.push('| Stage | Node ID | 역할 | 상태 | 에이전트 | 건수 | 무결성(Stale) |');
    lines.push('|---|---|---|---|---|---|---|');
    for (const n of this.graph.nodes) {
      const s = this.st(n.id);
      const stale = this.staleReason(n.id);
      lines.push(
        `| S${n.stage} | \`${n.id}\` | ${n.role || n.kind} | **${s.status}** | \`${s.agent_id || '-'}\` | ${s.oracle_findings_count ?? s.findings_count ?? '-'} | ${stale ? `STALE: ${stale}` : 'OK'} |`
      );
    }
    return lines.join('\n');
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 자체 반증 시험 (selftest) — 꼼수·날조·순서건너뛰기·겸임·줄번호환각 차단 검증
// ─────────────────────────────────────────────────────────────────────────────
function runSelfTest() {
  const tmpRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'saju-graph-selftest-'));
  const checks = [];
  const expectRefuse = (name, fn) => {
    try {
      fn();
      checks.push({ name, ok: false, detail: '차단되어야 하는데 통과함!' });
    } catch (e) {
      checks.push({
        name,
        ok: e instanceof Refuse,
        detail: e instanceof Refuse ? `정상 차단: ${e.message}` : `예상 밖 에러: ${e.message}`,
      });
    }
  };
  const expectOk = (name, fn) => {
    try {
      fn();
      checks.push({ name, ok: true, detail: '정상 통과' });
    } catch (e) {
      checks.push({ name, ok: false, detail: `실패: ${e.message}` });
    }
  };

  try {
    const h = new GraphHarness({ stateDirOverride: path.join(tmpRoot, '.state') });
    expectOk('1. DAG 그래프 비순환·파일 존재 검증(validateGraph)', () => h.validateGraph());

    // 2. 선행 오라클 없이 Stage 1 brief 시도 -> 차단
    expectRefuse('2. Stage 0 오라클 미실행 상태에서 Stage 1 brief 건너뛰기 차단', () =>
      h.brief('node_a_search_input')
    );

    // 실제 oracle_evidence.json 이 아직 없으면 가짜가 아닌 실제 oracle 실행 확인용 더미가 아니라,
    // tmp 파일로 상태 머신 규칙 검증
    const fakeOraclePath = path.join(tmpRoot, 'oracle_ev.json');
    fs.writeFileSync(
      fakeOraclePath,
      JSON.stringify({
        runtime_truth: { node_version: process.version },
        watched_file_hashes: {},
        summary: { total_findings_detected_by_oracle: 1 },
        suites: {},
      }),
      'utf8'
    );
    // recordOraclePass 는 root 상대경로를 받으므로 실제 oracle_evidence 가 있으면 그것을 쓰고 없으면 먼저 oracle 실행
    const realOracleRel = '.agents/skills/saju-graph-harness/.state/oracle_evidence.json';
    if (!fs.existsSync(path.join(DEFAULT_ROOT, realOracleRel))) {
      execFileSync(process.execPath, [path.join(HARNESS_DIR, 'oracle.js')], { stdio: 'pipe' });
    }
    expectOk('3. Stage 0 실제 오라클 증거 등록', () => h.recordOraclePass(realOracleRel));

    // 4. brief 없이 submit 시도 -> 차단
    const tmpJson = path.join(tmpRoot, 'a.json');
    fs.writeFileSync(tmpJson, JSON.stringify({ verified_checks: [1, 2, 3, 4, 5], findings: [] }));
    expectRefuse('4. brief 없이 곧바로 submit 시도 차단', () =>
      h.submit('node_a_search_input', tmpJson, { agentId: 'agent-A1' })
    );

    expectOk('5. Stage 1 node_a brief 해시 잠금 생성', () => h.brief('node_a_search_input'));

    // 6. 에이전트 ID 없이 제출 -> 차단
    expectRefuse('6. 독립 서브에이전트 ID 누락 제출 차단', () =>
      h.submit('node_a_search_input', tmpJson, {})
    );

    // 7. 존재하지 않는 파일 또는 줄 번호 초과 환각 finding -> 차단
    const badLineJson = path.join(tmpRoot, 'bad_line.json');
    fs.writeFileSync(
      badLineJson,
      JSON.stringify({
        verified_checks: ['c1', 'c2', 'c3', 'c4', 'c5'],
        findings: [
          {
            id: 'FAKE-1',
            severity: 'HIGH',
            title: '가짜 줄 번호',
            file: 'lib/manseryeok/birth_place.dart',
            line: 99999,
            repro_input: 'x',
            actual: 'y',
            expected: 'z',
          },
        ],
      })
    );
    expectRefuse('7. 파일 실제 줄 수를 초과한 환각 file:line 인용 차단', () =>
      h.submit('node_a_search_input', badLineJson, { agentId: 'agent-A1' })
    );

    // 8. repro_input 누락 도장찍기 finding -> 차단
    const noReproJson = path.join(tmpRoot, 'no_repro.json');
    fs.writeFileSync(
      noReproJson,
      JSON.stringify({
        verified_checks: ['c1', 'c2', 'c3', 'c4', 'c5'],
        findings: [
          {
            id: 'FAKE-2',
            severity: 'HIGH',
            title: '재현 입력 없는 주장',
            file: 'lib/manseryeok/birth_place.dart',
            line: 25,
            repro_input: '',
            actual: 'y',
            expected: 'z',
          },
        ],
      })
    );
    expectRefuse('8. 재현 입력(repro_input) 없는 구라 finding 차단', () =>
      h.submit('node_a_search_input', noReproJson, { agentId: 'agent-A1' })
    );

    // 9. 같은 에이전트가 다른 Stage 1 노드 겸임 -> 차단 (임시 output 경로 오염 방지를 위해 selftest 에서는 검증만)
    h.state.nodes.node_b_manseryeok = { status: 'passed', agent_id: 'agent-DUP', history: [] };
    expectRefuse('9. 동일 에이전트의 복수 Stage 1 전문가 역할 겸임 차단', () =>
      h.submit('node_a_search_input', tmpJson, { agentId: 'agent-DUP' })
    );

    // 10. Stage 1 전체 완료 전 Stage 2 교차 비평 시작 -> 차단
    expectRefuse('10. Stage 1 미완료 상태에서 Stage 2 교차 비평 진입 차단', () =>
      h.brief('node_stage2_debate')
    );
  } finally {
    fs.rmSync(tmpRoot, { recursive: true, force: true });
  }

  const failed = checks.filter((c) => !c.ok);
  for (const c of checks) {
    console.log(`${c.ok ? 'PASS' : 'FAIL'} | [SELFTEST] ${c.name} — ${c.detail}`);
  }
  console.log(`\n자체 검증 총 ${checks.length}건 중 ${checks.length - failed.length}건 통과 / ${failed.length}건 실패`);
  if (failed.length > 0) process.exit(1);
}

// ─────────────────────────────────────────────────────────────────────────────
// CLI 엔트리포인트
// ─────────────────────────────────────────────────────────────────────────────
if (require.main === module) {
  const [, , cmd, ...args] = process.argv;
  try {
    if (cmd === 'selftest') {
      runSelfTest();
      process.exit(0);
    }
    const h = new GraphHarness();
    if (cmd === 'validate') {
      const res = h.validateGraph();
      console.log(`PASS | 그래프 구조 및 감시 파일 검증 완료 (총 ${res.node_count}개 노드)`);
    } else if (cmd === 'reset') {
      h.reset();
      console.log('초기화 완료.');
    } else if (cmd === 'run-oracle') {
      execFileSync(process.execPath, [path.join(HARNESS_DIR, 'oracle.js')], { stdio: 'inherit' });
      const s = h.recordOraclePass();
      console.log(`PASS | Stage 0 오라클 해시 고정 완료 (발견 이슈: ${s.oracle_findings_count}건, hash=${s.output_hash})`);
    } else if (cmd === 'brief') {
      if (!args[0]) refuse('사용법: brief <node_id>');
      const bp = h.brief(args[0]);
      console.log(`PASS | Brief 생성 및 입력 해시 잠금 완료: ${path.relative(DEFAULT_ROOT, bp)}`);
    } else if (cmd === 'submit') {
      const nodeId = args[0];
      const jsonPath = args[1];
      const agentFlagIdx = args.indexOf('--agent');
      const agentId = agentFlagIdx !== -1 ? args[agentFlagIdx + 1] : undefined;
      if (!nodeId || !jsonPath) refuse('사용법: submit <node_id> <json_path> [--agent <agent_id>]');
      const s = h.submit(nodeId, jsonPath, { agentId });
      console.log(`PASS | [${nodeId}] 제출 및 무결성 검증 통과 (agent=${s.agent_id}, count=${s.findings_count}, hash=${s.output_hash})`);
    } else if (cmd === 'report' || !cmd) {
      console.log(h.report());
    } else {
      refuse(`알 수 없는 명령어: ${cmd}`);
    }
  } catch (e) {
    console.error(`REFUSED | ${e.message}`);
    process.exit(1);
  }
}

module.exports = { GraphHarness, Refuse };
