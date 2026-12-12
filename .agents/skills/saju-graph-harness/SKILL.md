---
name: saju-graph-harness
description: >-
  fate-report 프로젝트 전용 솔직한(Zero-BS) 그래프 엔지니어링(Graph Engineering) 검증·설계 하네스 v2.
  문자열 includes() 눈속임 검사를 배제하고, 라이브 코드 파싱 실행 오라클(Stage 0) ->
  4인 독립 블라인드 전문 감사 서브에이전트(Stage 1) -> 적대적 교차 반증 및 경계 심판(Stage 2) ->
  SHA-256 해시 고정 통합 결론(Stage 3) DAG를 코드(`harness.js` + `oracle.js` + `graph.json`)로 강제한다.
---

# Fate-Report 그래프 엔지니어링(Graph Engineering) 검증 하네스 v2 (Zero-BS Edition)

이 하네스는 `fate-report`의 출생지 검색, 음력/윤달 변환, 만세력 명식(4주 8글자·절기·서머타임·표준자오선·야자시/조자시·대운), 궁합(K07-R3), 리모델링 질문 규칙, AI 프록시 및 결과 화면을 **눈속임 없이(구라 0%)** 검증하고 설계 변경을 심의하기 위한 **실행형 다중 에이전트 DAG 시스템**입니다.

## 0. 왜 v2로 재구축했는가 (솔직한 진단)

1. **기존 `scripts/harness_verify.js`의 한계**: 정적 검사 16건 중 15건이 단순 `fileText.includes('...')` 부분 문자열 매칭이어서, 실제 검색 실패(`경기도 수원시`, `성동구`, `여천` 등 0건), `findBirthPlace('강남구')` 실패, 음력/윤달 테이블 오차, 입력 프리뷰와 엔진의 조자시/야자시 불일치 등을 전혀 잡아내지 못했습니다.
2. **기존 `SKILL.md`의 한계**: 마크다운 그림만 있고 DAG 순서·에이전트 분리·증거 해시·`file:line` 실존 여부를 강제하는 실행기가 없었습니다.
3. **런타임 사실 공개 원칙**: 로컬 환경에 `dart`/`flutter` CLI가 설치되어 있지 않은 경우 이를 숨기지 않고 `runtime_truth`에 명시하며, `lib/`의 실제 Dart 테이블과 수식을 라이브 파싱해 Node.js(`v24+`)와 V8/ICU 공식 한국 음력(`dangi`, `Asia/Seoul`) 및 실제 ES Module(`functions/api/analyze.js`)로 직접 실행 검증합니다.

---

## 1. 그래프 엔지니어링 DAG 토폴로지 (`graph.json`)

```
[Stage 0: oracle_exec]  (결정론적 코드 파싱 & 전수 실행 오라클: oracle.js)
        │  - 출생지 161곳 검색/매칭 매트릭스 실전 실행
        │  - 1920~2035년 전수(1,434개 음력월·윤달) vs ICU 한국 음력(dangi) 1:1 대조
        │  - 만세력 절기·DST·127.5° 자오선·야자시/조자시·수동수정·시진 프리뷰 차분 검증
        │  - 궁합 K07-R3 2,000쌍 대칭성·분포 & Stage 2 질문 규칙 검증
        │  - Cloudflare AI 프록시(analyze.js) 실제 Web Request/Response 실행 검증
        ▼
  ┌─────┴──────────────────────┬────────────────────────┬────────────────────────┐
  ▼                            ▼                        ▼                        ▼
[Node A]                     [Node B]                 [Node C]                 [Node D]
search-input-auditor         manseryeok-chart-auditor compat-rules-auditor     ai-system-result-auditor
(검색·입력·음력UI·임시저장)    (만세력·명식·음력·절기·대운) (궁합 K07-R3·질문5규칙)   (프록시·프롬프트·JEV·결과UI)
  └─────┬──────────────────────┴────────────────────────┴────────────────────────┘
        │  (Stage 1: 4인의 완전 분리된 서브에이전트 블라인드 독립 감사 — 에이전트 ID 중복 시 차단)
        ▼
[Stage 2: node_stage2_debate]  (adversarial-cross-critic — 제5 독립 서브에이전트)
        │  - Stage 1 모든 finding ID 전수 반증 심판 (CONFIRMED / DOWNGRADED / MERGED / REJECTED_FALSE_POSITIVE)
        │  - 하나라도 누락 시 harness.js 가 제출 거부
        │  - 노드 간 경계 충돌(A↔B, B↔C, B/C↔D) 추가 발굴
        ▼
[Stage 3: node_stage3_synthesis]  (의장 통합 결론 & SHA-256 증거 고정)
           - audit-output/VERIFIED_FINDINGS.json
           - audit-output/VERIFICATION_REPORT.md
```

