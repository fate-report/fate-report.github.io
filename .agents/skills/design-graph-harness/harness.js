#!/usr/bin/env node
/**
 * Fate Report 디자인 그래프 하네스 v4 — 설계도(BIBLE) 중심, 감독관 보고, 진행 기록과 관문.
 *
 *   node harness.js status                      지금 할 수 있는 칸, 통과한 칸, 낡은 칸, 예외 처리
 *   node harness.js start  <칸> [--run ID] [--force "이유"]
 *   node harness.js done   <칸> [--waive 검사="이유"]...
 *   node harness.js brief  <검사칸>              검사 역할에게 줄 자료 묶음 만들기
 *   node harness.js verdict <검사칸> <판정.json>
 *   node harness.js approve <사람칸> --quote "사용자가 한 말 그대로"
 *   node harness.js reject  <사람칸> --quote "사용자가 한 말 그대로" [--to <제작칸>]
 *   node harness.js report                      감독관 보고서 (정해진 형식 한 장)
 *   node harness.js guard <바뀐 파일...>         규칙 파일을 바꾸면 CHANGES.md 기록·승인 문구가 있는지 (CI용)
 *   node harness.js validate                    그래프 구조 검사
 *   node harness.js selftest                    꼼수·꼬임 상황 자체 시험
 *
 * 원칙: 통과 여부는 AI의 말이 아니라 이 코드가 정한다.
 *       억지로 막지 않는다 — 자동 검사는 이유를 남기면 넘길 수 있고, 남긴 이유는 항상 보인다.
 *       사람 관문만은 넘길 수 없다.
 */
'use strict';
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const zlib = require('zlib');
const { execSync } = require('child_process');

const HARNESS_DIR = __dirname;
const DEFAULT_ROOT = path.resolve(HARNESS_DIR, '..', '..', '..');
const MAX_WAIVERS_PER_DONE = 2;

// ───────────────────────── 공통 도구 ─────────────────────────
const now = () => new Date().toISOString();
const sha = (buf) => crypto.createHash('sha256').update(buf).digest('hex').slice(0, 16);
const read = (p) => fs.readFileSync(p, 'utf8');

function globFiles(root, pattern) {
  const abs = path.join(root, pattern);
  if (!pattern.includes('*')) return fs.existsSync(abs) ? [pattern] : [];
  const dir = path.dirname(pattern);
  const re = new RegExp('^' + path.basename(pattern).replace(/[.+^${}()|[\]\\]/g, '\\$&').replace(/\*/g, '.*') + '$');
  const absDir = path.join(root, dir);
  if (!fs.existsSync(absDir)) return [];
  return fs.readdirSync(absDir).filter((f) => re.test(f)).sort().map((f) => path.posix.join(dir, f));
}
const expand = (root, patterns) => [...new Set((patterns || []).flatMap((p) => globFiles(root, p)))];
const mtime = (root, f) => fs.statSync(path.join(root, f)).mtimeMs;
const hashFiles = (root, files) => Object.fromEntries(files.map((f) => [f, sha(fs.readFileSync(path.join(root, f)))]));

class Refuse extends Error {}
const refuse = (msg) => { throw new Refuse(msg); };

// ───────────────────────── 그래프와 상태 ─────────────────────────
function loadGraph(graphPath) { return JSON.parse(read(graphPath)); }

class Harness {
  constructor({ root = DEFAULT_ROOT, graphPath = path.join(HARNESS_DIR, 'graph.json'), clock = now } = {}) {
    this.root = root;
    this.g = loadGraph(graphPath);
    this.clock = clock;
    this.byId = new Map(this.g.nodes.map((n) => [n.id, n]));
    this.stateDir = path.join(root, this.g.workdir, '.harness');
    this.statePath = path.join(this.stateDir, 'state.json');
    this.state = fs.existsSync(this.statePath) ? JSON.parse(read(this.statePath)) : { nodes: {} };
  }
  node(id) { return this.byId.get(id) || refuse(`그래프에 없는 칸: ${id}`); }
  st(id) { return (this.state.nodes[id] ||= { status: 'pending', attempts: 0, waivers: [], history: [] }); }
  save(event) {
    fs.mkdirSync(this.stateDir, { recursive: true });
    fs.writeFileSync(this.statePath, JSON.stringify(this.state, null, 2) + '\n');
    fs.appendFileSync(path.join(this.stateDir, 'log.jsonl'), JSON.stringify({ at: this.clock(), ...event }) + '\n');
  }
  cfg(n, key) { return n[key] ?? this.g.defaults[key]; }

  // 통과 = 제작칸 done, 검사칸 pass, 사람칸 approved
  passed(id) { const s = this.st(id).status; return s === 'done' || s === 'pass' || s === 'approved'; }
  unmetNeeds(n) { return n.needs.filter((d) => !this.passed(d)); }

  // 낡음: 통과한 뒤 기반 파일이 바뀌었거나, 선행 칸이 다시 만들어졌다
  staleReason(id, seen = new Set()) {
    if (seen.has(id)) return null; seen.add(id);
    const n = this.node(id); const s = this.st(id);
    if (!this.passed(id)) return null;
    if (n.kind === 'make' && s.output_hashes) {
      const files = Object.keys(s.output_hashes);
      for (const f of files) {
        if (!fs.existsSync(path.join(this.root, f))) return `${f} 파일이 사라짐`;
        if (sha(fs.readFileSync(path.join(this.root, f))) !== s.output_hashes[f]) return `${f}가 통과 뒤에 바뀜`;
      }
    }
    if (n.kind === 'critic' && s.brief) {
      for (const [f, h] of Object.entries(s.brief.files)) {
        if (!fs.existsSync(path.join(this.root, f)) || sha(fs.readFileSync(path.join(this.root, f))) !== h) return `검사한 자료 ${f}가 바뀜`;
      }
    }
    for (const d of n.needs) {
      const ds = this.st(d);
      if (ds.passed_at && s.passed_at && ds.passed_at > s.passed_at) return `선행 칸 ${d}가 이 칸보다 나중에 다시 통과함`;
      const r = this.staleReason(d, seen);
      if (r) return `선행 칸 ${d}: ${r}`;
    }
    return null;
  }

  pass(id, extra = {}) {
    const s = this.st(id);
    Object.assign(s, extra, { passed_at: this.clock() });
  }

  // ───────────── 제작칸 ─────────────
  start(id, { run, force } = {}) {
    const n = this.node(id); const s = this.st(id);
    if (n.kind !== 'make') refuse(`${id}는 제작칸이 아니라서 start를 쓰지 않습니다 (${n.kind}).`);
    if (s.status === 'escalated' && !force) refuse(`${id}는 ${s.attempts}번 고쳐도 검사를 못 넘어 사용자 판단이 필요합니다. 사용자의 말을 --force "사용자: ..."로 남기세요.`);
    if (s.status === 'escalated' && !/^사용자:/.test(force)) refuse('반복 실패한 칸을 다시 열 때는 --force "사용자: (사용자가 한 말)" 형식이어야 합니다.');
    const unmet = this.unmetNeeds(n);
    if (unmet.length && !force) refuse(`${id}를 시작하려면 먼저 통과해야 합니다: ${unmet.join(', ')}. 꼭 필요하면 --force "이유"`);
    if (force) s.waivers.push({ what: unmet.length ? `선행 미통과 강제 시작 (${unmet.join(', ')})` : '반복 실패 후 재개', reason: force, at: this.clock() });
    Object.assign(s, { status: 'working', run: run || `run-${Date.now()}`, started_at: this.clock(), started_ms: Date.now() });
    s.history.push({ at: this.clock(), event: 'start', run: s.run });
    this.save({ cmd: 'start', id, run: s.run, force: force || null });
    return s;
  }

  done(id, { waive = {} } = {}) {
    const n = this.node(id); const s = this.st(id);
    if (n.kind !== 'make') refuse(`${id}는 제작칸이 아닙니다.`);
    if (s.status !== 'working') refuse(`${id}는 작업 중이 아닙니다 (지금: ${s.status}). 먼저 start 하세요.`);
    const problems = [];

    // 1) 내놓기로 한 결과물이 모두 있는가
    const files = expand(this.root, n.gives);
    for (const p of n.gives) if (!globFiles(this.root, p).length) problems.push(`결과물 없음: ${p}`);
    for (const [p, min] of Object.entries(n.min_files || {})) {
      const c = globFiles(this.root, p).length;
      if (c < min) problems.push(`${p}가 ${min}개 이상 필요한데 ${c}개`);
    }
    // 2) 이번 작업에서 실제로 손댔는가 (예전 파일 재활용 방지)
    const touched = files.filter((f) => mtime(this.root, f) >= s.started_ms - 1000);
    if (files.length && !touched.length) problems.push('이번 작업 시작 뒤 수정된 결과물이 하나도 없음 (예전 결과물을 그대로 낸 것으로 봄)');
    // 3) 증거 화면이 마지막 수정보다 나중에 찍혔는가
    if (n.evidence) {
      const ev = globFiles(this.root, n.evidence);
      const lastOut = files.length ? Math.max(...files.map((f) => mtime(this.root, f))) : 0;
      if (!ev.length) problems.push(`증거 화면 없음: ${n.evidence}`);
      else if (!ev.some((f) => mtime(this.root, f) >= lastOut - 1000)) problems.push('증거 화면이 마지막 수정보다 먼저 찍힘 (고친 뒤 다시 찍어야 함)');
    }
    if (problems.length) refuse(`${id} 완료 불가:\n  - ${problems.join('\n  - ')}`);

    // 4) 자동 검사 — 실패해도 이유를 남기면 넘길 수 있다 (최대 ${MAX_WAIVERS_PER_DONE}개)
    const results = (n.checks || []).map((c) => ({ c, ...runCheck(c, this, n, files) }));
    const failed = results.filter((r) => !r.ok);
    const unWaived = failed.filter((r) => !waive[r.c]);
    const used = failed.filter((r) => waive[r.c]);
    if (unWaived.length) refuse(`${id} 자동 검사 실패:\n${unWaived.map((r) => `  - ${r.c}: ${r.msg}`).join('\n')}\n고치거나, 꼭 필요하면 --waive ${unWaived[0].c}="이유"`);
    if (used.length > MAX_WAIVERS_PER_DONE) refuse(`예외 처리는 한 번에 ${MAX_WAIVERS_PER_DONE}개까지입니다. 이만큼 많이 걸리면 다시 만드는 게 맞습니다.`);
    for (const r of used) s.waivers.push({ what: `자동 검사 ${r.c} 예외 (${r.msg})`, reason: waive[r.c], at: this.clock() });

    this.pass(id, { status: 'done', done_at: this.clock(), output_hashes: hashFiles(this.root, files) });
    s.history.push({ at: this.clock(), event: 'done', run: s.run, waived: used.map((r) => r.c) });
    this.save({ cmd: 'done', id, waived: used.map((r) => r.c) });
    return results;
  }

