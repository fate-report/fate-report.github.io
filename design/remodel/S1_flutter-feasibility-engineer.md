# S1 · E4 Flutter 구현 엔지니어 — Blind 독립 제안

- 노드: E4 (flutter-feasibility-engineer) · Stage S1 (Blind, 다른 S1 파일 미열람)
- 입력: `S0_feature_ledger.md`(F01~F62), `pubspec.yaml`, `web/index.html`, `lib/main.dart`, `lib/theme/app_theme.dart`, `lib/widgets/common.dart`, `lib/services/app_state.dart`, `lib/services/input_draft*.dart`, `lib/screens/*`, `scripts/harness_verify.js`, `.github/workflows/build_web.yml`
- 불변 범위: `lib/manseryeok/**`, `lib/compat/**`, `lib/services/{ai_service,prompt_builder,mock_data}.dart`, `lib/models/**`, `lib/content/copy.dart`의 **문구 값**. 바꾸는 것은 `lib/theme`, `lib/widgets`, `lib/screens`(표시 계층), `web/index.html`, `pubspec.yaml`(fonts/assets), `capture_helper_web.dart`(저장 방식)뿐이다.
- 공수 표기: **S** ≤ 1인·일, **M** 2~4인·일, **L** 5인·일 이상.

---

## 글로벌 컨셉 — "스킨을 갈아끼울 수 있는 앱" (Token Layer v3 + 컴포넌트 라이브러리 + 화면 분할)

엔지니어 관점의 핵심 주장: **대형 리디자인의 비용과 위험은 '그림'이 아니라 '하드코딩'에서 나온다.** 현재 화면 3개 파일에 스타일 리터럴이 수백 개 흩어져 있어(아래 부채 표), 어떤 비주얼 안이 채택되든 지금 구조로는 "전 화면 손작업 + 기능 누락 위험"이 된다. 그래서 E4안은 특정 미감을 강요하지 않고, **E1이 어떤 컨셉을 고르든 토큰 값 교체 + 컴포넌트 형태 교체만으로 G4(5축 중 4축 변화)를 달성할 수 있는 골격**을 먼저 깐다.

### 1. Token Layer v3 (`lib/design/tokens/`)

현행 `app_theme.dart`는 색(`AppColors` 6-28)·라운드 3종(`AppRadius` 30-34)·그라데이션·그림자만 있고 **간격·타이포 스케일·모션·레이아웃 토큰이 없다**. v3는 6계층 + ThemeExtension 1개로 구성한다.

| 토큰 | 파일 | 내용 | 비고 |
|---|---|---|---|
| `AppColors` (semantic) | `colors.dart` | `surface/surfaceAlt/surfaceInverse`, `ink/inkMuted/inkInverse`, `accent/accentSoft`, `highlight`(형광펜 F46), `line`, `scrim` | 원시 팔레트(`_Palette`)와 의미 토큰 분리. 화면은 의미 토큰만 참조 |
| `AppSignal` | `signal.dart` | `green/yellow/red/gray` + `bg/onColor` 쌍, **채점 막대 임계값 상수 `barGood=0.7`, `barMid=0.45`** | result_screen.dart:1178-1180의 임계값을 상수로 승격(값 불변). G2 단일 출처 |
| `AppElement` | `element.dart` | 목·화·토·금·수 5색 + 연한 배경 | 현재 input_screen.dart:2227-2233 private 맵 → 단일 출처. E3 검수 대상 |
| `AppTypo` | `typo.dart` | `display/headline/title/body/bodyStrong/label/caption/numeric` (+`hanja`) | `numeric`은 `FontFeature.tabularFigures()` — 점수·나이·분 정렬. 화면에서 `GoogleFonts.*` 직접 호출 금지 |
| `AppSpacing` | `spacing.dart` | 4pt 스케일 `x1=4 … x12=48`, `pageGutter`, `cardPad`, `sectionGap` | 현재 SizedBox 숫자 리터럴 153곳 대체 |
| `AppRadius` | `radius.dart` | `xs/sm/md/lg/xl/pill` + `ShapeBorder` 프리셋(`card`, `seal`(모서리 컷), `ticket`) | 컴포넌트 "형태" 축(G4)을 토큰으로 제어 |
| `AppMotion` | `motion.dart` | `fast 150ms / base 240ms / slow 400ms`, `curveEnter/curveExit`, `reduce(context)` | `MediaQuery.disableAnimations`면 0ms. 무한 애니메이션은 토큰으로 금지 |
| `AppLayout` | `layout.dart` | `maxContent=480`(현행 3곳 하드코딩: home:18-19, input:242-243, result:175-176), `wide=840` 브레이크포인트 | 레이아웃 그리드 축(G4) 변경을 1곳에서 |

**ThemeExtension**: `FateTokens extends ThemeExtension<FateTokens>`가 위 값을 묶고 `context.fate.colors.surface`처럼 접근한다. `copyWith/lerp` 구현으로 스킨 2종(예: 라이트 에디토리얼 / 다크 잉크)을 `ThemeData.extensions`에서 교체 가능 — E1이 다크/라이트 중 무엇을 고르든 코드 변경은 토큰 값뿐.

```dart
// lib/design/tokens/fate_theme.dart (요지)
@immutable
class FateTokens extends ThemeExtension<FateTokens> {
  final FateColors colors; final FateTypo typo; final FateShapes shapes;
  const FateTokens({required this.colors, required this.typo, required this.shapes});
  static const editorial = FateTokens(/* v2 값 그대로 = 회귀 0 */);
  static const v3 = FateTokens(/* E1 확정 값 */);
  @override FateTokens copyWith({...}) => ...;
  @override FateTokens lerp(FateTokens? o, double t) => t < .5 ? this : o!;
}
extension FateX on BuildContext { FateTokens get fate => Theme.of(this).extension<FateTokens>()!; }
```

