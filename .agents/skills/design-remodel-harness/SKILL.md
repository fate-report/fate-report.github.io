---
name: design-remodel-harness
description: >-
  fate-report 전면 리디자인용 그래프 엔지니어링 하네스. 기능 보존 감사관(N0)과 4인 디자인 전문가(E1~E4)가
  Blind 독립 제안 → 지정 대립 엣지 교차 비평 → 반론·수정 → 의장 합의 → 4대 게이트 검증(실패 시 루프)을
  거쳐 페이지별 디자인 결정을 확정한다. 화면 리디자인·디자인 시스템 교체·페이지 신설 시 사용.
---

# Fate Report 디자인 리모델링 그래프 하네스

정의 파일: `graph.json` (노드·엣지·결정 규칙·게이트의 단일 진실 원천)
검증: `node scripts/design_graph_check.js` (그래프 구조 + 산출물 완결성 검사)
에이전트 정의: `.claude/agents/*.md` (Claude Code 서브에이전트로 바로 호출 가능)

## 왜 이 구조인가
- **독립성**: S1은 Blind. 서로의 안을 보지 않고 쓴다 → 집단사고 차단.
- **대립 엣지 고정**: 아무나 아무거나 비평하지 않는다. 실제로 이해가 충돌하는 쌍(미감↔구현, 미감↔명리정확성, 단순화↔정보밀도, 플로우↔상태구조)에 비평 의무를 건다.
- **비평 계약**: 엣지당 반대 의견 최소 2개, 근거(파일:라인/F-ID)·심각도·대안 필수. 칭찬만 있는 비평은 무효.
- **거부권 3종**: 기능 누락(N0) · 명리 왜곡(E3) · 구현 불가(E4, 대안 필수). 거부권은 '취향'이 아니라 '보존해야 할 것'에만 준다.
- **루프**: 게이트 실패 시 S3로 되돌아가 최대 2회 재수정. 무한 토론 방지.
- **변화량 게이트(G4)**: "자잘한 변화" 금지를 수치화. 5개 축 중 4개 이상 바뀌어야 통과.

## 실행 순서 (오케스트레이터 = 메인 Claude)
```
S0  N0 feature-lock-auditor  → design/remodel/S0_feature_ledger.md
S1  E1..E4 병렬 Blind 제안    → design/remodel/S1_<agent>.md
S2  N0,E1..E4 교차 비평       → design/remodel/S2_<agent>_critique.md   (graph.json debate_edges 대로)
S3  E1..E4 반론·수정          → design/remodel/S3_<agent>_rebuttal.md
S4  C 의장 합의               → design/remodel/S4_decision_record.md   (decision_rules R1~R6)
S5  게이트 G1~G4              → design/remodel/S5_gate_report.md       (실패 → S3, 최대 2회)
```
각 단계 종료 시 `node scripts/design_graph_check.js --stage S<n>` 으로 산출물 계약을 확인하고 다음 단계로 넘어간다.

## 산출물 템플릿
- S1 제안: `## 글로벌 컨셉` / `## 페이지별 제안 (P01~P09)` 각 페이지마다 `매핑 F-ID:` 줄 필수
- S2 비평: `### [대상 agent] → 페이지/요소` + `심각도:` + `근거:` + `대안:`
- S3 반론: 비평 항목별 `ACCEPT | REVISE | DEFEND` + 사유
- S4 결정: 페이지별 `채택안`, `적용 규칙(R#)`, `점수 매트릭스`, `소수 의견`, `재검토 조건`
- S5 게이트: G1~G4 각각 PASS/FAIL + 근거
