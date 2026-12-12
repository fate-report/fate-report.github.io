# S3 · E4 Flutter 구현 엔지니어 — 반론·수정안

- 노드: E4 (flutter-feasibility-engineer) · Stage S3
- 응답 대상(나를 향한 비평 전부):
  - `S2_saju-art-director_critique.md` §E1→E4 (4건)
  - `S2_ux-flow-architect_critique.md` §B E2→E4 (6건)
  - `S2_feature-lock-auditor_critique.md` §4 N0→E4 (5건)
- 형식: 항목마다 **ACCEPT / REVISE / DEFEND**와 사유를 적었다. DEFEND에는 상대 우려를 줄이는 보완책을 함께 달았다.
- 집계: ACCEPT 9 · REVISE 5 · DEFEND 1 (총 15건)

---

## 1. E1 → E4 응답

### 1-1. [E4] 글로벌 컨셉 "토큰 값 교체만으로 G4" / `editorial`+`v3` 이중 스킨 — **ACCEPT**
- 사유: 맞는 지적이다. 값만 교체하는 구조로는 위젯 트리가 "카드 수직 스택"으로 남아 G4의 **그리드·컴포넌트 형태** 2축이 스킨 변경 수준으로 줄어든다. `FateCard(variant)` 하나로 모든 면을 만들면 명판 격자의 칸 사이 1px 괘선 공유를 표현할 수 없다.
- 반영(v2):
  1. 스킨은 **v3 하나**만 둔다. `FateTokens.editorial`은 Phase 1~2에서 "픽셀 회귀 0" 검증용 **임시 값**으로만 쓰고 **Phase 4 시작 PR에서 삭제**한다. 골든 테스트도 v3 한 벌만 유지한다.
  2. 컴포넌트 라이브러리 최하층에 **격자 원시 컴포넌트**를 추가한다: `RuledGrid(columns: 4|8, gutter: 0)`(칸 경계는 정적 CustomPainter 1회), `LedgerTable`(행 사이 괘선 공유), `RuledGroup`(자식끼리 테두리 공유). `FateCard`는 `Panel`로 이름을 바꾸고 예외용으로 강등한다.
  3. 도메인 컴포넌트(`MyeongpanBoard`, `TickRing100`, `TrafficLampHousing`, `DaeunRibbon`, `SealStamp`)는 variant 없이 **형태가 고정된 전용 위젯**으로 만든다. 허용하는 파라미터는 크기(`full/mini/dual`)와 데이터뿐이다.

### 1-2. [E4] 폰트 예산 "2패밀리" 상한 — **REVISE**
- 사유: 상한 기준을 패밀리 수에서 **바이트**로 바꾸자는 E1 안을 수용한다. 단, 내 S2 비평 1번의 기술 사실(**IBM Plex Mono에는 한글이 없고, `itemFormulas`는 한글 문장이다** — `compat_engine.dart:161`)은 E1 대안에서 해결되지 않았다. Plex Mono를 라틴 서브셋으로 줄이면 수식의 한글이 CanvasKit **네트워크 폴백**으로 넘어간다. 그러면 캡처에서 □가 찍힐 위험(E3 B17)이 그대로 남는다.
- 수정안:
  - 4역할(Hahmlet / IBM Plex Sans KR / Nanum Myeongjo 800 / IBM Plex Mono)을 **모두 채택**한다.
  - `mono` 스타일은 `fontFamily: 'PlexMono', fontFamilyFallback: ['PlexSansKR']`로 선언한다. 한글 글리프는 **번들된 Plex Sans KR로 즉시 폴백**되므로 네트워크 폴백과 tofu 위험이 없다. 숫자·기호·K-코드·`A 35 / B 20`는 Plex Mono 고정폭으로 남아 수식 줄 정렬이라는 컨셉을 지킨다. 한 줄 안의 혼합 렌더링은 의도된 결과이고, 베이스라인 차이는 `TextStyle.height`와 `leadingDistribution: even`로 맞춘다.
  - Hahmlet은 400/700 두 정적 파일 대신 **가변 폰트 1파일 서브셋 + `FontVariation('wght', 400|700)`**로 바이트를 줄인다(CanvasKit 가변 폰트 지원).
  - 최종 예산은 아래 v2 §1에 적었다(추정 합계 약 1.2MB, CI 실측 게이트 ≤ 1.5MB).

