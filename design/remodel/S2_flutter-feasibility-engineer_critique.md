# S2 · E4 Flutter 구현 엔지니어 — 교차 비평

- 노드: E4 (flutter-feasibility-engineer) · Stage S2
- 읽은 파일: `S1_saju-art-director.md`(E1), `S1_ux-flow-architect.md`(E2), `S1_myeongri-visualizer.md`(E3, 참고), `S1_flutter-feasibility-engineer.md`(본인)
- 담당 엣지 (graph.json `debate_edges`): **E4→E1** "구현 제약이 컨셉을 죽이지 않는가", **E4→E2** "새 플로우가 기존 상태·라우팅으로 가능한가"
- R3 적용: 이번 비평에는 BLOCKER가 없다. 모든 항목이 대안이 있는 MAJOR/MINOR이며, 각 항목에 대안을 달았다. 비평의 목적은 컨셉을 지우는 것이 아니라 **같은 장면을 웹에서 60fps·캡처 호환으로 만드는 조건**을 정하는 것이다.

---

## A. E4 → E1 (명판 · Ink & Obang) — 비용·실현 가능성

### [E1] → 전역 타이포그래피 (4패밀리: Hahmlet / IBM Plex Sans KR / Nanum Myeongjo 800 / IBM Plex Mono)
심각도: MAJOR
근거:
- E1 S1 §4 "폰트 예산: 4패밀리 × 최대 2웨이트 = 7파일". 현행도 `pubspec.yaml:37` google_fonts 런타임 fetch라서, 한글 CJK 파일이 가중치마다 따로 오고(파일당 수 MB급) 첫 화면 레이아웃이 점프한다. 7파일이면 현행(최대 6파일)보다 무거워진다.
- **IBM Plex Mono에는 한글 글리프가 없다.** 그런데 E1은 `mono` 토큰을 `itemFormulas`, footer, `원문 대운표`에 지정했다(§4 표 `mono` 행, P08 "수식 상자 … mono 12"). 수식 원문은 한글 문장이다(`compat_engine.dart:161` `'기본 25점 (일지 …-… 합·충·형·해·파 없음) = 25점'`). 그러면 CanvasKit이 한글을 Noto 폴백으로 **글자 단위 혼합 렌더링**한다(베이스라인·자폭 불일치). 폴백 폰트가 아직 안 받아졌을 때 `toImage`(result_screen.dart:1280)를 부르면 PNG에 □(tofu)가 찍힌다. E3 B17(캡처에서 수식 손상)과 F54 수식 실명제를 동시에 건드린다.
- Nanum Myeongjo 800은 KS X 1001 한자 4,888자를 포함한 큰 파일인데, 실제 필요한 한자는 천간 10, 지지 12, 五行 5, 인장 `命·確·定·檢·保·留`, 年月日時 등 약 40자다.

대안:
1. **패밀리는 2개 + 서브셋 1개**: 본문/UI는 `IBM Plex Sans KR`(400/600), 디스플레이는 `Hahmlet`(700, 가변 폰트를 정적 1웨이트로). 간지 한자는 **Nanum Myeongjo 800을 약 40자 서브셋**(수십 KB)으로 에셋 번들한다. 이렇게 하면 E1의 역할 4분리는 그대로 유지된다.
2. `mono` 역할은 **ASCII 전용 문자열에만** 쓴다: K-코드, `HH:mm`, `±n분`, `n / 35`, `/ 100 (K07-R3)`, 점수 숫자. Plex Mono는 라틴 서브셋(약 30KB)만 번들한다. **한글이 섞인 수식·footer·대운표 원문은 `IBM Plex Sans KR` + `FontFeature.tabularFigures()`** 로 쓴다. 정밀한 인상은 자간과 숫자 정렬로 낸다.
3. 모든 폰트는 에셋으로 번들하고 `GoogleFonts.config.allowRuntimeFetching = false`로 둔다. 캡처 전에는 폰트 로드 완료를 보장한다. 예산은 합계 ≤ 1.5MB(본인 S1 성능 예산).