**하위 호환 셈(shim)**: 기존 `AppColors.gold`, `AppTheme.serif()/sans()`는 Phase 1에서 v3 토큰을 가리키는 `@Deprecated` 별칭으로 남긴다 → 화면을 한 줄도 안 고쳐도 빌드·배포 가능, 이후 페이지 단위로 제거.

### 2. 컴포넌트 라이브러리 분리 (`lib/design/components/`)

`common.dart`(270줄, 11클래스)는 "카드·버튼·헤더"만 있고, 리포트·명식·피커의 반복 패턴은 각 화면에 private으로 복제되어 있다. v3는 **기능 F-ID 단위로 1컴포넌트**를 원칙으로 한다(감사 추적 용이).

```
lib/design/
  tokens/        colors.dart signal.dart element.dart typo.dart spacing.dart radius.dart motion.dart layout.dart fate_theme.dart
  components/
    surface/     fate_card.dart (variant: plain/elevated/inverse/outlined/paper) · section_header.dart · divider_ornament.dart
    action/      fate_button.dart (primary/secondary/ghost, disabled=반투명 F09) · icon_action.dart · text_action.dart(“수정” 최소 44px)
    input/       field_tile.dart (placeholder/value/disabled/error) · segmented_choice.dart · check_row.dart · fate_text_field.dart
    feedback/    callout.dart (info/warn/hold/error — K08 F37·F53·F18 공용) · fate_badge.dart · audit_badge.dart(F49) · fate_snackbar.dart
    navigation/  fate_top_bar.dart (F08/F42) · step_progress.dart (3분할 F08) · fate_route.dart (PageRouteBuilder 전환)
    sheet/       fate_sheet.dart (dialog ↔ bottom sheet 반응형 셸) · wheel_column.dart (ListWheelScrollView 래퍼)
    saju/        pillar_board.dart(F30) · element_bars.dart(F34) · daeun_strip.dart(F36) · day_master_card.dart(F33)
    report/      highlight_text.dart(F46) · briefing_view.dart(F45) · factor_list_card.dart(F47) · numbered_action_card.dart(F48)
                 score_gauge.dart(F51, CustomPainter) · signal_light.dart(F52) · score_table.dart(F54) · question_banner.dart(F43)
    chat/        chat_bubble.dart(F60) · chat_composer.dart(F61) · quick_ask_chips.dart(F59)
    capture/     capture_frame.dart(F58 경계+배경 고정) · capture_service.dart(픽셀비 적응·폰트 대기)
  gallery/       component_gallery.dart  (kDebugMode 또는 --dart-define=GALLERY=true 에서만 라우팅)
```

- 컴포넌트는 **데이터만 받고 문구는 호출부가 넘긴다**(문구 원문 보존은 화면/copy.dart 책임, 컴포넌트는 표시만).
- `briefing_view`의 문단 파싱(`###`, `**소제목**`, `[궁합 정량 요약`, 리드 문단: result_screen.dart:465-638)은 **순수 함수 `parseBriefing(String) → List<BriefingBlock>`**로 추출해 단위 테스트한다. 파싱 규칙은 한 글자도 바꾸지 않는다.

### 3. 화면 파일 분할 — `input_screen.dart` 2,749줄 해체안

현황: 14개 클래스, 그중 `_PersonFormState`(617-1458, 약 840줄)가 날짜·시간·지역 다이얼로그 3종을 품고, `_PillarConfirmCardState`(2224-2749, 약 520줄)가 명식판·오행·대운·K08 박스를 전부 그린다. 한국어 문자열 리터럴 147개가 파일 안에 직접 있다.

**전략: Dart `part`/`part of`로 1차 분할** — private 클래스명(`_BirthTimePickerDialog`, `_PillarConfirmCard`)과 `_InputScreenState._clampDateForCalendar/_maxValidDay/_parseTime/_hasInvalidTimeInput`(input_screen.dart:445, 539, 659, 808, 857, 1128, 1279에서 다른 클래스가 private 정적 호출) 접근이 그대로 유지되어 **로직 diff 0, 이동만** 하는 분할이 가능하다. 2차(Phase 4)에서 리프 위젯만 `design/components`로 공개 승격.

```
lib/screens/input/
  input_screen.dart              (library) _InputScreenState: _step, setState→InputDraft.save 훅(59-63), 계산(135-192), 하단 버튼(288-321)  ~380줄
  input_rules.dart               part: _parseTime/_normalizeTime/_maxValidDay/_clampDateForCalendar (90-155)  ~90줄
  step_basic_info.dart           part: _StepBasicInfo + manualOverride 해제 콜백(386-572)  ~190줄
  person_form.dart               part: _PersonForm/_PersonFormState 필드 레이아웃만(1114-1458)  ~350줄
  relation_selector.dart         part: _Choice, _RelationSelector (1459-1550)  ~95줄
  dialogs/date_dialog.dart       part: _showManseryeokDatePicker (649-802)  ~160줄
  dialogs/birth_time_dialog.dart part: _showAnimatedTimePicker + _BirthTimePickerDialog(807-873, 1850-2204)  ~420줄
  dialogs/place_dialog.dart      part: 지역 검색 (875-1112)  ~240줄
  step_confirm.dart              part: _StepConfirm + _showEditDialog(K04)(1551-1743)  ~200줄
  pillar_confirm_card.dart       part: _PillarConfirmCard (2207-2749)  ~540줄 → Phase 4에서 saju/* 컴포넌트로 300줄 이하
  step_question.dart             part: _StepQuestion (1747-1846)  ~100줄
```