### 1-3. [E4] 캡처 적응형 pixelRatio (긴 리포트에서 약 1.37배) — **REVISE**
- 사유: 1.37배면 먹 바탕 1px 괘선과 12px 수식이 뭉개진다는 지적은 맞다. **하한 1.75**와 **캡처 모드 토큰** `FateTokens.capture`(괘선 1.5px, `rule` 한 단계 밝게, 최소 글자 12.5px, 해치 간격 8px, 애니메이션 장식 제외)를 수용한다.
- 반대하는 부분: "하한으로도 넘치면 캡처 폭을 480→400으로 줄인다"는 **효과가 없다.** 폭을 줄이면 줄바꿈이 늘어 높이가 그만큼 커지므로 면적(W×H×pr²)은 거의 그대로고 긴 변은 오히려 길어진다.
- 수정안: 한계의 근본 원인은 **WebGL 텍스처 한도**(모바일 4096~16384)다. 그래서 **세로 슬라이스 캡처 + HTML Canvas2D 스티칭**으로 바꾼다.
  - `SlicedCaptureBoundary`는 `RenderRepaintBoundary`를 상속해 `OffsetLayer.toImage(sliceRect, pixelRatio)`를 슬라이스 높이 ≤ 4096 물리px 단위로 호출한다.
  - `capture_helper_web.dart`가 각 슬라이스를 Canvas2D 한 장에 이어 그린 뒤 `canvas.toBlob('image/png')`로 저장한다.
  - 그러면 남는 제약은 iOS Safari Canvas2D 면적(약 16.7MP)과 긴 변(16384px)뿐이다. 폭 440 기준으로 **pr 2.5를 높이 약 5,800 논리px까지 그대로 유지**하고, 하한 1.75로는 약 9,300 논리px까지 보장한다(v2 §2). 원장 F58 단일 파일 규칙도 유지된다.

### 1-4. [E4] "상시 애니메이션 ≤1 / 무한 애니메이션 금지" — **ACCEPT**
- 사유: E1의 유한 시퀀스안(8칸 × 400ms 뒤집기, 1.2s 간격, 약 10초 후 정지, 히어로가 화면 밖으로 나가면 `ScrollController` 기준 즉시 stop, LIVE 점은 정적)은 내 S2 비평 4번의 대안과 같은 구조다. 시퀀스 길이를 내 3초안에서 **E1 10초안으로 수용**한다. 단일 `AnimationController` + `Interval` 체인이라 페이지당 동시 애니메이션은 1개다.
- 구현 조건: 각 칸 뒤집기는 `Transform`(perspective) 레이어만 바꾸고, 글자는 미리 레이아웃한 `Text`를 쓴다. `AppMotion.reduce` 시에는 첫 프레임에 최종 상태를 표시한다.

---

## 2. E2 → E4 응답

### 2-1. [E4] 거부권 ④ "Navigator 유지"에 PopScope 단계 가드가 없음 — **ACCEPT**
- 사유: R3 요건대로 대안을 명시한다. 이 안은 내 S2 비평 8번 1단계와 같다. `_InputScreenState.build`를 `PopScope(canPop: _stage == InputStage.first, onPopInvokedWithResult: (didPop, _) { if (!didPop) _back(); })`로 감싸면 브라우저·Android 뒤로가기가 F08 규칙("STEP>0이면 이전 단계")과 같아진다. ResultScreen에서 pop하면 명식 확인 단계로 돌아오는 현행 동작(상태 보존)도 유지된다. 따라서 **입력 셸 안에서는 뒤로가기로 K04 확정 명식이 사라지는 경로가 없어진다.** 해시 동기화는 v2 §4에 적었다.

### 2-2. [E4] `_step` 재설계 "별도 M"은 과대 추정, 인덱스 결합이 진짜 위험 — **ACCEPT**
- 사유: 맞다. `if (_step == 0)`(input_screen.dart:136, 216)에 F27 계산과 F09 활성 조건이 묶여 있는 것이 위험의 본체다. **`enum InputStage { question, birth, confirm }` 치환을 Phase 2에 넣는다.** 이동만 하는 커밋과 분리해 별도 커밋으로 두고, 로직 diff는 비교식 3곳(계산 블록·`_canProceed`·버튼 분기)이다. F09 버튼 조건·F26 해제·F27 트리거 행동 테스트를 같은 PR에 넣는다. P02 공수표의 "별도 M"은 철회하고 S로 고친다.