### [E1] → 다크 풀블리드 전환 (`ink.0 #111114` 바탕) — Material 위젯·부트 화면
심각도: MAJOR
근거:
- E1 §1 "크림/네이비/골드… 전면 폐기, 어두운 먹 바탕". 현행 테마는 `ThemeData.light(useMaterial3: true)`(app_theme.dart:93)를 기반으로 색 몇 개만 바꾼다. 그런데 입력 화면에는 테마 기본값을 따르는 Material 위젯이 남아 있다: `DropdownButtonFormField` ×3(날짜 다이얼로그, input_screen.dart:649-802), `AlertDialog`, `TextButton`, `TextField`, `Checkbox`, `SnackBar`(result_screen.dart:1290). 토큰 색만 어둡게 바꾸면 **드롭다운 메뉴 팝업·텍스트 선택 핸들·커서·스낵바가 밝은 기본색으로 튀어나온다.**
- `web/index.html`의 `<body>`에 배경색이 없다(:52-54). Flutter 부트 전 흰 화면이 0.5~2초 보인 뒤 먹색으로 바뀌는 **화이트 플래시**가 생긴다. `manifest.json:6-7`의 background/theme 색은 Flutter 템플릿 기본값 `#0175C2`(파랑)으로 남아 있어, PWA 실행 시 파란 화면이 먼저 보인다.

대안:
1. `ThemeData(brightness: Brightness.dark, colorScheme: ColorScheme.fromSeed(... brightness: dark))`를 기반으로 하고 `dropdownMenuTheme`, `dialogTheme`, `snackBarTheme`, `textSelectionTheme`, `checkboxTheme`, `inputDecorationTheme`까지 v3 토큰으로 정의한다. 공수는 M이고 Phase 1 토큰 작업에 포함한다.
2. `web/index.html`에 `<body style="background:#111114">` + 인장 로고 CSS 스플래시를 넣고 manifest 색도 바꾼다(S).
3. 날짜 드롭다운은 E1이 제안한 `RuledColumnPicker`, 즉 본인 S1의 `WheelColumn` 공유안으로 교체한다. 그러면 팝업 메뉴 자체가 사라져 다크 대응 표면이 줄어든다.

### [E1] → 명판 격자 고정 px (모바일 4열 × 열폭 110·거터 0, 데스크톱 8열 1040 · 열폭 118)
심각도: MAJOR
근거:
- E1 §8 "모바일 콘텐츠 폭 최대 440, 4열, 열폭 110"과 P04 "천간/지지 칸 110×96, 글자 52px". 국내 점유율이 높은 360dp 기기(갤럭시 일반형)에서 좌우 여백 20을 빼면 폭이 320이다. 4×110 = 440이라 **120px가 넘쳐서 `RenderFlex overflowed`가 난다**(릴리스에서는 잘림). P01 카테고리 타일 "각 220 × 최소 232, desc 최대 4줄"도 360dp에서는 타일 폭이 약 160이라 desc 줄 수가 늘어 고정 최소 높이를 넘는다.
- 데스크톱 "좌 3열 명판 레일(sticky) + 우 5열 본문"이면 캡처 영역(F58) 폭이 모바일 440에서 약 650으로 바뀐다. 같은 리포트라도 **기기마다 PNG 비율·줄바꿈이 달라진다.** 현행 maxWidth 480은 3곳에 하드코딩되어 있다(home:18-19, input:242-243, result:175-176).