동일 방식으로 `result_screen.dart`(1,374줄) → `result/{result_screen, report_general, report_compat, briefing, follow_up, loading_error}.dart`, `home_screen.dart`(590줄) → `home/{home_screen, hero, categories, trust, topics, faq, footer}.dart`.

> ⚠️ **CI 게이트 동반 수정 필수**: `scripts/harness_verify.js:35,37`이 `lib/screens/input_screen.dart`·`result_screen.dart` **단일 파일 문자열**을 읽고, `:161-163`에서 `_BirthTimePickerDialog`·`ListWheelScrollView`·`_PillarConfirmCard`, `:193`에서 `_stripBoldMarkers` 존재를 검사한다. 분할 PR에서 `read()`를 "디렉터리 내 *.dart 연결" 헬퍼로 바꾸지 않으면 배포 파이프라인(`build_web.yml` 1단계)이 즉시 실패한다. 검사 의미(K-하네스 A/B)는 그대로 유지.

### 4. 안전망 — "기능 잠금을 테스트로"

리디자인이 싸려면 "F-ID가 살아 있는가"를 사람이 아니라 CI가 봐야 한다.
- `test/ui/fid_smoke_test.dart`: `mock_data.dart` 픽스처로 각 화면을 pump 후 **원장 문구 원문**을 `find.text`/`find.textContaining`으로 검사 (예: `K04 확정 저장`, `초록불 (80~100점) · 안정적 조화`, `궁합 판정 보류 (K08)`, `출생시간을 몰라 시주는…`, `/ 100 (K07-R3)`). F31/F37/F49/F52/F54/F56은 필수.
- 행동 테스트: F26(입력 변경 → `manualOverride=false`), F28(setState → 드래프트 저장), F09(버튼 비활성 조건), F56(보류 시 게이지·채점표 미표시).
- 골든 테스트: 컴포넌트 단위(`pillar_board`, `score_table`, `signal_light`, `audit_badge`)만. 폰트를 에셋 번들링해야 골든이 결정적(현재 google_fonts 런타임 fetch라 테스트 환경에서 불안정).

---

## 현행 기술 부채·제약 (근거: file:line, grep 집계)

### A. 스타일 하드코딩 집계 (grep, 2026-12-12 기준)

| 지표 | home_screen | input_screen | result_screen | 합계(화면) | 의미 |
|---|---:|---:|---:|---:|---|
| `Color(0x…)` 직접 리터럴 | 6 | 5 | 0 | **11** | home:62-63,92,106-108 / input:2228-2232(오행) |
| Material `Colors.*` 직접 | 12 | 9 | 0 | **21** | `Colors.white/transparent/black` 등 |
| `AppColors.*` 참조 | 33 | 124 | 86 | 243 | 토큰 참조는 많지만 **의미가 아닌 색 이름**(gold/muted) 참조 → 스킨 교체 시 의미 붕괴 |
| `.withValues(alpha:` 임의 투명도 | 15 | 12 | 13 | **40** | 예: result:295 `muted@0.7`, :776 `@0.45` — 토큰 밖 파생색 |
| `GoogleFonts.*` 직접 호출 | 0 | 0 | **30** | 30 | result_screen만 `AppTheme` 우회(serif 18, sans 12) → 타이포 교체 누락 1순위 |
| `size:`/`fontSize:` 숫자 리터럴 | 24 | 86 | 19 | **129** | 스케일 없음(11.5, 14.8, 15.5, 16.5 … 소수점 크기 난립) |
| `BorderRadius.circular(n)` 리터럴 | 7 | 36 | 11 | **54** | `AppRadius` 사용은 4회뿐 |
| `SizedBox(height/width: n)` | 23 | 70 | 60 | **153** | 간격 토큰 부재 |
| `EdgeInsets.*` | 17 | 44 | 34 | 95 | 패딩 토큰 부재 |
| 한국어 문자열 리터럴(화면 내) | 13 | 147 | 46 | 206 | copy.dart 경유는 10회뿐 → 파일 분할 시 문구 유실 위험(F-ID 스모크 테스트로 방어) |

결론: **색은 반쯤 토큰화, 타이포·간격·라운드·투명도는 사실상 미토큰화.** 토큰 v3 없이 리스킨하면 수정 지점이 약 700곳이며, 이게 대형 리디자인 비용의 본체다.

### B. 폰트 로딩 (Web)
- `pubspec.yaml:37` `google_fonts: ^6.2.1`, `fonts:` 섹션 없음(:72-90 주석) → **Noto Sans KR / Noto Serif KR을 런타임에 fonts.gstatic.com에서 가중치별로 받는다.** 사용 가중치: sans w400/500/600/700, serif w600/700 ⇒ 최대 6개 CJK 파일(가중치당 수 MB급, 실측 필요).
- 결과: 첫 진입 시 폰트 도착 전 대체 글꼴로 그려졌다가 교체되는 레이아웃 점프(헤드라인 줄바꿈 변화), 저속망에서 수 초 지연.
- **캡처 위험**: `result_screen.dart:1280` `toImage` 시점에 폰트 fetch가 끝나지 않았으면 PNG에 대체 글꼴이 박힌다(`GoogleFonts.pendingFonts()` 대기 없음).
- `web/index.html`에 폰트 preconnect/preload, 로딩 스플래시 없음(:1-55). `:23-26` no-cache 메타 + `:39-50` 서비스워커·캐시 강제 삭제 → 오프라인/재방문 캐시 이점 없음(의도된 정책으로 보이나 폰트·이미지 무게가 그대로 체감됨).
- 한자: 명식판 한자(천간 10 + 지지 12)와 해설의 五行 한자는 Noto Serif KR 글리프에 의존 → 폰트 서브셋 시 **한자 화이트리스트 필수**.