---

## 2. 코드로 강제되는 꼼수 차단 규칙 (`harness.js`)

`node .agents/skills/saju-graph-harness/harness.js selftest` (10개 반증 시나리오)로 상시 검증합니다.

- **선행 단계 건너뛰기 차단**: Stage 0 오라클 실행 전 Stage 1 진입 불가, Stage 1 4개 노드 모두 통과 전 Stage 2 진입 불가.
- **역할 겸임 및 셀프 심판 차단**: Stage 1의 4개 노드는 서로 다른 서브에이전트 `conversationId`(`--agent`)를 가져야 하며, Stage 1 감사관은 Stage 2 교차 심판관을 겸임할 수 없습니다.
- **환각 `file:line` 및 구라 주장 차단**: 모든 finding은 저장소 내 실제 존재하는 파일, 실제 줄 수 범위 내의 `line`, 비어 있지 않은 `repro_input`·`actual`·`expected`가 없으면 제출이 거부(`Refuse`)됩니다.
- **교차 비평 누락 및 최종 합성 누락 차단**: Stage 2는 Stage 1의 모든 finding ID를 빠짐없이 판정해야 하며, Stage 3는 확정된 모든 이슈를 빠짐없이 포함해야 통과됩니다.
- **SHA-256 만료(Stale) 감지**: `brief` 이후 소스 파일이나 오라클 증거가 바뀌면 해시 불일치로 즉시 감지합니다.

---

## 3. 실행 순서

1. `node .agents/skills/saju-graph-harness/harness.js validate` — 그래프 무결성 검증
2. `node .agents/skills/saju-graph-harness/harness.js selftest` — 꼼수 차단 엔진 자체 시험
3. `node .agents/skills/saju-graph-harness/harness.js run-oracle` — Stage 0 결정론적 전수 오라클 실행
4. `node .agents/skills/saju-graph-harness/harness.js brief <node_id>` — 각 Stage 1 노드 해시 잠금 브리프 생성
5. 4개의 독립 서브에이전트를 호출해 각각 `audit-output/stage1_*.json` 생성 후 `submit <node_id> <path> --agent <conv_id>`
6. `brief node_stage2_debate` 후 제5 독립 심판 서브에이전트가 교차 반증 수행 → `submit node_stage2_debate ... --agent <conv_id>`
7. `brief node_stage3_synthesis` 후 최종 통합 보고서 작성 → `submit node_stage3_synthesis ...` → `report` 출력

## 4. 솔직한 한계 명시

- 로컬 PC에 Flutter/Dart SDK가 없을 때는 위젯 렌더링 픽셀이나 Dart 컴파일러 타입 에러를 직접 실행할 수 없으므로(GitHub Actions CI의 `flutter analyze` / `flutter test` 영역), 로컬 오라클은 데이터·수식·정규식·API 실행 정합성을 검증하고 이 사실을 보고서에 투명하게 적시합니다.
- 서브에이전트 역시 LLM이므로, 모든 주장은 `oracle.js` 실행 증거와 실제 `file:line` 대조를 통과한 것만 `CONFIRMED`로 채택합니다.