대안:
1. 격자는 **비율 기반**으로 만든다: `LayoutBuilder`에서 `colW = (width − gutter×(n−1)) / n`. 글자 크기는 `hanja.cell = clamp(colW × 0.47, 36, 52)`. 칸 정사각 비례는 `AspectRatio`로 유지한다. E1의 "모든 블록은 1/2/4열 폭에 스냅" 규칙은 `AppLayout.span(n)` 헬퍼로 그대로 구현할 수 있다.
2. 타일·카드는 최소 높이를 고정하지 않는다. 행 단위 `IntrinsicHeight`(2×2 타일 2행뿐이라 비용 무시 가능)로 높이를 맞춘다.
3. **캡처 프레임은 폭 고정 440 논리px**로 렌더한다. 데스크톱에서도 `CaptureFrame` 안은 440 폭 레이아웃을 쓰고 화면 표시만 5열로 늘린다. 공유 PNG의 일관성을 지키려면 모바일 레이아웃 1종만 캡처하도록 고정하는 쪽이 싸다.

### [E1] → 상시 애니메이션 누적 (히어로 빈 명판 1.2s 뒤집기 무한 반복 + LIVE 점 1.6s 점멸 + 60갑자 고리 12s 회전 + 신호등 발광)
심각도: MINOR
근거:
- E1 P01 "칸은 1.2초마다 한 칸씩 … 뒤집히며(400ms flip)", P01-5 "월광 점 1.6s 점멸", §9 모션 "고리 회전 1회전/12s". 홈에만 무한 루프가 2개 있다. 본인 S1 예산은 "상시 애니메이션 페이지당 ≤ 1"이다. 무한 루프는 래스터 스레드를 계속 깨운다. 히어로가 스크롤로 사라진 뒤에도 돌아서 저사양 모바일 배터리와 스크롤 프레임을 잠식한다.
- 고리 회전을 `CustomPainter.paint`에서 각도만 바꿔 매 프레임 다시 그리면 60눈금 + 한자 라벨 12개의 `TextPainter.layout`이 프레임마다 반복된다.

대안:
1. 히어로 명판 뒤집기는 **로드 시 1회 시퀀스**로 한다(8칸 순차, 약 3초 후 정지). 재생은 히어로가 화면에 있을 때만 하고, `ScrollController.offset > heroH`이면 `AnimationController.stop()`.
2. LIVE 점은 정적 점으로 바꾸거나 등장 시 1회 펄스로 한다.
3. 60갑자 고리(P06)는 **정적 링을 `RepaintBoundary`로 1회 래스터**한 뒤 `RotationTransition`으로 레이어만 돌린다(재페인트 0). 사용자 4주 점등 점은 별도 오버레이 레이어에 둔다. 로딩 화면은 화면에 그것 하나뿐이므로 예산 안이다.
4. 모두 `AppMotion.reduce(context)`(`MediaQuery.disableAnimations`)일 때 정지한다. E1 §9가 이미 명시했으므로 구현 규칙으로 고정한다.