  // ───────────── 검사칸 ─────────────
  makerOf(criticId) { return this.node(criticId).needs.find((d) => this.node(d).kind === 'make'); }
  roleCard(makerId) {
    const n = makerId && this.node(makerId);
    const r = n && n.role && this.g.roles && this.g.roles[n.role];
    return r ? { name: n.role, must: r.must, avoid: r.avoid } : null;
  }

  brief(id) {
    const n = this.node(id); const s = this.st(id);
    if (n.kind !== 'critic') refuse(`${id}는 검사칸이 아닙니다.`);
    const unmet = this.unmetNeeds(n);
    if (unmet.length) refuse(`검사할 결과물이 아직 통과 전입니다: ${unmet.join(', ')}`);
    const files = expand(this.root, n.inputs);
    if (!files.length) refuse('검사 자료가 하나도 없습니다.');
    const fileHashes = hashFiles(this.root, files);
    const makerRole = this.roleCard(this.makerOf(id));
    const hash = sha(JSON.stringify([fileHashes, n.criteria, makerRole]));
    const pass = this.cfg(n, 'critic_pass_score'); const minIssues = this.cfg(n, 'critic_min_issues');
    const md = [
      `# 검사 요청: ${n.title} (${id})`, '',
      '너는 이 결과물을 만들지 않은 독립 검사자다. 아래 파일만 보고 판단한다. 만든 사람의 설명은 받지 않는다.',
      '칭찬보다 문제를 찾는 것이 일이다. 점수는 1~5, 5는 "레퍼런스와 섞어도 구분이 안 될 만큼 좋다".', '',
      '## 볼 파일', ...files.map((f) => `- ${f}`), '',
      '## 기준', ...Object.entries(n.criteria).map(([k, v]) => `- ${k}: ${v}`), '',
      ...(makerRole ? [`## 만든 역할(${makerRole.name})이 지켜야 했던 전문가 기준`,
        '점수를 줄 때 아래를 어겼는지도 본다. 어겼으면 issues에 적는다.',
        ...makerRole.must.map((m) => `- 지킬 것: ${m}`), ...makerRole.avoid.map((m) => `- 피할 것: ${m}`), ''] : []),
      '## 답 형식 (JSON 파일로 저장)', '```json',
      JSON.stringify({
        node: id, brief_hash: hash, critic_run: '검사자 실행 ID (만든 쪽과 달라야 함)',
        scores: Object.fromEntries(Object.keys(n.criteria).map((k) => [k, { score: 3, evidence: [files[0]], note: '이 점수를 준 구체적 이유 (어느 화면의 어디)' }])),
        issues: [{ severity: 'critical | major | minor', text: '문제와 고칠 방향', evidence: [files[0]] }],
      }, null, 2), '```', '',
      `- 모든 기준에 점수, 근거 파일(위 목록 안에서), 구체적 이유를 적는다.`,
      `- 문제는 최소 ${minIssues}개 적는다 (사소한 것도 좋다).`,
      `- 통과는 코드가 정한다: 모든 점수 ${pass} 이상이고 critical 문제가 없을 때.`,
    ].join('\n');
    const briefPath = path.join(this.stateDir, 'briefs', `${id}.md`);
    fs.mkdirSync(path.dirname(briefPath), { recursive: true });
    fs.writeFileSync(briefPath, md + '\n');
    s.brief = { hash, files: fileHashes, at: this.clock() };
    s.status = 'briefed';
    this.save({ cmd: 'brief', id, hash });
    return { briefPath, hash };
  }

  verdict(id, v) {
    const n = this.node(id); const s = this.st(id);
    if (n.kind !== 'critic') refuse(`${id}는 검사칸이 아닙니다.`);
    if (!s.brief) refuse('먼저 brief를 만들어야 합니다.');
    const errs = [];
    if (v.brief_hash !== s.brief.hash) errs.push('판정이 지금 자료 묶음(brief)을 보고 쓴 것이 아님 (brief_hash 불일치)');
    for (const [f, h] of Object.entries(s.brief.files)) {
      if (!fs.existsSync(path.join(this.root, f)) || sha(fs.readFileSync(path.join(this.root, f))) !== h) errs.push(`brief 뒤에 자료가 바뀜: ${f} — brief를 다시 만드세요`);
    }
    const maker = this.makerOf(id);
    if (!v.critic_run) errs.push('critic_run이 없음');
    else if (maker && v.critic_run === this.st(maker).run) errs.push('만든 쪽과 같은 실행이 스스로 검사함 (critic_run = 제작 run)');
    const allowed = new Set(Object.keys(s.brief.files));
    const notes = [];
    for (const k of Object.keys(n.criteria)) {
      const sc = v.scores && v.scores[k];
      if (!sc) { errs.push(`기준 ${k} 점수 없음`); continue; }
      if (!Number.isInteger(sc.score) || sc.score < 1 || sc.score > 5) errs.push(`기준 ${k} 점수는 1~5 정수여야 함`);
      if (!Array.isArray(sc.evidence) || !sc.evidence.length) errs.push(`기준 ${k} 근거 파일 없음`);
      else for (const e of sc.evidence) if (!allowed.has(e)) errs.push(`기준 ${k} 근거 ${e}는 brief에 없는 파일`);
      if (!sc.note || sc.note.trim().length < 15) errs.push(`기준 ${k} 이유가 너무 짧음 (구체적으로)`);
      notes.push((sc.note || '').trim());
    }
    if (new Set(notes).size < notes.length) errs.push('여러 기준에 같은 이유를 복사해 씀');
    const minIssues = this.cfg(n, 'critic_min_issues');
    const issues = Array.isArray(v.issues) ? v.issues : [];
    if (issues.length < minIssues) errs.push(`문제를 ${minIssues}개 이상 적어야 함 (지금 ${issues.length}개)`);
    for (const [i, is] of issues.entries()) {
      if (!['critical', 'major', 'minor'].includes(is.severity)) errs.push(`문제 ${i + 1}의 severity가 잘못됨`);
      if (!is.text || is.text.trim().length < 10) errs.push(`문제 ${i + 1} 설명이 너무 짧음`);
      if (!Array.isArray(is.evidence) || !is.evidence.length || is.evidence.some((e) => !allowed.has(e))) errs.push(`문제 ${i + 1}의 근거 파일이 brief에 없음`);
    }
    if (errs.length) refuse(`판정서를 받을 수 없습니다:\n  - ${errs.join('\n  - ')}`);

    const passScore = this.cfg(n, 'critic_pass_score');
    const low = Object.entries(v.scores).filter(([k, sc]) => n.criteria[k] && sc.score < passScore).map(([k]) => k);
    const critical = issues.filter((is) => is.severity === 'critical');
    const ok = !low.length && !critical.length;
    s.verdict = { at: this.clock(), critic_run: v.critic_run, ok, low, critical: critical.length, issues: issues.map((x) => `[${x.severity}] ${x.text}`) };
    s.history.push({ at: this.clock(), event: ok ? 'pass' : 'fail', low, critical: critical.length });
    if (ok) this.pass(id, { status: 'pass' });
    else { s.status = 'fail'; this.sendBack(n.retry_to, `${id} 불합격: ${[...low, ...critical.map((c) => c.text)].join(' / ')}`); }
    this.save({ cmd: 'verdict', id, ok, low, critical: critical.length });
    return s.verdict;
  }

  sendBack(makerId, why) {
    const n = this.node(makerId); const s = this.st(makerId);
    s.attempts += 1;
    const max = this.cfg(n, 'max_retries');
    s.status = s.attempts >= max ? 'escalated' : 'redo';
    delete s.passed_at;
    s.history.push({ at: this.clock(), event: 'sent_back', why, attempt: s.attempts });
  }

  // ───────────── 사람칸 ─────────────
  human(id, decision, { quote, to } = {}) {
    const n = this.node(id); const s = this.st(id);
    if (n.kind !== 'human') refuse(`${id}는 사람칸이 아닙니다.`);
    if (!quote || quote.trim().length < 2) refuse('사용자가 한 말을 --quote로 그대로 남겨야 합니다.');
    const unmet = this.unmetNeeds(n);
    if (unmet.length) refuse(`사람에게 보여줄 준비가 안 됐습니다: ${unmet.join(', ')} 먼저 통과`);
    if (n.gate_packet) {
      const r = runCheck('gate_packet_format', this, n, [n.gate_packet]);
      if (!r.ok) refuse(`감독관의 결정 요청서가 먼저 필요합니다 (${n.gate_packet}): ${r.msg}`);
    }
    if (decision === 'approve') {
      if (n.requires_fresh) {
        const stale = this.g.nodes.map((x) => [x.id, this.staleReason(x.id)]).filter(([, r]) => r);
        if (stale.length) refuse(`낡은 칸이 있어 반영할 수 없습니다:\n${stale.map(([k, r]) => `  - ${k}: ${r}`).join('\n')}`);
        const waivers = this.g.nodes.flatMap((x) => this.st(x.id).waivers.map((w) => `${x.id}: ${w.what} — ${w.reason}`));
        s.shown_waivers = waivers;
      }
      for (const c of n.checks_after || []) {
        const r = runCheck(c, this, n, []);
        if (!r.ok) refuse(`승인 전에 기록이 필요합니다 — ${c}: ${r.msg}`);
      }
      this.pass(id, { status: 'approved', human: { decision, quote, at: this.clock() } });
    } else {
      const target = to || n.retry_to;
      if (!target) refuse('되돌릴 칸이 없습니다.');
      const ups = this.upstream(id);
      if (!ups.has(target) || this.node(target).kind !== 'make') refuse(`${target}는 이 칸 앞의 제작칸이 아닙니다.`);
      s.status = 'rejected'; s.human = { decision, quote, at: this.clock(), to: target };
      this.sendBack(target, `사용자 반려: ${quote}`);
    }
    s.history.push({ at: this.clock(), event: decision, quote });
    this.save({ cmd: decision, id, quote, to: to || null });
    return s;
  }