### 2-3. [E4] Phase 4 페이지 단위 롤아웃은 플로우 변경과 맞지 않음 — **ACCEPT**
- 사유: "새 스킨 + 옛 순서"가 섞인 중간 배포본이 생겨 F08 레일 라벨과 실제 화면이 어긋나는 문제는 실제 위험이다. **Phase 2.5 "플로우 골격 PR"(현행 스킨 유지, 순서·배치만 변경)**을 신설한다. N0가 같은 PR에서 갱신하도록 허용한 문구 3개(F05 home_screen.dart:476, F06 Q1 copy.dart:35, Q4 copy.dart:47)와 F09 라벨 `맞아요, 리포트 받기`도 이 PR에 넣는다. Phase 4 리스킨 순서는 유지한다.

### 2-4. [E4] P09 상시 도크·채팅 시트·데스크톱 패널 검토 부재 — **REVISE**
- 사유: 검토가 없었다는 지적은 수용한다. 판정은 **구현 가능**이다. 다만 E2 안 (1)의 "`showModalBottomSheet` + 대화 상태는 ResultScreen state에 그대로" 조합은 **동작하지 않는다.** 모달 시트는 별도 라우트의 builder라서 부모 `setState`로 다시 빌드되지 않는다. 새 AI 답변이나 로딩 상태가 시트에 반영되지 않는 버그가 생긴다(내 S2 비평 9번).
- 수정안:
  1. `FollowUpController extends ChangeNotifier`(turns, loading, `send(q)`)를 `_ResultScreenState`가 소유한다. `_askFollowUp`(result_screen.dart:126-164) 본문은 **이동만** 하고 컨텍스트 전달(137-148)은 불변이다.
  2. 모바일: `Scaffold.bottomNavigationBar`에 `QuestionDock`(56 + SafeArea)을 둔다. N0 F59 지적에 따라 도크 위에 **빠른 질문 칩 가로 스크롤 1줄(40)**을 함께 노출해 F59 칩과 안내문 진입점이 숨지 않게 한다. 탭하면 `showModalBottomSheet(isScrollControlled: true, enableDrag: false)`가 열리고, 안의 `FollowUpPanel`은 `ListenableBuilder(controller)`로 구독한다. 시트 전용 `ScrollController`로 새 턴마다 `animateTo(maxScrollExtent)`를 호출하고, 입력창은 `MediaQuery.viewInsetsOf(context).bottom` 패딩을 쓴다. 드래그 닫기를 꺼서 휠·스크롤과의 충돌을 없앤다.
  3. 데스크톱(expanded): 같은 `FollowUpPanel`을 우측 360 컬럼에 배치한다. 코드 경로는 1개다.
  4. 리포트 `ListView` 하단 padding = 도크 높이 + SafeArea로 해 저장 버튼과 compatNotice가 가려지지 않게 한다. 캡처는 리포트 경계 밖이므로 F58 범위는 불변이다.
  5. iOS Safari 실기기 키보드 QA를 S5 G3 체크리스트에 넣는다. 실패 시 폴백은 E2 최소안(리포트 끝 인라인 카드 + 상단 `이어서 묻기` 앵커)이다.

### 2-5. [E4] AppLayout 브레이크포인트 1개(840) — **ACCEPT**
- 사유: 480/600/840/900 네 기준이 갈라져 있었다. `AppLayout`을 **compact < 600 / medium 600–1023 / expanded ≥ 1024**로 확정한다. 최대폭은 compact 480, medium 600, expanded 바깥 1200(본문 640 + 패널 360, E1 8열은 expanded에서 1040 그리드로 적용)이다. `FateSheet`의 시트/다이얼로그 전환도 `compact`를 참조하는 단일 출처로 둔다. **캡처 프레임은 브레이크포인트와 무관하게 폭 440 고정**이다(v2 §2).

### 2-6. [E4] 날짜 드롭다운 → WheelColumn 통일 — **ACCEPT** (N0 4-2와 함께 처리)
- 사유: F12 원장이 "드롭다운"을 명시하고, 연 107칸 휠은 사용성이 나쁘다. **날짜는 드롭다운을 유지**하고 형태만 v3 테마(`dropdownMenuTheme`, 괘선 필드)로 바꾼다. 휠은 시간 피커(F16)에만 쓴다. 10년 점프 칩은 신규 표시라 원장 추가가 필요해서 이번 범위에서 제외한다.

---

## 3. N0 → E4 응답