### C. 히어로 이미지
- `assets/images/hero_premium.jpg` **1600×900(가로형), 194KB**, `home_screen.dart:78-83` `BoxFit.cover` + 높이 `screenH.clamp(640,780)`(:70) + 폭 최대 480 → 실제 보이는 영역은 원본 폭의 약 35%(≈554px/1600). 디코드 텍스처 1600×900×4B ≈ **5.5MB GPU 메모리**를 35% 쓰려고 점유.
- `cacheWidth` 미지정, 세로 크롭본 없음, errorBuilder만 존재(F01 보존 대상).
- `web/promo.html`(4.99MB), `web/fate_report_reels_15s.mp4`(1.87MB)가 `web/`에 있어 매 배포 산출물에 포함(앱 로딩엔 무영향, 배포 용량·캐시 정책엔 영향).

### D. PNG 캡처(F58) 제약
- `result_screen.dart:230-236` 리포트 전체가 **ListView의 단일 자식 RepaintBoundary** + 내부 `AppGradients.page` 배경(:233-234). → 리포트를 여러 Sliver/ListView 자식으로 쪼개거나, **가로 캐러셀·탭으로 바꾸면 화면 밖 카드는 페인트되지 않아 캡처 불가.**
- `:1280` `pixelRatio: 2.5` 고정. 폭 480 → 1200px. 긴 리포트(추정 4,000~6,000 논리px)면 높이 10,000~15,000px → 1200×15,000 ≈ **18MP**: iOS Safari 캔버스 면적 한도(약 16.7MP)·모바일 WebGL `MAX_TEXTURE_SIZE`(4096~16384) 초과 가능 → 저사양/iOS에서 저장 실패(F58 실패 스낵바) 위험이 **이미 존재**하며, 리디자인으로 카드가 커지면 악화.
- `capture_helper_web.dart:5-14` PNG를 **base64 data URL**로 `<a download>` 클릭. 수 MB PNG의 data URL은 메모리 2~3배 사용, iOS Safari는 `download` 속성 처리 불안정. → `Blob` + `URL.createObjectURL` + (모바일) Web Share API(`navigator.share({files})`)로 교체 권장(저장 로직만, UI 무관).
- BackdropFilter·ShaderMask는 경계 안이면 캡처되지만, **HtmlElementView(플랫폼 뷰: 비디오/iframe)는 캡처 불가.** 공유 영역에 HTML 요소 금지.
- 점수 카운트업 등 애니메이션 중 캡처하면 중간값이 박힘 → 캡처 프레임은 "최종 상태" 강제 필요.

### E. 입력 상호작용 제약
- 휠 피커: `input_screen.dart:1917-1966` `ListWheelScrollView.useDelegate`(itemExtent 42, magnifier) + 데스크톱 마우스 드래그는 `main.dart:14-25` `_FateScrollBehavior.dragDevices`에 의존. 휠을 커스텀 페인터로 재구현하거나 ScrollBehavior를 지역적으로 덮으면 **데스크톱 드래그 회귀.** 또한 harness 문자열 검사 대상.
- 드래프트 저장은 `_InputScreenState.setState` 오버라이드(input_screen.dart:59-63)에 기생 → 하위 위젯이 자체 setState로 프로필을 바꾸면 저장 누락(F28). 현재 모든 프로필 변경이 `onChanged` 콜백으로 부모에 올라오는 구조(:417-468)를 **절대 유지**.
- 상태: `AppState`(app_state.dart:6-18)는 카테고리·프로필·질문만 보유, `_step`·`_includePartnerInLove`·`_questionCtrl`은 InputScreen 로컬(input_screen.dart:27-33). 라우팅은 `MaterialPageRoute` push 3회(home:224,299 / input:196). URL 라우터(go_router) 도입 시 새로고침 후 `/result` 직접 진입 = 메모리 상태 없음 → 불가. **명령형 Navigator 유지 + 전환 애니메이션만 교체** 권장.
- 다이얼로그 4종이 `showDialog`(input:655, 880, 1656 + 시간 피커). 바텀시트 전환은 가능하나 지역 검색(키보드)·휠(드래그) 충돌 주의 → `enableDrag:false`, `isScrollControlled:true`, `viewInsets` 패딩.

---

## 구현 예산 — Flutter Web(CanvasKit, CI 3.35.4 기준)에서 싼 것 vs 비싼 것

HTML 렌더러는 현행 Flutter에서 제거되어 **CanvasKit(기본) / skwasm(--wasm)** 뿐이다. 모든 것이 WebGL 캔버스에 그려지므로 "CSS라면 공짜"인 효과가 여기선 공짜가 아니다.