  upstream(id, acc = new Set()) {
    for (const d of this.node(id).needs) if (!acc.has(d)) { acc.add(d); this.upstream(d, acc); }
    return acc;
  }

  // ───────────── 현황 ─────────────
  status() {
    const rows = this.g.nodes.map((n) => {
      const s = this.st(n.id);
      const stale = this.staleReason(n.id);
      let state = s.status;
      if (!this.passed(n.id) && ['pending', 'redo', 'rejected'].includes(s.status) && !this.unmetNeeds(n).length) state = s.status === 'redo' ? 'redo(할 차례)' : 'ready(할 차례)';
      return { id: n.id, title: n.title, kind: n.kind, state, stale, attempts: s.attempts, waivers: s.waivers };
    });
    return rows;
  }
}

// ───────────────────────── 자동 검사 ─────────────────────────
function textOf(h, files, exts) { return files.filter((f) => exts.some((e) => f.endsWith(e))).map((f) => read(path.join(h.root, f))).join('\n'); }
function principleIds(h) {
  const p = path.join(h.root, h.g.principles_file);
  if (!fs.existsSync(p)) return { all: [], must: [] };
  const rows = read(p).split('\n').map((l) => l.match(/^- (P\d+)\s*(\(필수\))?/)).filter(Boolean);
  return { all: rows.map((m) => m[1]), must: rows.filter((m) => m[2]).map((m) => m[1]) };
}
function pngFirstPixelAlpha(buf) {
  if (buf.slice(0, 8).toString('hex') !== '89504e470d0a1a0a') return { err: 'PNG 파일이 아님' };
  let off = 8; let ihdr; const idat = [];
  while (off < buf.length) {
    const len = buf.readUInt32BE(off); const type = buf.toString('ascii', off + 4, off + 8);
    const data = buf.slice(off + 8, off + 8 + len);
    if (type === 'IHDR') ihdr = { depth: data[8], color: data[9] };
    if (type === 'IDAT') idat.push(data);
    if (type === 'IEND') break;
    off += 12 + len;
  }
  if (!ihdr) return { err: 'IHDR 없음' };
  if (ihdr.depth !== 8 || ![4, 6].includes(ihdr.color)) return { err: `투명 채널이 없는 PNG (color type ${ihdr.color}, depth ${ihdr.depth})` };
  const raw = zlib.inflateSync(Buffer.concat(idat));
  // 첫 줄 첫 픽셀은 어떤 필터든 원래 값 그대로다.
  return { alpha: ihdr.color === 6 ? raw[1 + 3] : raw[1 + 1] };
}