### 3-1. [E4] F58 pixelRatio 2.5 변경 + Web Share 전환 시 거짓 성공 스낵바 — **REVISE**
- 사유: 원장 잠금값을 일방적으로 바꾸는 것과 동작이 "저장"에서 "공유 시트"로 바뀌는 것은 N0 지적대로 문제다.
- 수정안:
  1. **pixelRatio 2.5를 기본값이자 상한으로 유지**한다. 면적·긴 변 한도를 넘을 때만 낮추고 하한은 1.75다(1-3 슬라이스 캡처로 대부분 2.5 유지). 원장 F58 개정 문구는 "pixelRatio 2.5(한도 초과 시 자동 축소, 하한 1.75)"로 N0·의장 승인을 요청한다.
  2. 기본 버튼 `결과 이미지로 저장 (공유용)`과 상단 아이콘 2곳은 **Blob 다운로드**로 동작하고 파일명 `fate_report_{epoch}.png`를 유지한다. data URL은 쓰지 않는다.
  3. Web Share는 `navigator.canShare({files})`가 true인 기기에만 **별도 보조 버튼 `이미지 공유하기`**로 둔다. 신규 표시이므로 원장 F58 하위 항목 추가를 요청한다.
  4. 스낵바 규칙: 다운로드 트리거 성공 시에만 `결과 이미지를 저장했어요.`를 띄운다. 공유 성공은 별도 문구 없이 시스템 UI에 맡긴다. 공유 `AbortError`(사용자 취소)에는 **아무 스낵바도 띄우지 않는다.** 그 외 공유 오류는 다운로드로 폴백한 뒤 그 결과에 따라 성공/실패 스낵바를 띄운다. 캡처 실패는 `이미지 저장에 실패했어요.`다. 이렇게 하면 거짓 성공 경로가 0이 된다.

### 3-2. [E4] 날짜 휠 전환 시 F12/F14 클램핑·확정 의미 — **ACCEPT**
- 사유: 2-6과 같이 처리한다. 드롭다운을 유지하므로 `ValueKey('day_${selYear}_${selMonth}_$maxDay')` 재생성과 `selDay>maxDay` 클램핑(input_screen.dart:664, 745)이 그대로 남는다. 스모크 테스트에 **"음력 소월 30일 선택 불가", "`n월(윤)` 라벨", "`선택 완료` 전에는 값 미반영"**을 추가한다.

### 3-3. [E4] `Callout(info|error)` variant 매핑 미정 — **ACCEPT**
- 반영: `Callout`의 `variant`를 **필수 인자**로 하고 매핑을 고정한다.
  - F18 → `error`(진행 차단 동반)
  - F11 → `required`(미선택 동안 표시, caution 톤)
  - F22 → `info`
  - F13 → `note`(각주 톤)
  - F37·F53 → `caution`(K08 주기 띠, `collapsible` 파라미터 없음)
  - 위젯 테스트로 F-ID별 variant를 고정한다.

### 3-4. [E4] 히어로 사진을 CustomPainter로 대체 시 F01 구성 소실 — **ACCEPT**
- 반영: 사진을 유지한다. **사전 처리한 그레이 듀오톤 세로 720w WebP(≤ 80KB) + `cacheWidth`**를 쓴다(E1 S2 흡수안과 일치). `errorBuilder` 폴백은 유지하되 내용을 60갑자 라인아트 `CustomPainter`(0KB)로 바꾼다. "이미지 + 실패 시 대체 배경"이라는 F01 구성은 그대로다.

### 3-5. [E4] "copy.dart 문구 값 불변" 전제와 필수 문구 갱신 충돌 — **DEFEND** (보완책 포함)
- 사유: 원칙 자체는 유지한다. 문구 값이 디자인 PR마다 흔들리면 F-ID 원문 보존을 검사할 수 없다. 다만 N0가 승인한 예외는 받아들인다.
- 보완책:
  1. `test/ui/fid_copy_allowlist.dart`에 **"플로우 변경 시 갱신 허용 목록"**을 명시한다: copy.dart:35(F06 Q1), copy.dart:47(F06 Q4), home_screen.dart:476(F05), F09 확인 단계 버튼 라벨. 이 4개 외의 문구가 바뀌면 스모크 테스트가 실패한다.
  2. 스모크 테스트의 기대 문구는 S4에서 확정된 원장 개정판 값을 상수로 둔다. 갱신은 Phase 2.5 PR 하나에서만 한다.
  3. 신규 표시 문구(K04 초기화 안내, `이미지 공유하기`, 시주 보정 제외 줄 등)는 원장 추가 F-ID로 등록한 뒤에만 넣는다.

---