### [E1] → 100틱 점수 고리 · 45° 해치 · 5점 분절 막대 — 캡처 해상도와 미세 선
심각도: MINOR
근거:
- E1 P08 "100틱 점수 고리: 지름 200, 100눈금(1눈금=1점, 3.6° 간격)", §9 "해치 … 1px 사선(간격 6px)", 채점표 "5점마다 1px 눈금 분절". 구현은 `CustomPainter`로 싸다(본인 S1 🟢). 문제는 **캡처 배율**이다. 본인 S1이 제안한 적응형 `pixelRatio = min(2.5, 8192/H, …)`에서 긴 궁합 리포트는 배율이 약 1.6까지 떨어진다. 그러면 1 논리px 눈금은 1.6 물리px라 안티앨리어싱으로 회색 번짐이 생기고, 6px 간격 해치는 모아레를 만든다. 고리 지름 200의 원주는 약 628px로, 눈금 간격이 6.3px뿐이다.
- 점수 카운트업 애니메이션 도중 캡처하면 중간 눈금 수가 찍힌다(E3 G-1 #6, B17).

대안:
1. 선 두께는 `max(1.0, 1.5 / devicePixelRatio)`가 아니라 **논리 1.25px 고정 + 5단위 장눈금 2px**로 한다. 50·80 임계 눈금은 3px + 라벨(E1·E3 공통 요구 충족).
2. 해치 간격은 8px 이상, 선은 1.25px로 한다. `HatchPainter` 하나를 시주 미상 칸·0개 오행·GRAY 원에서 재사용한다.
3. `CaptureService`가 캡처 직전에 `ScoreGauge(animate:false)`로 최종값을 강제한다. 구현은 캡처 모드 플래그 `InheritedWidget`로 하고, 애니메이션 위젯은 이 플래그가 켜지면 `value`를 즉시 반환한다.

### [E1] → 히어로 이미지 "채도 0 + 35% 듀오톤" · 리포트 미니 명판/두 명판 대좌의 데이터 경로
심각도: MINOR
근거:
- E1 P01-2 "기존 `hero_premium.jpg`는 채도 0 + 35% 불투명도 듀오톤". 런타임 `ColorFiltered(matrix)` + `Opacity`는 전면 saveLayer 2회다. 원본 1600×900(194KB, 디코드 약 5.5MB)은 화면에서 약 35%만 보이는데(home_screen.dart:70, 78-83) 그대로 남는다.
- P07 "리포트 머리 미니 명판", P08 "두 명판 대좌", P09 "K04 確定 도장"은 `ResultScreen`이 받는 `user/partner`(result_screen.dart:16-19)의 `saju`·`manualOverride`로 그릴 수 있다. 다만 확정 도장은 **`manualOverride`가 F26 규칙으로 해제된 뒤에는 절대 남으면 안 된다**(E3 B13).

대안:
1. 듀오톤은 **오프라인에서 미리 구운 그레이스케일 세로 크롭 WebP(720w, ≤ 80KB) + `cacheWidth`**로 한다. 이미지를 빼고 E1의 60갑자 라인아트 `CustomPainter`(0KB)를 1순위 배경으로 쓰는 것도 권장한다. errorBuilder 폴백(F01)은 유지한다.
2. 미니 명판·대좌·도장은 P04 `PillarBoard`를 `size: mini` variant로 재사용한다(공수 S). 도장 표시 조건은 `profile.manualOverride == true` 단일 소스로 두고 위젯 테스트로 "입력 변경 후 도장 소멸"을 고정한다.

---

## B. E4 → E2 (질문 먼저·결론 먼저) — 기존 상태·라우팅으로 가능한가

### [E2] → 새 STEP1 "고민"에서 카테고리 전환 · 연애 상대 포함 토글 이동
심각도: MAJOR
근거:
- E2 P05 "카테고리 세그먼트(4택) … 변경 시 `AppState.selectCategory` + 제목·추천 칩 갱신". 그런데 현행 `InputScreen`은 카테고리를 **생성자 final 필드 `widget.category`** 로 받는다. 이 값은 `_categoryAllowsPartner`, `_effectiveNeedsPartner`(input_screen.dart:35-42), 상단 바 제목(:234-236), `_StepBasicInfo`(:387), 추천 칩(:1791-1846), ResultScreen 전달(:196-203)에 직접 쓰인다. `AppState.selectCategory`를 불러도 셸은 **다시 빌드되지 않는다**(`Provider.of(listen:false)`, :49).
- F28 드래프트(`input_draft.dart:9-34`)는 `relationStatus`는 저장하지만 **카테고리·`_includePartnerInLove`(input_screen.dart:33)·질문은 저장하지 않는다.** E2 구조에서는 이 값들이 첫 단계로 올라오는데, 새로고침 뒤 STEP2 서브탭에서 "상대" 노출 여부가 엉뚱하게 복원된다. 솔로를 골랐는데 상대 탭이 보이는 식이다.

대안:
1. `_InputScreenState`에 `late AnalysisCategory _category = widget.category;` 상태 필드를 두고 위 6곳을 `_category`로 치환한다(표시 계층 변경, 공수 S). 카테고리를 바꾸면 `setState` 경유로 드래프트 저장 훅(:59-63)이 그대로 동작한다.
2. 카테고리와 솔로 토글은 **드래프트 스키마를 건드리지 않고 URL 해시 쿼리에 보관**한다(`#/start?c=love&p=solo`). F28 원장 문구("본인/상대 입력+관계상태 저장, 서버 미전송")가 그대로 유지된다. 질문 텍스트는 현행대로 저장하지 않는다(프라이버시, E2도 동의).
3. 카테고리를 궁합에서 기본으로 바꾸면 상대 입력값은 지우지 않고 숨기기만 한다. 다시 바꿨을 때 복원되도록 하고, `_effectiveNeedsPartner`가 ResultScreen 전달 여부를 결정하는 현행 규칙을 유지한다.

### [E2] → 브라우저 히스토리 = 단계 (`/start?c=…&s=1|2|3`, `/report`, 새로고침 시 리다이렉트)
심각도: MAJOR
근거:
- E2 §3 "단계 이동을 `setState(_step++)`가 아닌 히스토리 엔트리로 … `/report`를 새로고침하면 … `/start?s=3`로 돌려보내고 F28 드래프트에서 입력을 복원, F27로 재계산". 현행 앱은 `MaterialApp(home:)`과 익명 `MaterialPageRoute` push 3회(home:224, 299 / input:196)로 된 Navigator 1.0 구조다. 경로 기반 URL은 라우터 재구성(go_router 등 신규 패키지)을 요구한다. path URL 전략으로 가면 **GitHub Pages 배포 경로에서 새로고침 시 404**가 난다(`build_web.yml`에 github.io base-href 분기가 있고, harness_verify.js:219가 검사한다).
- `/start?s=3` 직접 진입이 가능해지면, 드래프트가 불완전할 때(상대 생년월일 없음 등) F09 활성 조건을 **우회해서 명식 확인 화면에 도달**할 수 있다.
- 드래프트는 간지·`manualOverride`를 저장하지 않는다(input_draft.dart:1-2 주석). 새로고침 후 `s=3`에 착지하면 사용자가 K04로 확정했던 명식이 **자동 계산값으로 조용히 바뀐 채** 확인 화면에 보인다. 이전 단계를 거치지 않아 사용자는 재계산된 사실을 모른다.

대안:
1. **1단계(S, 권장)**: 라우터는 그대로 두고 `PopScope(canPop: _step == 0, onPopInvokedWithResult: (_, __) => setState(() => _step--))`로 감싼다. Flutter Web의 Navigator 1.0 브라우저 히스토리 연동에서 **브라우저 뒤로가기·안드로이드 뒤로가기가 이전 단계로** 간다. E2 M5("back 시 이탈 0건")를 신규 패키지 없이 달성한다.
2. **2단계(M, 선택)**: 해시 URL(`#/start?c=compat&s=2`)만 `web.window.history.replaceState`로 동기화하고 표시용으로만 쓴다. 진입 시에는 `s`를 **"최대 허용 단계 = F09 조건을 만족하는 마지막 단계"로 클램프**한다. `s=3`이 요청돼도 명식이 메모리에 없으면 `s=2`로 보내 사용자가 직접 `명식 계산하기`를 누르게 한다(K04 재확정 기회 보장).
3. `/report`는 URL로 노출하지 않는다. 결과는 메모리 의존이고, 새로고침 시 AI 재호출이나 레이트리밋(F41)을 유발할 수 있다.

### [E2] → 하단 질문 도크 → 펼침 채팅 시트(60%→95% 드래그) · F58 캡처
심각도: MAJOR
근거:
- E2 P09 "접힌 도크(하단 고정) … 펼친 채팅 시트(높이 60%→95% 드래그)". 채팅 상태(대화 목록, 로딩 플래그, 입력 컨트롤러)와 `_askFollowUp`(result_screen.dart:126-164)은 `_ResultScreenState` 안에 있다. 시트를 `showModalBottomSheet`로 띄우면 **별도 라우트의 빌드 컨텍스트**라서 부모 `setState`로 새 말풍선·로딩 상태가 갱신되지 않는다. 답변이 와도 시트가 그대로인 버그가 생긴다.
- 모바일 웹(특히 iOS Safari)에서 `DraggableScrollableSheet` + 하단 `TextField` + 소프트 키보드 조합은 `visualViewport` 리사이즈가 불안정하다. 입력창이 키보드 뒤로 숨거나 시트가 튀는 문제가 생긴다.
- 고정 도크(높이 약 64)가 리포트 마지막 영역, 즉 `결과 이미지로 저장 (공유용)` 버튼(result_screen.dart:238-243)과 compatNotice를 가린다.
- 캡처 자체는 안전하다. E2 말대로 도크·시트는 RepaintBoundary(:230) 밖에 있어 F58 범위가 유지되므로, 이 부분은 반대하지 않는다.

대안:
1. 채팅 상태를 `FollowUpController extends ChangeNotifier`(turns, loading, send())로 끌어올리고 `_askFollowUp` 본문은 **이동만** 한다. 시트·도크·데스크톱 패널은 모두 `ListenableBuilder`로 같은 컨트롤러를 구독한다.
2. 시트는 모달 라우트가 아니라 **Scaffold body `Stack` 안의 비모달 `DraggableScrollableSheet`**(`snap: true`, `snapSizes: [0.6, 0.95]`)로 둔다. 입력창은 시트 내부 하단 고정 + `MediaQuery.viewInsetsOf(context).bottom` 패딩으로 처리하고, iOS 실기기 QA를 S5 체크리스트에 넣는다.
3. 리포트 `ListView` 하단 padding을 `도크 높이 + SafeArea`로 늘려 저장 버튼과 주의 문구가 가려지지 않게 한다. 저장 버튼은 상단 바 아이콘(F42)과 함께 2곳 진입을 유지한다.

### [E2] → 데스크톱 2컬럼(입력 좌 280 스테퍼 / 리포트 메인 640 + 우 스티키 360 질문 패널) · 브레이크포인트
심각도: MINOR
근거:
- E2 §5 "≥1024 2-컬럼 … 리포트: 메인 640 + 우측 스티키 360". E1 §8은 같은 목적의 경계를 **≥900 / 1040 / 8열**로 잡았다. 두 안의 브레이크포인트가 600·900·1024로 엇갈린다.
- 메인 폭 640에서 캡처하면 모바일(440~480) PNG와 비율·줄바꿈이 다르다(본인 E1 비평 3번과 같은 문제).
- 채팅이 모바일은 시트, 데스크톱은 패널로 **두 코드 경로**가 되면 F59~F61 회귀 위험이 2배가 된다.

대안:
1. `AppLayout`에 브레이크포인트를 **단일 세트(compact < 600 / medium 600–1023 / expanded ≥ 1024)**로 확정하고 E1의 8열은 expanded에서만 적용한다. 의장 결정 사항으로 S4에 올린다.
2. 채팅 UI는 `FollowUpPanel` 위젯 1개로 만들고 배치만 바꾼다(시트 child 또는 우측 패널 child). 컨트롤러는 위 항목의 `FollowUpController`를 공유한다.
3. 캡처는 화면 폭과 무관하게 `CaptureFrame` 고정 폭 440 레이아웃으로 렌더한다(E1 항목 3과 동일 해법).

### [E2] → 단계 재배치에 따른 F09 활성 조건·"남은 항목 한 줄"·버튼 병합
심각도: MINOR
근거:
- E2 P02 "비활성 버튼 위에 남은 항목 한 줄", P04 "`맞아요, 리포트 받기` (STEP2·STEP3 두 버튼 의미를 한 번에)". 현행 활성 조건은 `_canProceed` 성격의 단일 bool 계산(input_screen.dart:215-230)이고, 하단 버튼 분기는 `_step` 0/1/2 하드코딩(:288-321)이다. 원인 문구를 bool과 **따로 구현하면 두 규칙이 어긋난다.** 예를 들어 버튼은 활성인데 "남은 항목"이 표시될 수 있다.
- 계산 트리거(`명식 계산하기`, :135-192)가 새 순서에서 index 0에서 1로 이동하고 ResultScreen push(:196)가 index 2에서 바로 일어난다. 단계 인덱스를 숫자로 비교하는 곳이 남아 있으면 F27·F09가 깨진다. F09 원장의 버튼 라벨(`맞아요, 다음으로`, `리포트 받기`)이 하나로 합쳐지는 것은 N0 판단 사항이다.

대안:
1. `List<MissingField> missingFor(step)` 순수 함수 하나에서 `canProceed = missing.isEmpty`와 안내 문구를 **동시에 파생**한다. 본인 S1 Phase 2 `input_rules.dart`에 넣고 단위 테스트로 기존 bool과 동치임을 검증한다.
2. 단계는 정수 대신 `enum InputStep { question, birth, confirm }`로 바꾸고 버튼·트리거 분기를 enum `switch`로 재작성한다(컴파일러가 누락 분기를 잡는다).
3. 라벨 병합이 N0에서 거부되면 E2가 제시한 대안(버튼 `리포트 받기` + 캡션 `맞아요, 이 명식으로 분석할게요`)으로 간다. 구현 비용은 동일하다(S).

---

## 요약 표

| # | 엣지 | 대상 | 심각도 | 핵심 대안 |
|---|---|---|---|---|
| 1 | E4→E1 | 4패밀리 폰트, Plex Mono 한글 혼합 | MAJOR | 2패밀리 + 한자 40자 서브셋, mono는 ASCII 전용, 전량 에셋 번들 |
| 2 | E4→E1 | 다크 전환 시 Material 기본 위젯·화이트 플래시 | MAJOR | dark ColorScheme 기반 컴포넌트 테마 전수 정의, index.html 배경·스플래시 |
| 3 | E4→E1 | 고정 px 4/8열 격자 | MAJOR | 비율 격자 + clamp 글자, 캡처 고정 폭 440 |
| 4 | E4→E1 | 상시 애니메이션 누적 | MINOR | 1회 시퀀스, 화면 밖 정지, 링은 RotationTransition |
| 5 | E4→E1 | 100틱·해치 미세선 vs 캡처 배율 | MINOR | 1.25px·간격 8px, 캡처 시 animate:false |
| 6 | E4→E1 | 듀오톤 런타임 필터, 미니 명판·도장 데이터 | MINOR | 사전 가공 WebP 또는 페인터, PillarBoard mini 재사용 |
| 7 | E4→E2 | 셸 내 카테고리 전환·솔로 토글 | MAJOR | `_category` 상태화, URL 해시 쿼리 보관(드래프트 스키마 불변) |
| 8 | E4→E2 | 경로 라우팅·새로고침 리다이렉트 | MAJOR | PopScope 단계 뒤로가기(S), 해시 동기화 + 단계 클램프(M), /report 비노출 |
| 9 | E4→E2 | 채팅 시트 상태·키보드·가림 | MAJOR | FollowUpController + 비모달 시트 + 하단 패딩 |
| 10 | E4→E2 | 데스크톱 2컬럼·브레이크포인트 불일치 | MINOR | 단일 브레이크포인트, FollowUpPanel 1개, 캡처 고정 폭 |
| 11 | E4→E2 | F09 원인 문구·단계 인덱스 재배치 | MINOR | missingFor() 단일 소스, enum InputStep |