| 등급 | 기법 | 판단 | 사용 규칙 |
|---|---|---|---|
| 🟢 싸다 | 단색·선형/방사 그라데이션, RRect, `ShapeBorder` 커스텀 형태(컷 코너·도장형) | GPU 단일 드로우 | 자유. 형태 축(G4)은 여기서 해결 |
| 🟢 | 정적 `CustomPainter`(게이지 호, 명식판 괘선, 오행 막대/레이더, 신호등 램프, 별자리 패턴) | 1회 래스터 후 캐시 | `RepaintBoundary`로 감싸고 `shouldRepaint` 정확히 |
| 🟢 | 1회성 암시적 애니메이션(`AnimatedSwitcher/Size/Opacity`, 페이드·슬라이드 등장, 숫자 카운트업) | 짧고 국소적 | ≤ 400ms, 동시 1~2개, `AppMotion.reduce` 존중 |
| 🟢 | Transform/Opacity 애니메이션(작은 서브트리) | 합성만 | 페이지 전환 `FateRoute`(fade+slide 240ms) |
| 🟡 중간 | 카드마다 `BoxShadow` 2겹(현행 `AppShadows.card` = 2겹 blur 24/6) × 리포트 12장 | 스크롤 시 재래스터 비용 누적 | 카드당 1겹, blur ≤ 16 또는 그림자 대신 1px 라인+면 대비 |
| 🟡 | `ShaderMask`(그라데이션 텍스트), `Opacity` 위젯(큰 서브트리), `ColorFiltered`, 복잡 `ClipPath` | saveLayer 발생 | 헤드라인 1~2곳만, 스크롤 영역 반복 금지 |
| 🟡 | 무한 루프 애니메이션 1개(로딩 오비트) | 래스터 스레드 상시 점유 | 로딩 화면(P06)에서만, dispose 확실히 |
| 🔴 비싸다 | `BackdropFilter`(글래스모피즘) | 매 프레임 전체 배경 saveLayer+blur. 저사양 Android Chrome 스크롤 시 프레임 반토막 | **스크롤 콘텐츠 내 0개.** 고정 오버레이 1개·sigma ≤ 8까지만 허용, 대안 = 미리 블러된 반투명 면(α 0.85~0.92) |
| 🔴 | `FragmentProgram` 커스텀 셰이더(.frag) | 지원은 되나 최초 컴파일 지연 + 전면 셰이딩 비용 | 히어로 1곳, 정지 프레임 또는 저fps(≤ 30) + 폴백 그라데이션 필수 |
| 🔴 | 대형 비트맵(배경 텍스처·일러스트 다수), 파티클 수백 개, Lottie/Rive 신규 패키지 | 다운로드·디코드·메모리·번들 증가 | 텍스처는 512px 타일 반복 1장 이하, 일러스트는 SVG→CustomPainter 경로로 |
| 🔴 | 리포트를 캐러셀/탭/Sliver 분할 | 캡처(F58) 붕괴 | 필요 시 오프스크린 "캡처 전용 레이아웃" 별도 렌더(M) |

### 성능 예산(제안 수치 — S5 G3 측정 기준)
- **프레임**: 중급 Android(예: 갤럭시 A 시리즈급) Chrome에서 스크롤 시 프레임 ≤ 16.6ms, 래스터 ≤ 10ms. 동시에 움직이는 애니메이션 ≤ 2개.
- **첫 화면**: 4G 기준 첫 의미 있는 페인트 ≤ 3.5s, 폰트로 인한 레이아웃 점프 0회(번들 폰트 + 스플래시).
- **전송량(앱 고유분)**: 폰트 합계 ≤ 1.5MB(2패밀리 × 최대 3가중치, 서브셋), 히어로 ≤ 120KB(세로 720w WebP 또는 페인터 대체), 신규 패키지 0개 원칙(추가 시 main.dart.js +100KB당 E4 승인).
- **이미지 메모리**: 디코드 텍스처 합계 ≤ 8MB(`cacheWidth` 지정).
- **캡처**: 출력 긴 변 ≤ 8,192px, 면적 ≤ 16MP. `pixelRatio = min(2.5, 8192/H, sqrt(16e6/(W·H)))` 적응형. 캡처 전 `await` 폰트·애니메이션 완료.
- **효과 쿼터(페이지당)**: BackdropFilter 0(다이얼로그 배리어 1 예외), ShaderMask ≤ 2, 상시 애니메이션 ≤ 1, 그림자 카드당 1겹.

### 폰트 전략(권장)
- `google_fonts` 런타임 fetch → **에셋 번들(서브셋 TTF/OTF)** 전환: 한글 KS X 1001 2,350자 + ASCII + 기호 + **코드에서 추출한 한자 전량**(스크립트로 `lib/**`의 CJK 한자 수집). 패밀리는 본문 산세리프 1 + 디스플레이(명조/브러시 계열) 1, 가중치 합계 ≤ 5.
- AI 응답에 서브셋 밖 글자가 오면 CanvasKit의 자동 Noto 폴백이 해당 글리프만 내려받으므로 깨지지 않는다(폴백 글꼴 모양 차이만 존재).
- 테스트에서도 같은 폰트를 쓰므로 골든 테스트 결정성 확보.

---

## 페이지별 제안

> 공통: 각 페이지는 "화면 파일 = 레이아웃 조립 + 문구 + 콜백 배선", "컴포넌트 = 표시"로 나눈다. 문구는 원장 원문 그대로 컴포넌트 파라미터로 전달.