## 수정된 구현 계획 (v2)

### §1. 최종 폰트 예산 (전량 에셋 번들, `allowRuntimeFetching = false`)

| 역할 | 패밀리 / 파일 | 서브셋 | 추정 크기 | 사용처 |
|---|---|---|---|---|
| 제목·리드 | **Hahmlet** 가변 1파일 (`wght` 400–700) | KS X 1001 한글 2,350 + ASCII + 기본 문장부호 | 약 450–550KB | display/h1~h3/lead/score |
| 본문·UI | **IBM Plex Sans KR** 400, 600 (정적 2파일) | 같은 서브셋 | 약 250–300KB × 2 | body/ui/small/caption, **mono의 한글 폴백** |
| 간지 한자 | **Nanum Myeongjo** 800 | **한자 화이트리스트만**: 천간 10, 지지 12, 木火土金水, 年月日時, 命 確 定 檢 保 留, 六十甲子 등(스크립트로 `lib/**`에서 추출, 약 40~60자) | 약 15–30KB | 명판·대운 띠·인장·12지 다이얼·60갑자 고리 |
| 숫자·코드 | **IBM Plex Mono** 400, 600 | Basic Latin + 숫자·`±/·~()[]:|` | 약 20KB × 2 | `fontFamilyFallback: ['PlexSansKR']`와 함께 수식·footer·K-코드·HH:mm·점수 |
| **합계** | 6파일 | | **약 1.0–1.2MB (CI 게이트 ≤ 1.5MB 실측)** | |

- 첫 화면 폰트(Plex Sans KR 400, Hahmlet)는 `web/index.html`에 `<link rel="preload" as="font" crossorigin>`로 선로딩한다.
- 서브셋 밖 한글·한자(AI 응답의 희귀 글자)는 CanvasKit 네트워크 폴백에 맡긴다. 캡처 직전에 `endOfFrame` 2회 + 300ms를 대기해 폴백 도착을 기다린다. 이것은 남는 위험(희귀 글자 한정)으로 S5에 기록한다.
- 서브셋 생성은 `scripts/build_font_subsets.js`(fonttools 래퍼)로 하고, 산출물을 `assets/fonts/`에 커밋한다. 빌드 시 네트워크에 의존하지 않는다.

### §2. 캡처 스펙 (F58, `CaptureService`)

| 항목 | 값 |
|---|---|
| 캡처 레이아웃 폭 | **440 논리px 고정**(브레이크포인트 무관, `CaptureFrame` 내부 `SizedBox(width: 440)`) |
| 캡처 토큰 | `FateTokens.capture`: 괘선 1.5px, `rule`→`rule.strong`, 최소 글자 12.5px, 해치 간격 8px, 애니메이션 장식 제외, `CaptureScope(animate:false)`로 모든 Tween 최종값 고정 |
| pixelRatio | **기본·상한 2.5**, 한도 초과 시 `pr = max(1.75, min(2.5, sqrt(16.0e6/(440·H)), 16384/H))` |
| 최소 pixelRatio | **1.75**(품질 하한). 1.75로도 초과하는 극단 길이(H > 약 9,300 논리px)는 1.5 → 1.25 사다리로 재시도하고, 그래도 실패하면 실패 스낵바(거짓 성공 금지) |
| 최대 출력 | 긴 변 ≤ **16,384px**, 면적 ≤ **16.0MP**(iOS Canvas2D 한도 여유) |
| 래스터 방식 | `SlicedCaptureBoundary`(RenderRepaintBoundary 상속) → 슬라이스 ≤ 4,096 물리px씩 `OffsetLayer.toImage` → Canvas2D 스티칭 → `toBlob('image/png')` |
| 보장 범위 | pr 2.5 유지: H ≤ 약 5,800 논리px / pr 1.75 보장: H ≤ 약 9,300 논리px |
| 저장 | Blob + `URL.createObjectURL` + `<a download="fate_report_{epoch}.png">`, 저장 후 `revokeObjectURL` |
| 공유(보조) | `canShare({files})` 기기에만 `이미지 공유하기` 버튼. 취소는 무반응, 오류는 다운로드 폴백 |
| 범위 | 리포트 본문만(꼬리질문·도크·시트·장 인덱스 제외). 미니 명판·대좌의 캡처 포함 여부는 N0 프라이버시 쟁점이므로 S4 의장 결정을 따르고, 구현은 `CaptureFrame(includeMyeongpan: bool)` 플래그로 둔다 |