const CHECKS = {
  page_basic(h, n, files) {
    const bad = files.filter((f) => f.endsWith('.html')).filter((f) => {
      const t = read(path.join(h.root, f));
      return !/name=["']viewport["']/.test(t) || !/<html[^>]*lang=["']ko["']/.test(t) || !/<title>[^<]+<\/title>/.test(t);
    });
    return bad.length ? { ok: false, msg: `viewport/lang="ko"/title 빠짐: ${bad.join(', ')}` } : { ok: true };
  },
  refs_count(h, n, files) {
    const t = textOf(h, files, ['.html']);
    const ids = new Set([...t.matchAll(/data-ref=["'](R\d+)["']/g)].map((m) => m[1]));
    return ids.size >= 10 ? { ok: true } : { ok: false, msg: `레퍼런스가 ${ids.size}개 (10개 이상 필요, data-ref="R1" 형식)` };
  },
  principles_format(h, n, files) {
    const board = textOf(h, files, ['.html']);
    const refIds = new Set([...board.matchAll(/data-ref=["'](R\d+)["']/g)].map((m) => m[1]));
    const p = path.join(h.root, h.g.principles_file);
    if (!fs.existsSync(p)) return { ok: false, msg: '원리 파일 없음' };
    const rows = read(p).split('\n').filter((l) => /^- P\d+/.test(l));
    const bad = rows.filter((l) => { const m = l.match(/\[(R\d+(?:\s*,\s*R\d+)*)\]/); return !m || m[1].split(/\s*,\s*/).some((r) => !refIds.has(r)); });
    const must = rows.filter((l) => l.includes('(필수)')).length;
    if (rows.length < 8) return { ok: false, msg: `원리가 ${rows.length}개 (8개 이상)` };
    if (bad.length) return { ok: false, msg: `근거 레퍼런스가 없거나 보드에 없는 원리: ${bad.map((l) => l.slice(2, 6)).join(', ')}` };
    if (must < 3) return { ok: false, msg: `(필수) 원리가 ${must}개 (3개 이상)` };
    return { ok: true };
  },
  png_transparent(h, n, files) {
    const bad = files.filter((f) => f.endsWith('.png')).map((f) => [f, pngFirstPixelAlpha(fs.readFileSync(path.join(h.root, f)))]).filter(([, r]) => r.err || r.alpha !== 0);
    return bad.length ? { ok: false, msg: bad.map(([f, r]) => `${f}: ${r.err || '모서리가 투명하지 않음 (배경이 남아 있음)'}`).join('; ') } : { ok: true };
  },
  rabbit_size(h, n, files) {
    const big = files.filter((f) => f.endsWith('.png') && fs.statSync(path.join(h.root, f)).size > 600 * 1024);
    return big.length ? { ok: false, msg: `600KB 넘는 원본: ${big.join(', ')}` } : { ok: true };
  },
  font_pretendard(h, n, files) {
    const t = textOf(h, files, ['.html', '.css']) + '\n' + linkedCss(h, files);
    const used = /font-family[^;]*Pretendard/i.test(t);
    const loaded = /@font-face[\s\S]*?Pretendard/i.test(t) || /<link[^>]+pretendard/i.test(t);
    return used && loaded ? { ok: true } : { ok: false, msg: used ? 'Pretendard를 쓰지만 불러오는 코드가 없음' : 'Pretendard 글꼴을 쓰지 않음 (기본 글꼴 금지)' };
  },
  uses_tokens(h, n, files) {
    const html = files.filter((f) => f.endsWith('.html'));
    const noLink = html.filter((f) => !/tokens\.css/.test(read(path.join(h.root, f))));
    if (noLink.length) return { ok: false, msg: `tokens.css를 연결하지 않은 페이지: ${noLink.join(', ')}` };
    const tokenFile = files.find((f) => f.endsWith('tokens.css')) || 'design-lab/system/tokens.css';
    if (fs.existsSync(path.join(h.root, tokenFile))) {
      const vars = (read(path.join(h.root, tokenFile)).match(/--[\w-]+\s*:/g) || []).length;
      if (vars < 10) return { ok: false, msg: `tokens.css 변수가 ${vars}개뿐 (10개 이상)` };
    }
    const others = files.filter((f) => (f.endsWith('.html') || f.endsWith('.css')) && !f.endsWith('tokens.css'));
    const lits = others.flatMap((f) => (read(path.join(h.root, f)).replace(/<svg[\s\S]*?<\/svg>/g, '').match(/#[0-9a-fA-F]{3,8}\b|rgba?\(|hsla?\(/g) || []).map((m) => `${f}:${m}`));
    return lits.length > 2 ? { ok: false, msg: `tokens 밖에서 색을 직접 쓴 곳 ${lits.length}개 (예: ${lits.slice(0, 3).join(', ')})` } : { ok: true };
  },
  press_states(h, n, files) {
    const t = textOf(h, files, ['.html', '.css']) + '\n' + linkedCss(h, files);
    // div로 만든 버튼·선택지도 누르는 요소로 본다.
    if (!/<button|role=["']button|class=["'][^"']*\b(btn|cta|chip|button|seg|choice|option)\b/.test(t)) return { ok: true };
    return /:active|\.is-pressed|pointerdown/.test(t) ? { ok: true } : { ok: false, msg: '버튼을 눌렀을 때의 반응(:active 등)이 없음' };
  },
  reduced_motion(h, n, files) {
    const t = textOf(h, files, ['.html', '.css', '.js']) + '\n' + linkedCss(h, files);
    return /prefers-reduced-motion/.test(t) ? { ok: true } : { ok: false, msg: '움직임 줄이기 설정(prefers-reduced-motion) 처리 없음' };
  },
  motion_variants(h, n, files) {
    const f = files.find((x) => x.endsWith('motion.json'));
    if (!f) return { ok: false, msg: 'motion.json 없음' };
    let m; try { m = JSON.parse(read(path.join(h.root, f))); } catch (e) { return { ok: false, msg: `motion.json 형식 오류: ${e.message}` }; }
    const items = m.items || [];
    if (items.length < 5) return { ok: false, msg: `움직임 항목 ${items.length}개 (5개 이상)` };
    const bad = items.filter((it) => !Array.isArray(it.variants) || it.variants.length < 2 || it.variants.some((v) => !v.id || !(v.duration_ms >= 50 && v.duration_ms <= 2000) || !v.easing));
    return bad.length ? { ok: false, msg: `버전 2개 이상·시간(50~2000ms)·곡선이 필요한 항목: ${bad.map((b) => b.id).join(', ')}` } : { ok: true };
  },
  motion_chosen(h) {
    const ps = [path.join(h.g.workdir, 'motion', 'motion.json'), path.join(h.g.workdir, 'art', 'rabbit', 'rabbit-motion.json')];
    const bad = [];
    for (const p of ps) {
      if (!fs.existsSync(path.join(h.root, p))) { bad.push(`${p} 없음`); continue; }
      for (const it of JSON.parse(read(path.join(h.root, p))).items || []) if (!it.variants.some((v) => v.id === it.chosen)) bad.push(`${path.basename(p)}:${it.id}`);
    }
    return bad.length ? { ok: false, msg: `사용자가 고른 버전(chosen)이 없음: ${bad.join(', ')}` } : { ok: true };
  },
  // 움직임 증거: 항목마다 최소 한 버전은 시간대 3곳 이상을 찍은 연속 사진이 있어야 한다.
  motion_frames(h, n, files) {
    const f = files.find((x) => x.endsWith('motion.json'));
    if (!f || !n.evidence) return { ok: false, msg: 'motion.json 또는 증거 경로 없음' };
    const items = (JSON.parse(read(path.join(h.root, f))).items || []).map((i) => i.id);
    const frames = globFiles(h.root, n.evidence).map((p) => path.basename(p).match(/^(.+?)-([^-]+)-t(\d+)\.png$/)).filter(Boolean);
    const missing = items.filter((id) => {
      const byVariant = {};
      frames.filter((m) => m[1] === id).forEach((m) => { (byVariant[m[2]] ||= new Set()).add(m[3]); });
      return !Object.values(byVariant).some((s) => s.size >= 3);
    });
    return missing.length ? { ok: false, msg: `연속 사진(<항목>-<버전>-t<ms>.png, 시간 3곳 이상)이 없는 항목: ${missing.join(', ')}` } : { ok: true };
  },
  frames_present(h, n) {
    const c = n.evidence ? globFiles(h.root, n.evidence).filter((p) => /-t\d+\.png$/.test(p)).length : 0;
    return c >= 6 ? { ok: true } : { ok: false, msg: `움직임 연속 사진(-t<ms>.png)이 ${c}장 (6장 이상)` };
  },
  // 화면에서는 확정된 움직임 변수만 쓴다: 시간·곡선을 직접 쓰면 실패.
  motion_tokens_only(h, n, files) {
    const bad = [];
    for (const f of files.filter((x) => (x.endsWith('.html') || x.endsWith('.css')) && !/tokens\.css$|motion/.test(x))) {
      const t = read(path.join(h.root, f));
      for (const m of t.matchAll(/(transition|animation)(-duration|-timing-function|-delay)?\s*:\s*([^;}"]+)/g)) {
        if (/\d+(\.\d+)?m?s\b|cubic-bezier\(/.test(m[3].replace(/var\([^)]*\)/g, ''))) bad.push(`${f}: ${m[0].trim().slice(0, 50)}`);
      }
    }
    return bad.length ? { ok: false, msg: `움직임 변수 대신 시간·곡선을 직접 씀 ${bad.length}곳 (예: ${bad.slice(0, 2).join(' / ')})` } : { ok: true };
  },
  // 저가폰에서 끊기는 움직임 금지: transform·opacity 외 속성을 움직이면 실패.
  gpu_friendly(h, n, files) {
    const heavy = /\b(width|height|top|left|right|bottom|margin[\w-]*|padding[\w-]*|box-shadow|font-size|border-width)\b/;
    const bad = [];
    for (const f of files.filter((x) => x.endsWith('.html') || x.endsWith('.css'))) {
      const t = read(path.join(h.root, f));
      for (const kf of t.matchAll(/@keyframes\s+([\w-]+)\s*\{([\s\S]*?\})\s*\}/g)) {
        const props = [...kf[2].matchAll(/([\w-]+)\s*:/g)].map((m) => m[1]).filter((p) => heavy.test(p));
        if (props.length) bad.push(`${f} @keyframes ${kf[1]}: ${[...new Set(props)].join(',')}`);
      }
      for (const tr of t.matchAll(/transition(-property)?\s*:\s*([^;}"]+)/g)) {
        if (/\ball\b/.test(tr[2]) || heavy.test(tr[2].replace(/var\([^)]*\)/g, ''))) bad.push(`${f} transition: ${tr[2].trim().slice(0, 40)}`);
      }
    }
    return bad.length ? { ok: false, msg: `transform·opacity 외 속성을 움직임 (끊김 위험): ${bad.slice(0, 3).join(' / ')}` } : { ok: true };
  },
  // 설계도: 1~3단이 있고, 2단 장면 대본에 기능이 빠짐없이 있고, 3단은 2단을 근거로 단다.
  bible_format(h, n, files) {
    const f = files.find((x) => x.endsWith('BIBLE.md')) || h.g.bible_file;
    if (!f || !fs.existsSync(path.join(h.root, f))) return { ok: false, msg: '설계도 파일 없음' };
    const t = read(path.join(h.root, f));
    const errs = [];
    for (const s of ['## 1단', '## 2단', '## 3단']) if (!t.includes(s)) errs.push(`'${s}' 절이 없음`);
    const sec2 = (t.split('## 2단')[1] || '').split('## 3단')[0];
    const sec3 = t.split('## 3단')[1] || '';
    for (const k of Object.keys(h.g.features || {})) if (!new RegExp(`^\\|\\s*${k}\\b`, 'm').test(sec2)) errs.push(`2단 장면 대본에 ${k} 행이 없음`);
    const cites = (sec3.match(/근거:/g) || []).length;
    if (cites < 3) errs.push(`3단 표현 언어의 근거 표시(근거:)가 ${cites}개 (3개 이상, 2단의 어느 장면을 위한 것인지)`);
    return errs.length ? { ok: false, msg: errs.slice(0, 4).join('; ') } : { ok: true };
  },
  // 감독관의 결정 요청서: 사용자가 무엇을 왜 정하는지 한 장으로 정리돼 있어야 한다.
  gate_packet_format(h, n, files) {
    const packets = files.filter((x) => /gates\/[^/]+\.md$/.test(x));
    if (!packets.length) return { ok: false, msg: '결정 요청서(design-lab/gates/*.md)가 없음' };
    const errs = [];
    for (const f of packets) {
      if (!fs.existsSync(path.join(h.root, f))) { errs.push(`${f} 없음`); continue; }
      const t = read(path.join(h.root, f));
      const miss = ['## 결정할 것', '## 선택지', '## 추천', '## 영향'].filter((s) => !t.includes(s));
      if (miss.length) errs.push(`${f}: ${miss.join(', ')} 빠짐`);
    }
    return errs.length ? { ok: false, msg: errs.join('; ') } : { ok: true };
  },
  mockup_chosen(h) {
    const p = path.join(h.root, h.g.workdir, 'mockups', 'CHOSEN.md');
    if (!fs.existsSync(p)) return { ok: false, msg: 'mockups/CHOSEN.md에 고른 시안이 적혀 있지 않음' };
    const names = [...read(p).matchAll(/([\w.-]+\.png)/g)].map((m) => m[1]);
    const ok = names.some((nm) => fs.existsSync(path.join(h.root, h.g.workdir, 'mockups', nm)));
    return ok ? { ok: true } : { ok: false, msg: 'CHOSEN.md가 실제 있는 시안 파일을 가리키지 않음' };
  },
  people_recorded(h) { return peopleFile(h, 'preview.md'); },
  people_final(h) { return peopleFile(h, 'people.md'); },
  copy_rules(h, n, files) {
    const f = files.find((x) => x.endsWith('lines.json'));
    if (!f) return { ok: false, msg: 'lines.json 없음' };
    let c; try { c = JSON.parse(read(path.join(h.root, f))); } catch (e) { return { ok: false, msg: `lines.json 형식 오류: ${e.message}` }; }
    const base = ['무조건', '반드시', '큰일', '저주', '재앙', '불행', '죽음', '파멸'];
    const banned = [...new Set([...base, ...(c.banned || [])])];
    const lines = c.lines || [];
    const errs = [];
    if (lines.length < 15) errs.push(`문구 ${lines.length}개 (15개 이상)`);
    if ((c.banned || []).length < 5) errs.push('직접 정한 금지어가 5개 미만');
    for (const l of lines) {
      if (!l.id || !l.text || !l.where) { errs.push(`id/text/where 빠짐: ${JSON.stringify(l).slice(0, 40)}`); continue; }
      const hit = banned.find((b) => l.text.includes(b));
      if (hit) errs.push(`${l.id}: 금지어 '${hit}'`);
      if (/^btn_/.test(l.id) && l.text.length > 10) errs.push(`${l.id}: 버튼 글자 10자 초과`);
      if (l.text.length > 60) errs.push(`${l.id}: 60자 초과`);
    }
    return errs.length ? { ok: false, msg: errs.slice(0, 4).join('; ') } : { ok: true };
  },
  trace_principles(h, n, files) {
    const tr = files.find((f) => f.endsWith('TRACE.md'));
    if (!tr) return { ok: false, msg: 'TRACE.md 없음' };
    const t = read(path.join(h.root, tr));
    const { all, must } = principleIds(h);
    if (!all.length) return { ok: false, msg: '원리 파일이 비어 있어 대조할 수 없음' };
    const cited = new Set([...t.matchAll(/\bP\d+\b/g)].map((m) => m[0]));
    const missingMust = must.filter((p) => !cited.has(p));
    const cover = all.filter((p) => cited.has(p)).length / all.length;
    if (missingMust.length) return { ok: false, msg: `(필수) 원리를 어디에 썼는지 안 적음: ${missingMust.join(', ')}` };
    if (cover < 0.6) return { ok: false, msg: `원리의 ${Math.round(cover * 100)}%만 적용 기록 (60% 이상)` };
    return { ok: true };
  },
  home_size(h, n, files) {
    const page = files.find((f) => f.endsWith('home.html'));
    if (!page) return { ok: false, msg: 'home.html 없음' };
    const dir = path.dirname(page); const t = read(path.join(h.root, page));
    const refs = [...t.matchAll(/(?:src|href)=["']([^"'#?]+)["']/g)].map((m) => m[1]).filter((r) => !/^(https?:|data:|mailto:)/.test(r));
    const all = [page, ...refs.map((r) => path.posix.join(dir, r))].filter((f) => fs.existsSync(path.join(h.root, f)));
    const total = all.reduce((a, f) => a + fs.statSync(path.join(h.root, f)).size, 0);
    return total <= 300 * 1024 ? { ok: true } : { ok: false, msg: `첫 화면 총 ${Math.round(total / 1024)}KB (300KB 이하)` };
  },
};
function linkedCss(h, files) {
  return files.filter((f) => f.endsWith('.html')).flatMap((f) => {
    const t = read(path.join(h.root, f));
    return [...t.matchAll(/<link[^>]+href=["']([^"']+\.css)["']/g)].map((m) => path.posix.join(path.dirname(f), m[1]))
      .filter((p) => fs.existsSync(path.join(h.root, p))).map((p) => read(path.join(h.root, p)));
  }).join('\n');
}
function peopleFile(h, name) {
  const p = path.join(h.root, h.g.workdir, 'tests', name);
  if (!fs.existsSync(p)) return { ok: false, msg: `${h.g.workdir}/tests/${name} 기록이 없음` };
  const c = (read(p).match(/^\s*-\s*참가자\s*\d+/gm) || []).length;
  return c >= 5 ? { ok: true } : { ok: false, msg: `참가자 기록이 ${c}명 (5명 이상, '- 참가자 N: ...' 형식)` };
}

// 규칙 파일(그래프·하네스·사용법, 확정된 설계도)을 바꾸면 CHANGES.md에 기록과 사용자 승인 문구가 있어야 한다.
const GUARDED = ['graph.json', 'harness.js', 'SKILL.md'];
function guardChanges(root, changed, { bibleLocked = false, bibleFile = 'design-lab/BIBLE.md', harnessRel } = {}) {
  const rel = harnessRel || path.relative(root, HARNESS_DIR).split(path.sep).join('/');
  const norm = changed.map((x) => x.replace(/\\/g, '/'));
  const guarded = norm.filter((x) => GUARDED.some((g) => x === `${rel}/${g}`) || (bibleLocked && x === bibleFile));
  if (!guarded.length) return { ok: true, msg: '규칙 파일 변경 없음' };
  const changesRel = `${rel}/CHANGES.md`;
  if (!norm.includes(changesRel)) return { ok: false, msg: `규칙 파일(${guarded.join(', ')})이 바뀌었는데 ${changesRel}에 기록이 없음` };
  const t = read(path.join(root, changesRel));
  const top = (t.split(/^## /m)[1] || '');
  if (!/^승인:\s*".{2,}"/m.test(top)) return { ok: false, msg: 'CHANGES.md 맨 위 기록에 \'승인: "사용자가 한 말"\' 줄이 없음' };
  return { ok: true, msg: `규칙 변경 ${guarded.length}건, 기록·승인 있음` };
}

// 감독관 보고서 — 항상 같은 형식. 사용자는 이것 한 장만 보면 된다.
function report(h) {
  const rows = h.status();
  const passed = rows.filter((r) => h.passed(r.id)).length;
  const out = [];
  out.push(`# 감독관 보고 (${h.clock().slice(0, 10)})`, '');
  out.push(`진행: ${passed}/${rows.length}칸 통과`);
  const bible = h.g.bible_file && fs.existsSync(path.join(h.root, h.g.bible_file));
  out.push(`설계도: ${bible ? h.g.bible_file : '아직 없음'}${h.byId.has('bible_pick') && h.passed('bible_pick') ? ' (사용자 확정)' : bible ? ' (확정 전)' : ''}`, '');
  const now = rows.filter((r) => /working|briefed/.test(r.state));
  const next = rows.filter((r) => /할 차례/.test(r.state) && r.kind !== 'human');
  const humans = rows.filter((r) => r.kind === 'human' && /할 차례/.test(r.state));
  const esc = rows.filter((r) => r.state === 'escalated');
  out.push('## 지금 하는 일', ...(now.length ? now.map((r) => `- ${r.id} ${r.title}`) : ['- 없음']), '');
  out.push('## 다음 할 일', ...(next.length ? next.map((r) => `- ${r.id} ${r.title}`) : ['- 없음']), '');
  out.push('## 사용자 결정 기다림', ...(humans.length || esc.length ? [
    ...humans.map((r) => { const n = h.node(r.id); return `- ${r.id} ${r.title}${n.gate_packet ? ` — 요청서: ${n.gate_packet}${fs.existsSync(path.join(h.root, n.gate_packet)) ? '' : ' (아직 없음)'}` : ''}`; }),
    ...esc.map((r) => `- ${r.id}: ${r.attempts}번 고쳐도 검사 불합격 — 계속할지 사용자 판단 필요`),
  ] : ['- 없음']), '');
  const w = rows.flatMap((r) => r.waivers.map((x) => `- ${r.id}: ${x.what} — 이유: ${x.reason}`));
  out.push('## 예외 처리 (넘긴 검사)', ...(w.length ? w : ['- 없음']), '');
  const st = rows.filter((r) => r.stale);
  out.push('## 낡은 칸 (통과 뒤 바뀜)', ...(st.length ? st.map((r) => `- ${r.id}: ${r.stale}`) : ['- 없음']), '');
  const logp = path.join(h.stateDir, 'log.jsonl');
  const logs = fs.existsSync(logp) ? read(logp).trim().split('\n').filter(Boolean).slice(-5).map((l) => JSON.parse(l)) : [];
  out.push('## 최근 기록', ...(logs.length ? logs.map((l) => `- ${l.at.slice(0, 16).replace('T', ' ')} ${l.cmd} ${l.id}${l.quote ? ` "${l.quote}"` : ''}`) : ['- 없음']));
  return out.join('\n');
}
function runCheck(name, h, n, files) {
  if (name.startsWith('cmd:')) {
    try { execSync(name.slice(4), { cwd: h.root, stdio: 'pipe', timeout: 15 * 60 * 1000 }); return { ok: true }; }
    catch (e) { return { ok: false, msg: `명령 실패: ${String(e.stderr || e.message).slice(0, 300)}` }; }
  }
  const fn = CHECKS[name];
  if (!fn) return { ok: false, msg: `모르는 검사: ${name}` };
  try { return fn(h, n, files); } catch (e) { return { ok: false, msg: `검사 중 오류: ${e.message}` }; }
}

// ───────────────────────── 그래프 구조 검사 ─────────────────────────
function validateGraph(g) {
  const errors = [];
  const ids = new Set();
  for (const n of g.nodes) {
    if (ids.has(n.id)) errors.push(`칸 id 중복: ${n.id}`);
    ids.add(n.id);
    if (!['make', 'critic', 'human'].includes(n.kind)) errors.push(`${n.id}: kind는 make/critic/human`);
  }
  const byId = new Map(g.nodes.map((n) => [n.id, n]));
  for (const n of g.nodes) {
    for (const d of n.needs) if (!byId.has(d)) errors.push(`${n.id}: 없는 선행 칸 ${d}`);
    if (n.kind === 'make' && !(n.gives || []).length) errors.push(`${n.id}: 제작칸은 결과물(gives)이 있어야 함`);
    if (n.kind === 'make' && !n.evidence && !n.doc_only) errors.push(`${n.id}: 제작칸은 증거(evidence)가 있어야 함`);
    if (g.features && n.kind === 'make') {
      if (!(n.serves || []).length) errors.push(`${n.id}: 설계도의 어느 기능(F번호)을 위한 칸인지 serves가 없음`);
      for (const f of n.serves || []) if (!g.features[f]) errors.push(`${n.id}: 없는 기능 ${f}`);
    }
    if (n.kind === 'make' && g.roles && (!n.role || !g.roles[n.role])) errors.push(`${n.id}: 역할 카드가 없는 역할 '${n.role}'`);
    if (n.kind === 'make' && g.roles && n.role && g.roles[n.role] && !((g.roles[n.role].must || []).length >= 2)) errors.push(`${n.id}: 역할 '${n.role}'의 전문가 기준(must)이 2개 미만`);
    if (n.kind === 'critic') {
      if (!(n.inputs || []).length) errors.push(`${n.id}: 검사칸은 inputs가 있어야 함`);
      if (!n.criteria || Object.keys(n.criteria).length < 3) errors.push(`${n.id}: 검사 기준이 3개 이상 필요`);
      if (!n.needs.some((d) => byId.get(d)?.kind === 'make')) errors.push(`${n.id}: 검사칸 앞에 제작칸이 있어야 함`);
    }
    if ((n.kind === 'critic' || (n.kind === 'human' && n.retry_to)) && n.retry_to) {
      const t = byId.get(n.retry_to);
      if (!t || t.kind !== 'make') errors.push(`${n.id}: retry_to는 제작칸이어야 함`);
    }
    if (n.kind === 'critic' && !n.retry_to) errors.push(`${n.id}: 검사칸은 불합격 시 돌아갈 칸(retry_to)이 있어야 함`);
    for (const c of [...(n.checks || []), ...(n.checks_after || [])]) if (!c.startsWith('cmd:') && !CHECKS[c]) errors.push(`${n.id}: 모르는 검사 ${c}`);
  }
  // 설계도의 기능이 하나도 빠짐없이 제작칸에 연결됐는지 (F3·F4·F7이 빠졌던 구멍을 막는다)
  if (g.features) {
    const served = new Set(g.nodes.filter((n) => n.kind === 'make' && n.id !== 'bible').flatMap((n) => n.serves || []));
    for (const f of Object.keys(g.features)) if (!served.has(f)) errors.push(`기능 ${f}(${g.features[f]})를 만드는 칸이 없음`);
  }
  // 순환 검사
  const color = new Map();
  const visit = (id, stack) => {
    if (color.get(id) === 1) { errors.push(`순환: ${[...stack, id].join(' → ')}`); return; }
    if (color.get(id) === 2) return;
    color.set(id, 1);
    for (const d of byId.get(id)?.needs || []) visit(d, [...stack, id]);
    color.set(id, 2);
  };
  g.nodes.forEach((n) => visit(n.id, []));
  // retry_to가 실제로 앞쪽 칸인지
  const ups = (id, acc = new Set()) => { for (const d of byId.get(id)?.needs || []) if (!acc.has(d)) { acc.add(d); ups(d, acc); } return acc; };
  for (const n of g.nodes) if (n.retry_to && !ups(n.id).has(n.retry_to)) errors.push(`${n.id}: retry_to ${n.retry_to}가 이 칸보다 앞에 있지 않음`);
  // 모든 칸이 마지막 칸으로 이어지는지
  const sinks = g.nodes.filter((n) => !g.nodes.some((m) => m.needs.includes(n.id)));
  if (sinks.length !== 1) errors.push(`끝 칸이 하나여야 함 (지금: ${sinks.map((s) => s.id).join(', ')})`);
  // 모든 제작칸 뒤에 검사칸이나 사람칸이 있는지 (검사 없이 통과하는 제작물 금지)
  //    단, 취향이 아니라 숫자로만 판정하는 칸(auto_only)은 자동 검사가 곧 관문이다.
  for (const n of g.nodes.filter((x) => x.kind === 'make' && !x.auto_only)) {
    const after = g.nodes.filter((m) => m.needs.includes(n.id));
    if (!after.some((m) => m.kind !== 'make')) errors.push(`${n.id}: 뒤에 검사칸이나 사람칸이 없음 (검사 없이 다음 제작으로 넘어감)`);
  }
  return errors;
}

// ───────────────────────── 자체 시험 ─────────────────────────
function selftest() {
  const os = require('os');
  const results = [];
  const t = (name, fn) => { try { fn(); results.push(['PASS', name]); } catch (e) { results.push(['FAIL', `${name} — ${e.message}`]); } };
  const expectRefuse = (fn, re) => { try { fn(); } catch (e) { if (e instanceof Refuse && (!re || re.test(e.message))) return; throw new Error(`다른 오류: ${e.message}`); } throw new Error('막혀야 하는데 통과함'); };

  const mk = () => {
    const root = fs.mkdtempSync(path.join(os.tmpdir(), 'harness-'));
    const graph = {
      name: 't', version: 3, workdir: 'lab', principles_file: 'lab/p.md',
      defaults: { max_retries: 2, critic_pass_score: 4, critic_min_issues: 2 },
      nodes: [
        { id: 'a', title: 'A', kind: 'make', needs: [], gives: ['lab/a.html'], evidence: 'lab/ev/a*.png', checks: ['page_basic'] },
        { id: 'ac', title: 'A검사', kind: 'critic', needs: ['a'], inputs: ['lab/ev/a*.png'], criteria: { x: 'x', y: 'y', z: 'z' }, retry_to: 'a' },
        { id: 'h', title: '사람', kind: 'human', needs: ['ac'], retry_to: 'a' },
        { id: 'b', title: 'B', kind: 'make', needs: ['h'], gives: ['lab/b.html'], evidence: 'lab/ev/b*.png', checks: [] },
        { id: 'bc', title: 'B검사', kind: 'critic', needs: ['b'], inputs: ['lab/ev/b*.png'], criteria: { x: 'x', y: 'y', z: 'z' }, retry_to: 'b' },
        { id: 'end', title: '반영', kind: 'human', needs: ['bc'], requires_fresh: true },
      ],
    };
    const gp = path.join(root, 'graph.json');
    fs.writeFileSync(gp, JSON.stringify(graph));
    fs.mkdirSync(path.join(root, 'lab', 'ev'), { recursive: true });
    const H = () => new Harness({ root, graphPath: gp });
    const write = (f, c) => { fs.writeFileSync(path.join(root, f), c); };
    const page = '<html lang="ko"><head><meta name="viewport" content="width=device-width"><title>t</title></head><body></body></html>';
    const goodVerdict = (h, id, run = 'critic-1') => ({
      node: id, brief_hash: h.st(id).brief.hash, critic_run: run,
      scores: { x: { score: 4, evidence: [Object.keys(h.st(id).brief.files)[0]], note: '첫 화면 제목 크기 차이가 분명함' },
        y: { score: 5, evidence: [Object.keys(h.st(id).brief.files)[0]], note: '버튼 눌림 반응이 부드럽고 자연스러움' },
        z: { score: 4, evidence: [Object.keys(h.st(id).brief.files)[0]], note: '여백이 넉넉해서 답답하지 않음' } },
      issues: [{ severity: 'minor', text: '안내 문구가 조금 길어요', evidence: [Object.keys(h.st(id).brief.files)[0]] },
        { severity: 'minor', text: '아이콘 굵기가 글자와 다름', evidence: [Object.keys(h.st(id).brief.files)[0]] }],
    });
    const makeA = (h) => { h.start('a', { run: 'maker-1' }); write('lab/a.html', page); write('lab/ev/a1.png', 'x'); return h.done('a'); };
    return { root, gp, H, write, page, goodVerdict, makeA };
  };

  t('실제 그래프 구조가 올바르다', () => { const e = validateGraph(loadGraph(path.join(HARNESS_DIR, 'graph.json'))); if (e.length) throw new Error(e.join('; ')); });
  t('검사 없이 끝나는 제작칸은 구조 검사에서 걸린다', () => {
    const g = { nodes: [{ id: 'm', kind: 'make', needs: [], gives: ['x'], evidence: 'e' }, { id: 'n', kind: 'make', needs: ['m'], gives: ['y'], evidence: 'e' }, { id: 'z', kind: 'human', needs: ['n'] }] };
    if (!validateGraph(g).some((e) => e.includes('m: 뒤에 검사칸'))) throw new Error('못 잡음');
  });
  t('선행 칸을 건너뛰면 막히고, 이유를 남기면 열리며 그 이유가 기록된다', () => {
    const { H } = mk(); const h = H();
    expectRefuse(() => h.start('b'), /먼저 통과/);
    h.start('b', { force: '디자인 규칙과 별개로 미리 해 봄' });
    if (!h.st('b').waivers.length) throw new Error('예외 기록 없음');
  });
  t('결과물 없이 완료하면 막힌다', () => { const { H } = mk(); const h = H(); h.start('a'); expectRefuse(() => h.done('a'), /결과물 없음/); });
  t('예전 결과물을 그대로 내면 막힌다', () => {
    const { H, write, page, root } = mk(); write('lab/a.html', page); write('lab/ev/a1.png', 'x');
    const old = Date.now() / 1000 - 3600; fs.utimesSync(path.join(root, 'lab/a.html'), old, old); fs.utimesSync(path.join(root, 'lab/ev/a1.png'), old, old);
    const h = H(); h.start('a'); expectRefuse(() => h.done('a'), /예전 결과물/);
  });
  t('고친 뒤 화면을 다시 안 찍으면 막힌다', () => {
    const { H, write, page, root } = mk(); const h = H(); h.start('a');
    write('lab/ev/a1.png', 'x'); const old = Date.now() / 1000 - 600; fs.utimesSync(path.join(root, 'lab/ev/a1.png'), old, old);
    write('lab/a.html', page); expectRefuse(() => h.done('a'), /증거 화면이 마지막 수정보다 먼저/);
  });
  t('자동 검사 실패는 막히고, 이유를 남기면 넘어가며 기록된다', () => {
    const { H, write } = mk(); const h = H(); h.start('a'); write('lab/a.html', '<html><title>t</title></html>'); write('lab/ev/a1.png', 'x');
    expectRefuse(() => h.done('a'), /page_basic/);
    h.done('a', { waive: { page_basic: '임시 페이지' } });
    if (!h.st('a').waivers.some((w) => w.what.includes('page_basic'))) throw new Error('예외 기록 없음');
  });
  t('만든 쪽이 스스로 검사하면 막힌다', () => {
    const { H, makeA, goodVerdict } = mk(); const h = H(); makeA(h); h.brief('ac');
    expectRefuse(() => h.verdict('ac', goodVerdict(h, 'ac', 'maker-1')), /스스로 검사/);
  });
  t('자료 묶음(brief)을 안 보고 쓴 판정서는 막힌다', () => {
    const { H, makeA, goodVerdict } = mk(); const h = H(); makeA(h); h.brief('ac');
    const v = goodVerdict(h, 'ac'); v.brief_hash = 'deadbeef'; expectRefuse(() => h.verdict('ac', v), /brief_hash/);
  });
  t('brief 뒤에 화면을 몰래 바꾸면 판정서가 막힌다', () => {
    const { H, makeA, goodVerdict, write } = mk(); const h = H(); makeA(h); h.brief('ac'); const v = goodVerdict(h, 'ac');
    write('lab/ev/a1.png', 'changed'); expectRefuse(() => h.verdict('ac', v), /자료가 바뀜/);
  });
  t('도장만 찍는 판정서(문제 없음, 같은 이유 복사, 목록 밖 근거)는 막힌다', () => {
    const { H, makeA, goodVerdict } = mk(); const h = H(); makeA(h); h.brief('ac');
    const v1 = goodVerdict(h, 'ac'); v1.issues = []; expectRefuse(() => h.verdict('ac', v1), /문제를 2개 이상/);
    const v2 = goodVerdict(h, 'ac'); v2.scores.y.note = v2.scores.x.note; v2.scores.z.note = v2.scores.x.note; expectRefuse(() => h.verdict('ac', v2), /복사/);
    const v3 = goodVerdict(h, 'ac'); v3.scores.x.evidence = ['lab/secret.png']; expectRefuse(() => h.verdict('ac', v3), /brief에 없는/);
  });
  t('통과는 판정서의 주장이 아니라 점수로 코드가 정한다', () => {
    const { H, makeA, goodVerdict } = mk(); const h = H(); makeA(h); h.brief('ac');
    const v = goodVerdict(h, 'ac'); v.verdict = 'pass'; v.scores.x.score = 3;
    const r = h.verdict('ac', v); if (r.ok) throw new Error('3점인데 통과됨');
    if (h.st('a').status !== 'redo') throw new Error('제작칸으로 안 돌아감');
  });
  t('계속 불합격이면 무한 반복 대신 사용자 판단으로 넘어간다', () => {
    const { H, makeA, goodVerdict, write } = mk(); const h = H();
    for (let i = 0; i < 2; i++) {
      makeA(h); h.brief('ac'); const v = goodVerdict(h, 'ac'); v.scores.x.score = 2; h.verdict('ac', v);
      write('lab/a.html', `${'<html lang="ko"><head><meta name="viewport"><title>t</title></head></html>'}<!--${i}-->`);
    }
    if (h.st('a').status !== 'escalated') throw new Error(`상태: ${h.st('a').status}`);
    expectRefuse(() => h.start('a', { run: 'maker-2' }), /사용자 판단/);
    expectRefuse(() => h.start('a', { force: '그냥 다시' }), /사용자:/);
    h.start('a', { force: '사용자: 한 번만 더 해 봐' });
  });
  t('사람 관문은 사용자 말 없이 통과할 수 없고, 준비 전엔 열리지 않는다', () => {
    const { H, makeA } = mk(); const h = H(); makeA(h);
    expectRefuse(() => h.human('h', 'approve', { quote: '좋아' }), /준비가 안 됐/);
    expectRefuse(() => h.human('h', 'approve', {}), /--quote/);
  });
  t('사람이 반려하면 지정한 앞 칸으로만 돌아간다', () => {
    const { H, makeA, goodVerdict } = mk(); const h = H(); makeA(h); h.brief('ac'); h.verdict('ac', goodVerdict(h, 'ac'));
    expectRefuse(() => h.human('h', 'reject', { quote: '별로야', to: 'b' }), /앞의 제작칸이 아닙니다/);
    h.human('h', 'reject', { quote: '버튼이 싸 보여' }); if (h.st('a').status !== 'redo') throw new Error('안 돌아감');
  });
  t('통과 뒤에 몰래 고치면 낡음으로 표시되고, 반영이 막힌다', () => {
    const { H, makeA, goodVerdict, write, page } = mk(); const h = H(); makeA(h); h.brief('ac'); h.verdict('ac', goodVerdict(h, 'ac'));
    h.human('h', 'approve', { quote: '좋아 이걸로' });
    h.start('b', { run: 'maker-b' }); write('lab/b.html', page); write('lab/ev/b1.png', 'y'); h.done('b'); h.brief('bc'); h.verdict('bc', goodVerdict(h, 'bc', 'critic-b'));
    write('lab/a.html', page + '<!-- 몰래 -->');
    if (!h.staleReason('a') || !h.staleReason('bc')) throw new Error('낡음을 못 잡음');
    expectRefuse(() => h.human('end', 'approve', { quote: '반영해' }), /낡은 칸/);
  });
  t('상태가 파일에 남아 다음 실행에서도 이어진다', () => {
    const { H, makeA } = mk(); makeA(H()); if (H().st('a').status !== 'done') throw new Error('기록이 안 남음');
  });
  t('화면 자동 검사: 기본 글꼴·직접 쓴 색·눌림 반응 없음·원리 미적용을 잡는다', () => {
    const { H, write } = mk(); const h = H();
    fs.mkdirSync(path.join(h.root, 'lab/sys'), { recursive: true });
    write('lab/p.md', '- P1 (필수) [R1] 여백\n- P2 [R2] 대비\n- P3 [R1] 눌림\n');
    write('lab/sys/tokens.css', ':root{' + Array.from({ length: 12 }, (_, i) => `--c${i}:#000;`).join('') + '}');
    const cheap = '<html lang="ko"><head><link rel="stylesheet" href="tokens.css"><style>body{font-family:"Malgun Gothic"}.btn{background:linear-gradient(#ff8a74,#f46a8c);color:#fff}</style></head><body><button class="btn">시작</button></body></html>';
    write('lab/sys/c.html', cheap);
    const files = ['lab/sys/c.html', 'lab/sys/tokens.css'];
    const r = (c) => runCheck(c, h, {}, files);
    if (r('font_pretendard').ok) throw new Error('기본 글꼴을 못 잡음');
    if (r('uses_tokens').ok) throw new Error('직접 쓴 색을 못 잡음');
    if (r('press_states').ok) throw new Error('눌림 반응 없음을 못 잡음');
    write('lab/sys/TRACE.md', 'P2는 제목에, P3는 버튼에 썼다');
    if (runCheck('trace_principles', h, {}, [...files, 'lab/sys/TRACE.md']).ok) throw new Error('필수 원리 P1 누락을 못 잡음');
    const good = '<html lang="ko"><head><link rel="stylesheet" href="tokens.css"><style>@font-face{font-family:Pretendard;src:url(p.woff2)}body{font-family:Pretendard,sans-serif;color:var(--c1)}.btn{background:var(--c2)}.btn:active{transform:scale(.97)}</style></head><body><button class="btn">시작</button></body></html>';
    write('lab/sys/c.html', good); write('lab/sys/TRACE.md', 'P1 여백은 카드에, P3 눌림은 버튼에');
    for (const c of ['font_pretendard', 'uses_tokens', 'press_states']) if (!r(c).ok) throw new Error(`좋은 화면을 ${c}가 막음: ${r(c).msg}`);
    if (!runCheck('trace_principles', h, {}, [...files, 'lab/sys/TRACE.md']).ok) throw new Error('정상 TRACE를 막음');
  });
  t('움직임 검사: 연속 사진이 없거나, 시간·곡선을 직접 쓰거나, 끊기는 속성을 움직이면 잡는다', () => {
    const { H, write } = mk(); const h = H();
    fs.mkdirSync(path.join(h.root, 'lab/m'), { recursive: true }); fs.mkdirSync(path.join(h.root, 'lab/ev/m'), { recursive: true });
    write('lab/m/motion.json', JSON.stringify({ items: [{ id: 'press', variants: [{ id: 'calm', duration_ms: 120, easing: 'ease-out' }, { id: 'bouncy', duration_ms: 180, easing: 'spring' }] }] }));
    const node = { evidence: 'lab/ev/m/*-t*.png' };
    write('lab/ev/m/press-calm-t0.png', 'x'); write('lab/ev/m/press-calm-t60.png', 'x');
    if (runCheck('motion_frames', h, node, ['lab/m/motion.json']).ok) throw new Error('사진 2장인데 통과');
    write('lab/ev/m/press-calm-t120.png', 'x');
    if (!runCheck('motion_frames', h, node, ['lab/m/motion.json']).ok) throw new Error('사진 3장인데 막힘');
    if (runCheck('frames_present', h, node, []).ok) throw new Error('3장인데 frames_present 통과');
    write('lab/s.html', '<style>.a{transition:transform 300ms cubic-bezier(.2,.8,.2,1)}</style>');
    if (runCheck('motion_tokens_only', h, {}, ['lab/s.html']).ok) throw new Error('직접 쓴 시간을 못 잡음');
    write('lab/s.html', '<style>.a{transition:transform var(--dur-med) var(--ease-out)}</style>');
    if (!runCheck('motion_tokens_only', h, {}, ['lab/s.html']).ok) throw new Error('변수만 쓴 것을 막음');
    write('lab/s.html', '<style>@keyframes up{from{top:10px}to{top:0}} .b{transition:all .3s}</style>');
    if (runCheck('gpu_friendly', h, {}, ['lab/s.html']).ok) throw new Error('top·all 움직임을 못 잡음');
    write('lab/s.html', '<style>@keyframes up{from{transform:translateY(8px);opacity:0}to{transform:none;opacity:1}} .b{transition:transform var(--d), opacity var(--d)}</style>');
    if (!runCheck('gpu_friendly', h, {}, ['lab/s.html']).ok) throw new Error('transform·opacity를 막음');
  });
  t('말투 검사: 금지어·긴 버튼 글자·적은 문구를 잡는다', () => {
    const { H, write } = mk(); const h = H();
    const lines = Array.from({ length: 15 }, (_, i) => ({ id: `l${i}`, text: '오늘 마음에 걸린 걸 들려줄래요?', where: 'home' }));
    const ok = { banned: ['대박', '운명적', '소름', '100%', '확실히'], lines };
    write('lab/lines.json', JSON.stringify(ok));
    if (!runCheck('copy_rules', h, {}, ['lab/lines.json']).ok) throw new Error('정상 문구를 막음');
    write('lab/lines.json', JSON.stringify({ ...ok, lines: [...lines, { id: 'l99', text: '이번 달은 반드시 조심해야 해요', where: 'result' }] }));
    if (runCheck('copy_rules', h, {}, ['lab/lines.json']).ok) throw new Error('공포 표현을 못 잡음');
    write('lab/lines.json', JSON.stringify({ ...ok, lines: [...lines, { id: 'btn_go', text: '지금 바로 내 사주로 답 받아보기', where: 'home' }] }));
    if (runCheck('copy_rules', h, {}, ['lab/lines.json']).ok) throw new Error('긴 버튼 글자를 못 잡음');
  });
  t('역할 카드: 없는 역할은 구조 검사에서 걸리고, 검사 자료에 전문가 기준이 들어간다', () => {
    const g = { roles: { 디자인: { must: ['a', 'b'], avoid: [] } }, nodes: [{ id: 'm', kind: 'make', role: '없는역할', needs: [], gives: ['x'], evidence: 'e' }, { id: 'c', kind: 'critic', needs: ['m'], inputs: ['x'], criteria: { a: 1, b: 2, c: 3 }, retry_to: 'm' }] };
    if (!validateGraph(g).some((e) => e.includes('역할 카드가 없는'))) throw new Error('없는 역할을 못 잡음');
    const { root, gp, write, page } = mk();
    const gg = JSON.parse(read(gp)); gg.roles = { 화면: { must: ['눌러야 할 것은 하나가 가장 눈에 띈다', '규칙 밖 값 금지'], avoid: ['템플릿 버튼'] } };
    gg.nodes.forEach((n) => { if (n.kind === 'make') n.role = '화면'; }); fs.writeFileSync(gp, JSON.stringify(gg));
    const h = new Harness({ root, graphPath: gp }); h.start('a', { run: 'm1' }); write('lab/a.html', page); write('lab/ev/a1.png', 'x'); h.done('a');
    const b = read(h.brief('ac').briefPath);
    if (!b.includes('눌러야 할 것은 하나가') || !b.includes('템플릿 버튼')) throw new Error('brief에 역할 기준이 없음');
  });
  t('투명 PNG 검사: 배경이 남은 그림을 잡는다', () => {
    const png = (alpha) => {
      const chunk = (type, data) => { const len = Buffer.alloc(4); len.writeUInt32BE(data.length); return Buffer.concat([len, Buffer.from(type), data, Buffer.alloc(4)]); };
      const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(1, 0); ihdr.writeUInt32BE(1, 4); ihdr[8] = 8; ihdr[9] = 6;
      return Buffer.concat([Buffer.from('89504e470d0a1a0a', 'hex'), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(Buffer.from([0, 255, 255, 255, alpha]))), chunk('IEND', Buffer.alloc(0))]);
    };
    if (pngFirstPixelAlpha(png(0)).alpha !== 0) throw new Error('투명을 못 읽음');
    if (pngFirstPixelAlpha(png(255)).alpha !== 255) throw new Error('불투명을 못 읽음');
  });

  t('설계도 기능 연결: 어느 칸도 만들지 않는 기능이 있으면 구조 검사에서 걸린다', () => {
    const g = { features: { F1: '첫 화면', F2: '입력' }, nodes: [
      { id: 'm', kind: 'make', needs: [], gives: ['x'], evidence: 'e', serves: ['F1'] },
      { id: 'c', kind: 'critic', needs: ['m'], inputs: ['x'], criteria: { a: 1, b: 2, c: 3 }, retry_to: 'm' }] };
    if (!validateGraph(g).some((e) => e.includes('F2'))) throw new Error('빠진 기능 F2를 못 잡음');
    g.nodes[0].serves = []; if (!validateGraph(g).some((e) => e.includes('serves가 없음'))) throw new Error('serves 없는 칸을 못 잡음');
  });
  t('설계도 형식: 절·기능 행·근거가 빠지면 잡고, 문서 칸은 증거 화면 없이 완료된다', () => {
    const { root, gp, write } = mk();
    const gg = JSON.parse(read(gp)); gg.features = { F1: '첫', F2: '입력' }; gg.bible_file = 'lab/BIBLE.md';
    gg.nodes.unshift({ id: 'bible', title: '설계도', kind: 'make', doc_only: true, needs: [], gives: ['lab/BIBLE.md', 'lab/gates/bp.md'], checks: ['bible_format', 'gate_packet_format'] });
    gg.nodes.find((n) => n.id === 'a').needs = ['bible']; fs.writeFileSync(gp, JSON.stringify(gg));
    fs.mkdirSync(path.join(root, 'lab/gates'), { recursive: true });
    const h = new Harness({ root, graphPath: gp }); h.start('bible', { run: 'b1' });
    write('lab/BIBLE.md', '## 1단\n약속\n## 2단\n| F1 | 첫 |\n## 3단\n- 색 (근거: F1)\n');
    write('lab/gates/bp.md', '## 결정할 것\n## 선택지\n## 추천\n## 영향\n');
    expectRefuse(() => h.done('bible'), /F2 행이 없음/);
    write('lab/BIBLE.md', '## 1단\n약속\n## 2단\n| F1 | 첫 |\n| F2 | 입력 |\n## 3단\n- 색 (근거: F1)\n- 글꼴 (근거: F2)\n- 움직임 (근거: F1)\n');
    write('lab/gates/bp.md', '## 결정할 것\n## 선택지\n');
    expectRefuse(() => h.done('bible'), /추천/);
    write('lab/gates/bp.md', '## 결정할 것\n## 선택지\n## 추천\n## 영향\n');
    h.done('bible'); if (h.st('bible').status !== 'done') throw new Error('완료 안 됨');
  });
  t('결정 요청서가 없으면 사람 관문을 열 수 없다', () => {
    const { root, gp, H, makeA, goodVerdict, write } = mk();
    const gg = JSON.parse(read(gp)); gg.nodes.find((n) => n.id === 'h').gate_packet = 'lab/gates/h.md'; fs.writeFileSync(gp, JSON.stringify(gg));
    const h = H(); makeA(h); h.brief('ac'); h.verdict('ac', goodVerdict(h, 'ac'));
    expectRefuse(() => h.human('h', 'approve', { quote: '좋아' }), /결정 요청서/);
    fs.mkdirSync(path.join(root, 'lab/gates'), { recursive: true });
    write('lab/gates/h.md', '## 결정할 것\n## 선택지\n## 추천\n## 영향\n');
    h.human('h', 'approve', { quote: '좋아' });
  });
  t('규칙 파일을 바꾸면 CHANGES.md 기록과 승인 문구가 있어야 한다', () => {
    const root = fs.mkdtempSync(path.join(os.tmpdir(), 'guard-'));
    fs.mkdirSync(path.join(root, 'hx'), { recursive: true });
    const g = (changed, opt = {}) => guardChanges(root, changed, { harnessRel: 'hx', ...opt });
    const ch = (t) => fs.writeFileSync(path.join(root, 'hx', 'CHANGES.md'), t);
    if (!g(['README.md']).ok) throw new Error('관계없는 파일을 막음');
    if (g(['hx/graph.json']).ok) throw new Error('기록 없는 그래프 변경을 못 잡음');
    ch('# 기록\n\n## v9\n바꿈\n');
    if (g(['hx/graph.json', 'hx/CHANGES.md']).ok) throw new Error('승인 문구 없는 기록을 통과시킴');
    ch('# 기록\n\n## v9\n승인: "엉 고쳐"\n바꿈\n');
    if (!g(['hx/harness.js', 'hx/CHANGES.md']).ok) throw new Error('정상 기록을 막음');
    if (g(['design-lab/BIBLE.md'], { bibleLocked: true }).ok) throw new Error('확정된 설계도 변경을 못 잡음');
    if (!g(['design-lab/BIBLE.md'], { bibleLocked: false }).ok) throw new Error('확정 전 설계도 수정을 막음');
  });
  t('감독관 보고서는 항상 같은 절을 가진다', () => {
    const { H, makeA } = mk(); const h = H(); makeA(h);
    const r = report(h);
    for (const s of ['진행:', '## 지금 하는 일', '## 다음 할 일', '## 사용자 결정 기다림', '## 예외 처리', '## 낡은 칸', '## 최근 기록']) if (!r.includes(s)) throw new Error(`${s} 없음`);
  });

  for (const [r, n] of results) console.log(`${r} ${n}`);
  const fail = results.filter(([r]) => r === 'FAIL').length;
  console.log(`\n${results.length - fail}/${results.length} 통과`);
  return fail === 0;
}

// ───────────────────────── 명령줄 ─────────────────────────
function parseArgs(argv) {
  const out = { _: [], waive: {} };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--waive') { const [k, ...v] = argv[++i].split('='); out.waive[k] = v.join('=').replace(/^"|"$/g, ''); }
    else if (a.startsWith('--')) out[a.slice(2)] = argv[++i];
    else out._.push(a);
  }
  return out;
}
const LABEL = { make: '제작', critic: '검사', human: '사람' };
function printStatus(h) {
  const rows = h.status();
  console.log('칸                 종류  상태              고친횟수');
  for (const r of rows) console.log(`${(r.id + ' ' + r.title).padEnd(30).slice(0, 30)} ${LABEL[r.kind].padEnd(4)} ${String(r.state).padEnd(16)} ${r.attempts}${r.stale ? `  ⚠ 낡음: ${r.stale}` : ''}`);
  const next = rows.filter((r) => /할 차례|working|briefed|escalated/.test(r.state));
  console.log('\n지금 할 일:', next.length ? next.map((r) => `${r.id}(${r.state})`).join(', ') : '없음');
  const w = rows.flatMap((r) => r.waivers.map((x) => `  - ${r.id}: ${x.what} — 이유: ${x.reason}`));
  if (w.length) console.log('\n예외 처리 기록 (사용자에게 항상 보고):\n' + w.join('\n'));
}
function main() {
  const [cmd, ...rest] = process.argv.slice(2);
  const a = parseArgs(rest);
  try {
    if (cmd === 'validate') { const e = validateGraph(loadGraph(path.join(HARNESS_DIR, 'graph.json'))); console.log(e.length ? e.join('\n') : '그래프 구조 이상 없음'); process.exit(e.length ? 1 : 0); }
    if (cmd === 'selftest') process.exit(selftest() ? 0 : 1);
    if (cmd === 'guard') {
      const h0 = new Harness();
      const r = guardChanges(h0.root, a._, { bibleLocked: h0.byId.has('bible_pick') && h0.passed('bible_pick'), bibleFile: h0.g.bible_file });
      console.log((r.ok ? '통과: ' : '막힘: ') + r.msg); process.exit(r.ok ? 0 : 1);
    }
    const h = new Harness();
    if (cmd === 'status' || !cmd) return printStatus(h);
    if (cmd === 'report') return console.log(report(h));
    if (cmd === 'start') {
      h.start(a._[0], { run: a.run, force: a.force });
      const n = h.node(a._[0]); const card = h.roleCard(a._[0]);
      console.log(`${a._[0]} 시작 (run ${h.st(a._[0]).run})\n\n할 일: ${n.job}\n결과물: ${n.gives.join(', ')}\n증거: ${n.evidence || '(문서 칸 — 증거 화면 없음)'}\n${n.serves ? '설계도 기능: ' + n.serves.map((f) => f + ' ' + (h.g.features?.[f] || '')).join(', ') + '\n' : ''}자동 검사: ${(n.checks || []).join(', ')}`);
      if (card) console.log(`\n역할 카드 — ${card.name}\n${card.must.map((m) => '  지킬 것: ' + m).join('\n')}\n${card.avoid.map((m) => '  피할 것: ' + m).join('\n')}`);
      return;
    }
    if (cmd === 'done') { const r = h.done(a._[0], { waive: a.waive }); r.forEach((x) => console.log(`${x.ok ? 'OK  ' : '예외'} ${x.c}${x.msg ? ': ' + x.msg : ''}`)); console.log(`${a._[0]} 완료`); return; }
    if (cmd === 'brief') { const r = h.brief(a._[0]); console.log(`자료 묶음: ${path.relative(h.root, r.briefPath)}\nbrief_hash: ${r.hash}\n이 파일만 새 검사 역할(서브에이전트)에게 주세요.`); return; }
    if (cmd === 'verdict') { const r = h.verdict(a._[0], JSON.parse(read(path.resolve(a._[1])))); console.log(r.ok ? '합격' : `불합격 — 낮은 점수: ${r.low.join(', ') || '없음'}, 치명 문제: ${r.critical}개`); r.issues.forEach((i) => console.log('  ' + i)); return; }
    if (cmd === 'approve' || cmd === 'reject') { h.human(a._[0], cmd, { quote: a.quote, to: a.to }); console.log(`${a._[0]} ${cmd === 'approve' ? '승인' : '반려'} 기록`); return; }
    console.log('모르는 명령입니다. 파일 맨 위 설명을 보세요.'); process.exit(2);
  } catch (e) {
    if (e instanceof Refuse) { console.error('막힘: ' + e.message); process.exit(3); }
    throw e;
  }
}
if (require.main === module) main();
module.exports = { Harness, validateGraph, CHECKS, runCheck, pngFirstPixelAlpha, guardChanges, report };