### P01 · 홈 / 랜딩 (`home/`)
- **컴포넌트**: `HeroStage`(배경 슬롯: 이미지 | 정적 CustomPainter 성도(星圖)/명식 원판 패턴 | 그라데이션, + 가독성 스크림 토큰) · `BrandMark` · `FateButton.primary`(CTA) · `CategoryTile`×4(아이콘·questionTitle·desc·plainName 태그·화살표) · `TrustItem`×5(번호 배지) · `TopicChip`(비조작, `ExcludeSemantics` 아님 — 표시용 라벨) · `FaqAccordion`(`AnimatedSize`) · `NoticeBlock`.
- **재사용**: `TopicChip`=P05 추천칩 스타일 공유, `FaqAccordion`=P04 대운표 토글과 동일 `ExpandableSection`, `NoticeBlock`=P07 F50·P08 F57.
- **엔지니어 제안**: 히어로 사진을 **세로 720w WebP(≤120KB) + `cacheWidth`**로 교체하거나, 아예 `CustomPainter` 생성형 패턴(0KB, 해상도 독립)으로 대체. 이미지 유지 시 errorBuilder 폴백 그라데이션 유지(F01).
- **공수**: M (히어로 S + 섹션 5종 S×5).
- **리스크**: 히어로 높이 로직(home:68-70)과 텍스트 그림자(:61-64) 가독성; 셰이더 히어로 제안 시 첫 프레임 지연 → 정지 폴백 필수; 카테고리 순서(궁합→연애→반복패턴→기본) copy.dart 순서 의존 유지.
- 매핑 F-ID: F01, F02, F03, F04, F05, F06, F07

### P02 · STEP1 기본 정보 입력 (`input/step_basic_info.dart`, `person_form.dart`)
- **컴포넌트**: `FateTopBar` + `StepProgress`(3분할, 단계명 텍스트 포함) · `FormSectionCard`(나/상대) · `FateTextField`(이름) · `SegmentedChoice`(성별 2 / 달력 3 / 연애 상대 포함 2 / 관계 6 → 하나의 컴포넌트, 칩·세그먼트 형태는 토큰 variant) · `FieldTile`(생년월일·출생시간·출생지역: placeholder/value/disabled/error 4상태, 진태양시 보조라인 슬롯) · `CheckRow`(시간 모름, 지역시 보정) · `Callout(info|error)`(성별 필수 안내 F11, 음력 안내 F13, 서울 기본 F22, 시간 무효 F18) · 하단 `StickyActionBar`(F09).
- **재사용**: 본인/상대 폼은 **동일 `_PersonForm` 1개**(현행 구조 유지, F25). `FieldTile`의 trailing 슬롯에 `(진태양시 ±n분)` 표시.
- **공수**: L (필드 다수 + 147개 문구 이관 + 상태 4종 디자인).
- **리스크**: F26 수동확정 해제가 콜백 내부(input_screen.dart:431-468, 525-566)에 있으므로 **콜백 본문은 이동만, 수정 금지**. F28 드래프트는 부모 setState 경유 유지. 비활성 버튼은 `onPressed:null`+반투명 규칙(F09) 유지. 단계 병합 등 플로우 변경 제안이 오면 `_step` 정수 상태와 하단 버튼 분기(:288-321)를 재설계해야 하므로 별도 M 추가.
- 매핑 F-ID: F08, F09, F10, F11, F12(필드), F13, F15, F18, F19, F20, F22, F23, F24, F25, F26, F27, F28

### P03 · 출생시간 휠 피커 · 날짜/지역 다이얼로그 (`input/dialogs/*`)
- **컴포넌트**: `FateSheet`(폭 < 600 바텀시트 / 이상 센터 다이얼로그, 바깥 탭 닫힘 F16) · `WheelColumn`(ListWheelScrollView 래퍼 — 선택 밴드는 magnifier 대신 **정적 오버레이 페인트**로 형태 변경 가능, 탭 시 animateToItem 220ms 유지) · `SijinPreviewBanner`(F17, `AnimatedSwitcher`) · `TimeBadge`(HH:mm) · 날짜 선택은 드롭다운 3개 → **`WheelColumn` 3개로 통일 가능**(연 1920~현재 역순, `n월(윤)` 라벨, 대/소월 일수 제한, `→ 양력 …` 미리보기 라인 F14) · `PlaceSearchList`(`ListView.builder` 161행, 권역 태그·±n분·체크) · `RegionChips` · `EmptyState`(`전체 지역에서 다시 찾기`).
- **재사용**: 시간·날짜 피커가 `WheelColumn` 공유 → 형태 일관성 + 코드 감소. `Callout(warn)`로 윤달 자동변환 경고(F14).
- **공수**: M (시간 피커 재스킨 S, 날짜 휠 전환 M, 지역 검색 S).
- **리스크**: 데스크톱 드래그는 `main.dart:14-25` ScrollBehavior 의존 — 시트 내부에서 `ScrollConfiguration` 재정의 금지. 바텀시트 드래그-닫기와 휠 드래그 충돌 → `enableDrag:false`. 지역 검색 시 모바일 키보드가 시트를 가림 → `MediaQuery.viewInsets` 패딩. 날짜를 휠로 바꿔도 `LunarConverter`/`_maxValidDay` 호출은 그대로(로직 불변). harness 문자열(`_BirthTimePickerDialog`, `ListWheelScrollView`) 유지.
- 매핑 F-ID: F12(다이얼로그), F14, F16, F17, F21