### §3. 다크 ColorScheme 커버리지 목록 (Phase 3, `ThemeData(brightness: dark)` 기반)
- `colorScheme`(fromSeed dark + 명시 override: surface=ink.1, surfaceContainer*=ink.0~2, onSurface=paper.hi, primary=moon, onPrimary=ink.0, secondary=paper.mid, error=#FF6B5E, outline=rule, outlineVariant=rule.strong), `scaffoldBackgroundColor`, `canvasColor`(드롭다운 메뉴 배경)
- `appBarTheme`, `bottomSheetTheme`(ink.2, r.xs), `dialogTheme`(K04 수정·지역 검색·날짜 다이얼로그 `AlertDialog/Dialog`)
- `dropdownMenuTheme` + `DropdownButtonFormField`의 `dropdownColor`/`menuMaxHeight`(F12 연·월·일 3개)
- `inputDecorationTheme`(TextField·DropdownButtonFormField 밑줄형, 오류색 F18/F32), `textSelectionTheme`(커서=moon, 선택=moon@30%, 핸들)
- `checkboxTheme`(F19·F22 정사각 r.0), `textButtonTheme`/`outlinedButtonTheme`/`filledButtonTheme`(Material 기본 버튼 잔존분)
- `snackBarTheme`(ink.2 + 좌측 상태선, F58 스낵바), `progressIndicatorTheme`(채팅 로딩 F61 잔존 시)
- `scrollbarTheme`(데스크톱 웹), `tooltipTheme`, `iconTheme`/`primaryIconTheme`, `dividerTheme`(rule), `listTileTheme`(지역 리스트 F21)
- InkWell `splashColor`/`highlightColor`/`hoverColor`/`focusColor`(데스크톱 포커스 링 = moon 2px)
- 웹 셸: `web/index.html` `<body style="background:#111114">` + CSS 인장 스플래시 + `<meta name="theme-color" content="#111114">`, `apple-mobile-web-app-status-bar-style=black-translucent`, `manifest.json` background/theme `#111114`(현행 `#0175C2` 교체)
- 검증: 갤러리 화면에서 위 위젯 전부를 다크로 렌더하는 골든 1장 ("밝은 팝업 0개" 게이트)

### §4. 내비게이션 (Navigator 1.0 유지, 신규 패키지 0)
1. **PopScope 단계 가드**: `PopScope(canPop: _stage == InputStage.values.first, onPopInvokedWithResult: …_back())`. 브라우저·Android 뒤로가기가 단계 뒤로가기가 된다. ResultScreen pop 시 confirm 단계로 복귀한다(상태 보존).
2. **해시 동기화(표시·복원용)**: 단계·카테고리 변경 시 `SystemNavigator.routeInformationUpdated(uri: Uri(path: '/start', queryParameters: {'c': cat, 's': stage}), replace: true)`. 히스토리 엔트리를 추가하지 않으므로 뒤로가기는 PopScope가 단독으로 처리한다. 해시 URL 전략을 유지하므로 GitHub Pages 404 문제가 없다.
3. **새로고침 진입**: `MaterialApp.onGenerateInitialRoutes`에서 `#/start?...`를 해석해 `[HomeScreen, InputScreen(category: c)]`를 만든다. 단계는 **클램프**한다: 명식은 메모리에만 있으므로 `confirm` 요청은 `birth`로 낮추고 F09 조건을 다시 거치게 한다. `/report`는 URL로 노출하지 않는다.
4. 페이지 전환 효과는 `FateRoute`(fade+slide 240ms, reduce-motion 시 0ms)로 한다.

### §5. 상태 변경
| 변경 | 내용 | 비고 |
|---|---|---|
| `enum InputStage { question, birth, confirm }` | `_step` 정수 대체. 계산(F27)·`_canProceed`(F09)·버튼 분기를 stage 기준으로 | Phase 2 별도 커밋, 행동 테스트 동반 |
| `late AnalysisCategory _category = widget.category` | 상단 바 제목·`_categoryAllowsPartner`·`_effectiveNeedsPartner`·추천 칩·ResultScreen 전달 6곳 치환. 변경 시 `AppState.selectCategory` 동기화 | 전환 규칙(N0): 상대 데이터는 유지+숨김(드래프트 저장 계속), love 진입 시 F23 기본 `상대방과 함께 분석`, 추천 칩은 카테고리 세트로 교체, 질문 텍스트 유지 |
| `int _personTab` | 나/상대 서브탭 표시 상태(E2) | 프로필 변경은 기존 `onChanged` → 부모 setState(F28 훅 :59-63 불변) |
| `List<MissingField> missingFor(stage)` | `canProceed = missing.isEmpty`와 "남은 항목" 문구를 동시에 파생 | `input_rules.dart` 순수 함수 + 동치 테스트 |
| 드래프트 `fate_report_input_draft_v1` | **스키마 불변.** 간지·수동 명식은 **저장하지 않는다**(N0 S2 프라이버시 판정 준수) | F28 원장 문구 그대로 |
| UI 세션 키 `fate_report_ui_v1` (sessionStorage, 신규) | `{includePartnerInLove: bool, k04Confirmed: {user: bool, partner: bool}}`. 불리언만 저장하고 간지는 저장하지 않음 | 새로고침 후 `k04Confirmed`가 true면 확인 단계 상단에 N0 안내 `새로고침으로 직접 수정(K04)한 명식과 질문이 초기화되었어요. 다시 확인해 주세요.` 고정 표시 + `K04 확정됨` 배지 제거. **원장 F-ID 추가 필요** |
| `FollowUpController extends ChangeNotifier` | 채팅 turns/loading/send. `_askFollowUp` 본문 이동만 | 모달 시트·데스크톱 패널 공용 |
| `CaptureScope` (InheritedWidget) | 캡처 중 `animate:false` + 캡처 토큰 | 애니메이션 위젯은 최종값 즉시 반환 |

### §6. 컴포넌트 목록 (v2, 형태 고정 전용 위젯 우선)
- **tokens/**: `colors`(먹·월백·월광·인주·caution) · `element`(오행 5색 단일 출처) · `signal`(신호 4색 + `barGood=0.7`, `barMid=0.45`) · `typo`(Hahmlet VF/PlexSansKR/NanumMyeongjo-hanja/PlexMono+fallback) · `spacing`(4px) · `radius`(0/2/4/999) · `motion` · `layout`(compact/medium/expanded) · `fate_theme`(v3 + capture)
- **grid/**: `RuledGrid` · `LedgerTable` · `RuledGroup` · `DoubleRule`(이중괘선) · `HatchPainter`
- **surface/action/input/**: `Panel`(구 FateCard, 예외용) · `MoonButton` · `RuleButton` · `TextAction('수정', 44px)` · `IconAction` · `LedgerField`(placeholder/value/disabled/error) · `SegmentCells` · `SquareCheck` · `ChipGrid` · `UnderlineTextField` · `ManuscriptField` · `DropdownField`(F12 테마)
- **feedback/**: `Callout{error, required, info, note, caution}` · `InspectionSeal`(F49) · `SealStamp`(K04 確定·保留) · `InkSnackBar` · `K04ResetNotice`(신규 F-ID 승인 후)
- **navigation/**: `FateTopBar` · `PillarStepper`(3분할 + `n / 3 · 단계명`) · `ChapterIndex`(앵커·스크롤 스파이) · `BottomDock` · `FateRoute`
- **sheet/**: `FateSheet`(compact=바텀시트 / 그 외 다이얼로그) · `WheelColumn`(시간 피커 전용) · `RegionRow` · `UnderlineSearch`
- **saju/**: `MyeongpanBoard{full, mini, dual}` · `PillarCell` · `K08AnnotationStrip` · `DayMasterTile` · `ElementCharStrip` · `ElementBars` · `DaeunRibbon` · `SijinDial12` · `GapjaRing60`(정적 래스터 + RotationTransition)
- **report/**: `HighlightText` · `BriefingView` + `parseBriefing()` · `QBanner` · `KeyPointBar` · `MarkerList` · `NumberedStrategy` · `NoticeFoot`
- **compat/**: `TickRing100` · `TrafficLampHousing` · `ShiftNoticeStrip` · `WeightedScoreRow` · `DivergingHourBar` · `HourAdjExcludedRow`(E3 '제외' 줄, F-ID 추가 후) · `FormulaText`(mono+fallback, 상시) · `HoldSeal` · `HoldFlowLayout`
- **chat/**: `FollowUpController` · `FollowUpPanel` · `QuestionDock`(+칩 1줄) · `ChatBubble` · `ChatComposer` · `QuickAskChips` · `TypingTicks`
- **capture/**: `CaptureFrame(width 440)` · `CaptureScope` · `SlicedCaptureBoundary` · `CaptureService` · `ShareService`
- **gallery/**: `component_gallery`(kDebugMode / `--dart-define=GALLERY=true`)

### §7. 단계·공수 (각 단계 단독 배포 가능)
| Phase | 내용 | 시각 변화 | 공수(인·일) |
|---|---|---|---|
| 0 안전망 | F-ID 스모크/행동 테스트 + 갱신 허용 목록, F14 테스트 3종, harness_verify 디렉터리 읽기, 캡처 QA 체크리스트(iOS Safari·Android Chrome·데스크톱) | 없음 | M (3) |
| 1 토큰·폰트 | `FateTokens`(editorial 임시값=v2), 셈 별칭, result_screen `GoogleFonts.*` 30곳 → AppTypo, 폰트 서브셋 번들·preload, AppElement/AppSignal 상수화, 히어로 WebP | 거의 없음 | M (3) |
| 2 분할·enum | `part` 분할(이동만) → 별도 커밋 `InputStage` enum + `_category` + `missingFor()` + `parseBriefing()` 순수 함수·단위 테스트 | 없음 | M (3) |
| **2.5 플로우 골격** | 현행 스킨 유지: 질문 선두 이동, F23/F24 이동, 서브탭, PopScope, 해시 동기화·초기 라우트 클램프, UI 세션 키 + K04 초기화 안내, 남은 항목 1줄, 장 인덱스 앵커, `FollowUpController` + 도크·시트·데스크톱 패널, 허용 문구 4개 갱신 | 배치만 | M (4–5) |
| 3 컴포넌트·스킨 | 격자 원시·도메인 전용 위젯, 다크 ThemeData 커버리지 전수, `FateTokens.v3`/`capture`, 슬라이스 캡처·Blob·공유, 갤러리 리뷰(E1 미감·E3 G2·N0 F-ID) | 갤러리만 | L (8–10) |
| 4 페이지 리스킨 | **시작 PR에서 editorial 삭제** → P06 → P05 → P01 → P07 → P09 → P08 → P03 → P02 → P04 | 페이지 단위 | L (10–12) |
| 5 모션·성능 | 홈 유한 시퀀스, FateRoute, reduce-motion, 성능 예산 측정(프레임 ≤ 16.6ms, 폰트 ≤ 1.5MB, 캡처 스펙 실측), 셈 별칭 삭제 | 마감 | M (3) |
| **합계** | | | **약 34–39 인·일** |

### §8. `scripts/harness_verify.js` 갱신 (Phase 0 PR, 분할 전에 선반영)
```js
// 단일 파일 → 디렉터리(또는 레거시 단일 파일) 연결 읽기
const readScreen = (dir, legacy) => {
  const abs = path.join(root, dir);
  if (fs.existsSync(abs) && fs.statSync(abs).isDirectory()) {
    const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) =>
      e.isDirectory() ? walk(path.join(d, e.name)) : e.name.endsWith('.dart') ? [path.join(d, e.name)] : []);
    return walk(abs).sort().map((f) => fs.readFileSync(f, 'utf8')).join('\n');
  }
  return read(legacy);
};
const inp = readScreen('lib/screens/input', 'lib/screens/input_screen.dart');   // 기존 :35
const rs  = readScreen('lib/screens/result', 'lib/screens/result_screen.dart'); // 기존 :37
const ds  = readScreen('lib/design', 'lib/widgets/common.dart');                // 신규
```
- 기존 검사 유지(:161-163, :193): `_BirthTimePickerDialog`, `ListWheelScrollView`, `_stripBoldMarkers`. `_PillarConfirmCard`는 Phase 4에서 `MyeongpanBoard`로 바뀌므로 `inp.includes('_PillarConfirmCard') || ds.includes('class MyeongpanBoard')`로 완화한다. 완화는 같은 PR에서 한다.
- 신규 검사(하네스 A, UI 정확성 고정):
  - `ds.includes('barGood = 0.7') && ds.includes('barMid = 0.45')`: F54 막대 임계
  - `ds`의 K08 띠 소스에 `collapsible`이 없음: F37 비접힘
  - `CaptureService`의 `kCaptureMaxPixelRatio = 2.5` & `kCaptureMinPixelRatio = 1.75`, `fate_report_` 파일명 접두: F58
  - `assets/fonts/` 합계 바이트 ≤ 1.5MB, `pubspec.yaml`에 `google_fonts` 런타임 사용 시 `allowRuntimeFetching = false` 존재: 폰트 예산
- `build_web.yml` 순서(harness → analyze → test → build)는 그대로 둔다.