### P04 · STEP2 명식 확인 · 직접 수정 (`input/step_confirm.dart`, `pillar_confirm_card.dart` → `design/components/saju/*`)
- **컴포넌트**: `PillarBoard`(4열 고정 그리드, 열 순서 년·월·일·시, 한글 간지 + `AppTypo.hanja`, **일주 강조 variant**, 시간 모름 `—`·한자 생략; 괘선/도장 프레임은 정적 CustomPainter) · `TextAction('수정')`(보이는 텍스트 + 최소 44px 히트영역, 아이콘 단독 금지) · `PillarEditSheet`(4필드, 오류 문구 F32, `K04 확정 저장`) · `DayMasterCard`(F33) · `ElementBars`(목화토금수 순서, 개수 숫자, 0개 회색, `AppElement` 색, 범위 라벨 8/6글자) · `DaeunStrip`(가로 스크롤 칩, `· 현재` 강조, 원문 대운표 라인) · `ExpandableSection`(F36, 회전 화살표 기존 `AnimatedRotation` :2612) · **`Callout(warn)` 고정형 K08 박스**(접기·툴팁화 불가 API: `collapsible` 파라미터 자체를 두지 않음).
- **재사용**: `PillarBoard`는 P09 공유 이미지/채팅 컨텍스트 요약에도 재사용 가능. `ExpandableSection`=P01 FAQ.
- **공수**: L (도메인 시각화 + E3 검수 왕복 + 수정 다이얼로그 검증 상태).
- **리스크**: 한자 글리프 서브셋 누락(번들 폰트 화이트리스트로 방어), 오행 레이더/도넛 등 형태 변경 시 "개수 숫자·비율 분모(totalChars)" 유지 필요(E3 G2). F37 info 박스가 시각적으로 약해지면 N0 BLOCKER. 대운 칩 가로 스크롤은 ScrollBehavior 의존.
- 매핑 F-ID: F29, F30, F31, F32, F33, F34, F35, F36, F37

### P05 · STEP3 고민·카테고리 선택 (`input/step_question.dart`)
- **컴포넌트**: `SectionHeader` · `FateTextField(multiline, 5줄)` · `SuggestionChip`(Wrap, 탭 시 입력창 채움) · `StickyActionBar`(`이전`/`리포트 받기`).
- **재사용**: P01 `TopicChip` 스타일 공유(조작 가능 variant), P09 `QuickAskChips`와 동일 칩 베이스.
- **공수**: S.
- **리스크**: 추천 질문 원문(연도 2026·2027 포함) 개수 카테고리별 3/3/2/2 유지. 빈 값 허용(F38) — 필수 입력처럼 보이는 디자인 금지.
- 매핑 F-ID: F38, F39, F09(STEP3 버튼)

### P06 · 로딩 · 에러 (`result/loading_error.dart`)
- **컴포넌트**: `LoadingStage`(단일 `AnimationController` + 정적 `CustomPainter`: 12지 링 회전 또는 천간 순환 — 화면 유일 애니메이션이므로 예산 내, `RepaintBoundary` 격리, 진행 문구 2줄 F40 유지) · `ErrorState`(제목 `잠시만요`, 유형별 메시지, `FateButton('다시 시도')`).
- **재사용**: `LoadingDots`는 P09 채팅 로딩(F61)과 공유.
- **공수**: S.
- **리스크**: 애니메이션 컨트롤러 dispose 누락 시 결과 화면에서도 래스터 점유; `reduce motion` 시 정지 프레임. 에러 유형 분기(ai_service.dart:19-25)는 표시만 교체.
- 매핑 F-ID: F40, F41

### P07 · STEP4 일반 리포트 Track A (`result/report_general.dart`)
- **컴포넌트**: `CaptureFrame`(RepaintBoundary + 스킨 배경 고정, F58) · `FateTopBar`(공유 아이콘, 로딩/에러 중 숨김 F42) · `QuestionBanner`(Q./A. 슬롯 F43) · `KeyResultHero`(resultTitle 대형·keyPoint 강조·summary 조건부) · `BriefingView`(순수 파서 `parseBriefing` + 블록 렌더러: lead/heading/paragraph/quantBox) · `HighlightText`(`**` 형광펜, 짝 없는 `**` 제거 F46) · `FactorListCard(variant: good|risk)` · `NumberedActionCard` · `AuditBadge(ok|partial|hold)` · `NoticeBlock`.
- **재사용**: `BriefingView`/`HighlightText`/`FactorListCard`/`NumberedActionCard`/`AuditBadge`는 P08과 100% 공유(variant만 다름). `HighlightText`는 P09 AI 말풍선도 사용.
- **공수**: M (컴포넌트 공유로 P08과 합산 시 효율).
- **리스크**: 리포트를 Sliver/캐러셀로 쪼개면 캡처 붕괴(부채 D) → **단일 Column 유지**가 E4 기본 조건. 등장 애니메이션(stagger) 적용 시 캡처는 최종 상태 강제. `_stripBoldMarkers`는 harness 검사 대상이라 result_screen 라이브러리 안에 유지.
- 매핑 F-ID: F42, F43, F44, F45, F46, F47, F48, F49, F50, F62(표시 경로: 정제 결과만 렌더)

### P08 · STEP4 궁합 신호등 리포트 Track B, K07-R3 (`result/report_compat.dart`)
- **컴포넌트**: `ScoreGauge`(현행 `CircularProgressIndicator` result:1040 → `CustomPainter` 호: 두께·끝모양·눈금 자유, 중앙 숫자 `AppTypo.numeric`, `/ 100 (K07-R3)` 라벨) · `SignalLight`(3램프 페인터, 활성 램프 = `AppSignal`, GRAY = 전 램프 소등 + 보류 아이콘) · `SignalLabel`(원문 라벨 F52 그대로) · `Callout(warn)` 경계 이동 안내(F53) · `ScoreTable`(행: 항목명 · `점수 / 만점` · `ScoreBar` · **`FormulaText` 상시 노출, 최소 12px**) · `HoldCard` + **`HoldFlowLayout`(별도 조립 순서, F56)** · `CompatNotice`(F57).
- **재사용**: P07 공용 카드 전부. `ScoreBar`는 비율→색 매핑을 `AppSignal.barGood/barMid` 상수로만 결정.
- **공수**: M~L (게이지·신호등 페인터 M, 보류 흐름 분기 + E3 검수).
- **리스크**: G2 — 시주 보정 행 `+n (-5~+5)` 표기와 비율 `(v+5)/10`(result:1138-1141), 색 임계 0.7/0.45(:1178-1180) **1:1 유지**. 중앙 0 기준 발산형 막대로 바꾸려면 E3 승인 필요(표시 의미 변화). 점수 카운트업 애니메이션 시 최종값 정확·캡처는 최종 프레임. 보류 시 게이지·채점표가 **위젯 트리에서 아예 빠지는지** 테스트(0점 오표시 방지).
- 매핑 F-ID: F43(A. 직답), F45, F46, F47, F48, F49, F51, F52, F53, F54, F55, F56, F57

### P09 · STEP5 꼬리질문 채팅 · 공유 이미지 (`result/follow_up.dart`, `capture/*`)
- **컴포넌트**: `ShareAction`(상단 아이콘 + 본문 버튼 `결과 이미지로 저장 (공유용)`) · `CaptureService`(적응형 pixelRatio, 폰트/애니메이션 대기, Blob 저장 + 모바일 Web Share API, 실패 시 기존 스낵바 문구) · `QuickAskChips`(4개, 탭 즉시 전송) · `ChatBubble(user|ai)`(AI는 `HighlightText` + `#` 헤더 제거, 턴별 `AuditTag`) · `ChatComposer`(엔터 전송, 빈 값·중복 차단, 로딩 중 비활성) · `TypingIndicator`(F61 로딩 문구 동반).
- **재사용**: `HighlightText`(P07), `AuditBadge` 축약형, `LoadingDots`(P06).
- **공수**: M (채팅 S + 캡처 서비스 개선 M).
- **리스크**: 캡처 범위는 리포트 카드만(꼬리질문 제외) — `CaptureFrame` 위치 고정. data URL → Blob 교체는 `capture_helper_web.dart`만 수정(앱 로직 불변). 별도 "요약 공유 카드(1080×1350)"를 추가하는 안이 나오면 **추가 기능**일 뿐 F58 전체 리포트 저장을 대체하면 안 됨(N0). 모바일 웹 키보드가 입력창을 가리는 문제 → `Scaffold.resizeToAvoidBottomInset` + 스크롤 to bottom.
- 매핑 F-ID: F58, F59, F60, F61

---

## 마이그레이션 순서 (각 단계 단독 배포 가능, 기능 회귀 0 원칙)

| Phase | 내용 | 시각 변화 | 공수 | 배포 조건(Exit) |
|---|---|---|---|---|
| **0. 안전망** | F-ID 스모크/행동 테스트(`test/ui/`), `harness_verify.js` 디렉터리 읽기 헬퍼로 교체(분할 대비), 캡처 수동 체크리스트(iOS Safari·Android Chrome·데스크톱) | 없음 | M | `flutter test` + harness 그린 |
| **1. 토큰 v3 + 폰트 번들** | `lib/design/tokens/*` + `FateTokens` ThemeExtension(값 = 현행 v2), `AppColors/AppTheme` 셈 별칭화, result_screen `GoogleFonts.*` 30곳 → `AppTypo`, 오행 5색 → `AppElement`, 신호/막대 임계 → `AppSignal`, 서브셋 폰트 에셋 + `allowRuntimeFetching=false`, 히어로 `cacheWidth` | 거의 없음(폰트 점프 제거) | M | 골든 diff ≤ 미세, 스모크 그린 |
| **2. 화면 분할** | `part` 기반 `input/`·`result/`·`home/` 분할(이동만), 순수 함수 추출(`input_rules`, `parseBriefing`, signal 매핑) + 단위 테스트 | 없음 | M | diff가 이동뿐임을 리뷰, harness 그린 |
| **3. 컴포넌트 v3 + 갤러리** | `design/components/*` 구현(데이터만 받는 표시 위젯), 디버그 전용 `component_gallery`에서 E1/E3 시각 검수, `FateTokens.v3` 값 확정, `CaptureService`(적응형 비율·Blob·Share) | 갤러리에서만 | L | 갤러리 리뷰 통과(E1 미감, E3 G2) |
| **4. 페이지 롤아웃** | 위험 낮은 순으로 페이지별 PR: **P06 → P05 → P01 → P07 → P09 → P08 → P03 → P02 → P04**. 각 PR에서 해당 페이지 `@Deprecated` 별칭 사용 0으로 | 페이지 단위 | L(합계) | 페이지별 스모크·골든·캡처 체크 그린, N0 F-ID 대조 |
| **5. 모션·성능 마감** | `FateRoute` 전환, 1회성 등장 애니메이션, reduce-motion, 성능 예산 측정(DevTools/Chrome Performance), 셈 별칭 삭제 | 마감 | M | 예산 수치 충족(G3), 별칭 0 |

- 롤백 단위: Phase 1~2는 픽셀 회귀가 없어 언제든 배포/중단 가능. Phase 4는 페이지 PR 단위 revert.
- 순서 근거: 상호작용·도메인 위험이 큰 P02/P03/P04(F26·F28·F37·F31 고위험 Top8 다수)는 컴포넌트가 실전 검증된 뒤 마지막에.
- E4 거부권 사전 고지(대안 포함): ① 스크롤 콘텐츠 내 BackdropFilter → 대안: 반투명 면+사전 블러 이미지 1장, ② 리포트 캐러셀/탭/Sliver 분할 → 대안: 단일 Column + 섹션 앵커 내비 또는 오프스크린 캡처 레이아웃(M), ③ 휠 피커 커스텀 재구현 → 대안: `WheelColumn` 래퍼로 형태만 변경, ④ URL 라우터 전환 → 대안: Navigator 유지 + `FateRoute` 전환 효과.
