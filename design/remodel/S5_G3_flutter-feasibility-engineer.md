# S5 · G3 구현 가능성 게이트 — E4 Flutter 구현 엔지니어

- 대상: `S4_decision_record.md` D1~D18 + §6 보정(D19·F09 라벨·F69 정본), 페이지 P01~P09(시작·고민 포함)
- 기준 스택: Flutter 3.35.4 Web(CanvasKit, `build_web.yml`), Navigator 1.0(`MaterialApp(home:)` + `MaterialPageRoute`), provider 6.1.5, 신규 대형 패키지 없음. 현행 `google_fonts`는 D6에 따라 **제거 가능**(전량 에셋 번들).
- 판정 기준 (graph.json G3): ① Flutter Web(CanvasKit)으로 구현 가능할 것 ② RepaintBoundary 캡처와 호환될 것(D14) ③ 성능·폰트 예산 안일 것(D6, S4 §2 모션) ④ 단계 계획(D18)과 harness 갱신이 정합할 것
- 공수: S ≤ 1, M 2~4, L ≥ 5 인·일. 모든 경로는 `lib/manseryeok/**`, `lib/compat/**`, `lib/models/**`, `lib/services/{ai_service,prompt_builder}.dart` 수정 0을 전제로 한다(표시 계층만 변경).

---

## 1. 결정별 검증 (D1~D19)

| 결정 | 구현 경로 | 공수 | 리스크 (완화) |
|---|---|---|---|
| **D1** 명판 컨셉 전면 교체 | `FateTokens` v3 ThemeExtension 단일 스킨 + 격자 원시(`RuledGrid`/`LedgerTable`/`RuledGroup`) + 도메인 전용 위젯. editorial 임시값은 Phase 4 시작 PR에서 삭제 | L (Phase 3~4에 분산) | 범위가 넓어 회귀 위험이 있다. Phase 0 F-ID 스모크 테스트와 페이지 단위 PR로 완화 |
| **D2** 대좌 시주 40% 흐림 + `K07-R3 미반영`, 미상 쪽 해치 | `MyeongpanBoard.dual`의 시주 열에 **글자색 alpha 0.4**를 적용한다(`Opacity` 위젯 금지, saveLayer 회피). 미상 쪽은 `HatchPainter`. 반영 여부는 UI `CompatResult`에 `hourIncluded` 필드가 없으므로 **`detailedScores.containsKey('시주 보정')`**에서 파생한다(compat_engine.dart:430·447과 같은 조건, 모델 수정 0) | S | 파생 조건이 엔진과 어긋날 위험. 위젯 테스트로 "시주 보정 키 없음 ⇒ 흐림 + 라벨"을 고정 |
| **D3** 두 사람 명판·K08·K04 버튼 항상 노출, 해설만 탭 | `_PillarConfirmCard` 2개를 세로로 항상 렌더하고, `DayMasterTile`/`ElementBars`/`DaeunRibbon`만 `int _personTab`으로 전환. 프로필 변경은 기존 `onChanged` → 부모 setState(F28 훅 input_screen.dart:59-63 불변) | S | 없음 |
| **D4** `시작·고민`(번호 없음) → STEP 1~3 | `enum InputStage { start, birth, confirm }`(Phase 2) + `PillarStepper`는 `birth`/`confirm`에서만 `n / 3`을 표시하고 `start`는 무번호. F05·F06 Q4 문구 갱신은 Phase 2.5에서, 스모크 테스트 갱신 허용 목록으로 처리 | S | 레일 라벨과 단계 enum 불일치. enum→라벨 매핑 단일 함수 + 테스트로 완화 |
| **D5** URL·해시 없음, PopScope, 새로고침 = 홈, 복원 안내 1줄 | `PopScope(canPop: _stage == InputStage.start, onPopInvokedWithResult: …_back())`. Navigator 1.0 + Flutter Web SingleEntry 히스토리에서 브라우저·Android 뒤로가기가 단계 뒤로가기가 된다. 새로고침 시 `home: HomeScreen()` 그대로. `InputDraft.restoreInto`(input_screen.dart:53-57)가 true를 반환하면 S4 §6 정본 F69 문구 `이전에 입력하던 정보를 불러왔어요. 직접 수정(K04)한 명식과 고민 문구는 저장되지 않으니 다시 확인해 주세요.` 1줄 표시(copy.dart 단일 출처). E4 v2의 해시 동기화와 `fate_report_ui_v1`(k04 플래그)은 **철회**한다 | S | iOS Safari 스와이프 뒤로가기에서 PopScope 동작은 실기기로 확인해야 한다(S5 QA 항목). 실패해도 현행과 같은 홈 복귀이므로 기능 손실은 없다 |
| **D6** 4패밀리 6파일 번들 ≤ 1.5MB | `pubspec.yaml` `fonts:` 6개 등록, `google_fonts` 의존성 제거. 서브셋은 `scripts/build_font_subsets.*`(fonttools `pyftsubset`, 개발 머신 전용)로 생성해 `assets/fonts/`에 커밋. 한자 화이트리스트는 `lib/**` + 고정 목록(천간 10·지지 12·五行·年月日時·命確定檢保留·六十甲子)에서 추출. Hahmlet은 S4 §2에 따라 **700 정적 1파일**이면 충분하다(리드는 Plex Sans KR 600, D9). 그래서 가변 폰트 의존 위험도 사라진다. `index.html`에서 Plex Sans KR 400과 Hahmlet 700을 preload | M | ① **OFL Reserved Font Name**: IBM Plex·Nanum 계열은 서브셋(수정본) 배포 시 패밀리명 변경이 요구될 수 있다. 서브셋 스크립트에서 name 테이블을 `FR Sans`/`FR Hanja` 등으로 변경해 해소. ② KS X 1001 밖의 희귀 한글이 AI 응답에 오면 CanvasKit 네트워크 폴백으로 처리된다(캡처 전 `endOfFrame`×2 + 300ms 대기). ③ CI 게이트에서 1.5MB를 넘으면 D6 단서대로 Mono를 제거 |
| **D7** 한글 수식·footer·대운표 = Plex Sans KR tabular, Mono = ASCII 수치 | `AppTypo.formula` = PlexSansKR + `FontFeature.tabularFigures()`. `AppTypo.mono`는 `fontFamilyFallback: ['FR Sans']` 안전망과 함께 ASCII 전용 문자열(K-코드, `HH:mm`, `n / 35`, `/ 100 (K07-R3)`, 점수)에만 적용 | S | 혼용 실수. `FormulaText`가 내부에서 스타일을 고정해 호출부 선택권을 없앤다 |
| **D8** 날짜 드롭다운 유지, 시간만 기존 3단 휠 | `DropdownButtonFormField` ×3을 그대로 두고 v3 `dropdownMenuTheme`/`canvasColor`/`inputDecorationTheme`로 괘선 스킨을 입힌다. `ValueKey('day_…_$maxDay')`·클램핑(input_screen.dart:664, 745) 불변. 휠은 `ListWheelScrollView` 유지(harness 문자열 유지) | S | 다크 팝업 메뉴 색 누락. 갤러리 다크 골든에 드롭다운 펼침 상태 포함 |
| **D9** 다크 유지, 본문 `#E2DCCD` 17/1.85 | 토큰 값. `paper` 스왑 대안은 `FateTokens.paper` 1벌 추가로 S 공수(ThemeExtension 교체) | S | 없음(재상정 시에도 S) |
| **D10** 중립 100틱 링 + 50·80 임계, 기본점 눈금은 채점표로 | `TickRing100` CustomPainter: 정적 눈금 레이어(RepaintBoundary 1회 래스터) + 점수 호 레이어. 눈금 1.25px, 장눈금(5단위) 2px, 50·80은 3px + 라벨. 채점표 `WeightedScoreRow`에 기본점 눈금(25/11/12/10) | S | 카운트업 중 캡처 위험. 캡처 트리는 `animate:false`(D14 경로)로 차단 |
| **D11** 색상각 분리 + 형태 단서, K08 = 월백 반전 띠, 金 이중 테두리 | `AppElement`/`AppSignal` 상수. 오행 = 사각 `PillarCell`, 신호 = 원형 램프만 허용(타입 분리: `ElementSwatch`와 `SignalLamp` 위젯 외에는 색 상수 비공개). 金 이중 테두리는 `Border` 2겹(내부 1px + 2px 간격) | S | G2 최종 확인은 E3 몫이다. 구현 제약은 없다 |
| **D12** 0개 = 점선 외곽선 + `0`, 제외 = 45° 해치 | 점선은 Flutter 기본 `Border`에 없으므로 `DashedRectPainter`(PathMetric 분절)로, 해치는 `HatchPainter`(간격 8px, 1.25px)로 그린다. 둘 다 정적·캐시 | S | 없음 |
| **D13** 상세 명리 레이어 → 리포트 `근거` 접힘의 원장 표 | 공개 API만 호출한다: `calculateTenGod`(ganzhi.dart:103), `calculateTwelveStage`(:124), `branchHiddenStems`(:43 const), `SajuCalculator.activeSeunYear/seunPillarOfYear`(saju_calculator.dart:99-101). `LedgerTable` + `ExpandableSection`(기본 접힘, 캡처 밖). 시주 미상이면 열 `(미상/제외)` | M | 계산을 UI에서 재구현할 유혹이 있다. 반드시 위 함수 호출만 하도록 리뷰 체크리스트에 넣는다 |
| **D14** 캡처 폭 440·pr 2.5(하한 1.75→1.5/1.25)·≤16MP·긴 변 ≤16,384·슬라이스 스티칭·Blob·`명식 포함` OFF·취소 시 성공 스낵바 금지 | **오프스크린 전용 캡처 트리**: 저장 버튼을 누르면 `Stack`에서 화면 콘텐츠 **아래층**(불투명 Scaffold 뒤라 사용자에게 안 보임)에 `CaptureFrame(width: 440, tokens: capture, animate: false, includeMyeongpan: toggle)`을 마운트한다. `OverflowBox(maxHeight: ∞)`로 전체 높이를 레이아웃하고 `endOfFrame`×2 대기 후 캡처, 끝나면 언마운트한다. 화면 폭(데스크톱 640)·캡처 토큰·토글이 화면 렌더와 독립이 되고 화면이 깜빡이지 않는다. 래스터는 `SlicedCaptureBoundary extends RenderRepaintBoundary`가 `(layer as OffsetLayer).toImage(sliceRect, pixelRatio:)`를 ≤ 4,096 물리px 슬라이스로 호출한다. `capture_helper_web.dart`가 슬라이스 PNG → `createImageBitmap` → Canvas2D 스티칭 → `toBlob('image/png')` → `URL.createObjectURL` 다운로드(`fate_report_{epoch}.png`)를 수행한다. 공유는 `navigator.canShare({files})` 기기만, `AbortError`는 무반응, 그 외 오류는 다운로드 폴백 | M~L (5) | ① 오프스크린 트리는 데이터와 위젯이 화면과 같으므로 **F58 범위(리포트 본문, 꼬리질문 제외)를 같은 조립 함수 `buildReportBody(scope)` 하나로** 만들어 두 트리의 불일치를 막는다. ② iOS Safari Canvas2D 면적 16.7MP → 16.0MP 상한으로 여유를 둔다. ③ 극단 길이에서 1.25로도 실패하면 실패 스낵바(거짓 성공 0). ④ `layer`는 `@protected`이지만 서브클래스 접근은 허용된다(analyzer 경고 없음) |
| **D15** 도크 + 비모달 시트(FollowUpController), F59 본문 유지 | `FollowUpController extends ChangeNotifier`(`_askFollowUp` 본문 이동만, 컨텍스트 전달 result_screen.dart:137-148 불변). 모바일은 Scaffold body `Stack` 안 `DraggableScrollableSheet(snap: true, snapSizes:[0.6,0.95])`이고, 드래그는 핸들 영역에만 둔다. `QuestionDock`(56 + SafeArea)은 bottomNavigationBar 자리. 데스크톱(≥1024)은 같은 `FollowUpPanel`을 우측 360 컬럼에. 리포트 끝 F59 헤더·안내·칩 4개는 본문 유지(캡처 밖). 시트 전용 `ScrollController`로 새 턴 자동 스크롤 | M | iOS Safari 키보드 + 시트 레이아웃(viewInsets) 불안정. `MediaQuery.viewInsetsOf` 패딩 + 실기기 QA. 실패 시 폴백은 시트 대신 본문 F59 섹션으로 `ensureVisible`(이미 본문에 있으므로 기능 손실 없음) |
| **D16** `이전` + `맞아요, 리포트 받기` + MEDIUM 상한 고지 | 고지 조건은 공개 getter: `user.birthTimeUnknown \|\| user.hasUnresolvedBoundary`(models.dart:46, 291), 상대도 동일(:127, 294). 문구는 copy.dart | S | 없음 |
| **D17** F63~F69 신규 표시, copy.dart 단일 출처 | `AppCopy`에 상수 추가(기존 값 불변). `HourAdjExcludedRow`, 대좌 라벨, 세운 마커, 근거 원장 표, C항목 비교(공개 getter `SajuResult.sixCharElements` saju_calculator.dart:42 — 양측 명식이 ResultScreen user/partner에 있으므로 접근 가능, 모델 수정 0), 확신도 사유 칩, K04 초기화 안내 | M | C항목 보완 화살표(+3/-3/+2) 규칙을 UI에서 재계산하지 말 것 — 개수만 표시하고 가감 판정은 `itemFormulas` C 원문을 병기(E3 G2 확인) |
| **D18** 7단계(0→1→2→2.5→3→4→5), harness Phase 0 선반영 | E4 S3 v2 §7과 일치한다. **정합성 수정 3건**: (a) S4 §0 표기는 "7단계(Phase 0~5, 2.5 포함)"로 정정 완료 — 확인함. (b) D5에 따라 Phase 2.5에서 해시 동기화·UI 세션 키를 빼고 `복원 안내 1줄`로 대체한다(공수 −0.5). (c) D14 오프스크린 캡처 트리는 Phase 3 컴포넌트 범위에 포함한다(공수 +1). 합계 **약 35~40 인·일**로 S4 추정 범위 안 | — | harness 갱신(§3)이 Phase 0 PR에서 빠지면 Phase 2 분할 PR이 CI 1단계에서 실패한다. Phase 0 완료 조건으로 고정 |
| **D19** (S4 §6) F54 3단 달성 비율: 중립 몸통 `#B5AFA2` + 끝 캡 4px(`rate.hi/mid/lo`) + `● ◐ ○` 글리프 + 범례 | `WeightedScoreRow`: 몸통은 단색 `Container`, 끝 캡은 `Positioned` 4px 사각(정적). 등급은 `AppSignal.barGood/barMid`(0.7/0.45)와 기존 비율식(시주 보정 `(v+5)/10`, result_screen.dart:1138-1145)으로만 결정. 글리프 `● ◐ ○`는 Plex Sans KR 기호 글리프(서브셋에 U+25CF/25D0/25CB 포함 필수). 범례는 copy.dart 문구. F09 라벨(시작 `다음`·STEP 1 `명식 계산하기`·STEP 2 `이전`+`맞아요, 리포트 받기`)은 `InputStage` 버튼 분기로 S | S | `◐`(U+25D0)가 서브셋에서 빠지면 폴백 글꼴로 대체됨 → 서브셋 스크립트 고정 목록에 3글리프 추가, harness 폰트 검사에 포함 |

---

## 2. 페이지별 검증 (P01~P09)

| 페이지 | 구현 경로 (핵심 위젯) | 공수 | 캡처(D14) | 예산 | 리스크 |
|---|---|---|---|---|---|
| **P01 홈** | 58vh 히어로(`clamp(420, 0.58·H, 560)`, home_screen.dart:70 교체) + 사전 처리 그레이 WebP 720w(≤ 80KB, `cacheWidth`) + errorBuilder = `GapjaRing60` 라인아트. `六十甲子` 4칸 1회 순환은 단일 `AnimationController` 시퀀스로, 히어로 이탈 시 stop. 命 `SealLogo`, 2×2 `CategoryTile`(`IntrinsicHeight` 행), `LedgerTable` 신뢰 5항, 정적 LIVE 점, `ExpandableSection` FAQ, `BottomDock`(ScrollController 오프셋 > 히어로 높이에서 표시) | M | 해당 없음 | 상시 애니메이션 0(시퀀스 종료 후), 이미지 ≤ 80KB | 360dp에서 타일 텍스트 길이 → 고정 높이 금지로 해소 |
| **시작·고민 (구 P05)** | `SegmentCells`(카테고리 4택 → `_category` 상태 + `AppState.selectCategory`), 연애 상대 포함 `SegmentCells`, 관계 상태 `ChipGrid`, `ManuscriptField`(5줄, 줄 괘선 CustomPainter), `SuggestRow`(원문 칩) → `다음` | S~M | 해당 없음 | 정적 | 카테고리 전환 규칙(상대 유지·숨김, love 진입 시 F23 기본값)은 행동 테스트로 고정 |
| **P02 STEP 1 출생 정보** | `PillarStepper`, `LedgerField`×(이름·날짜·시간·지역), `SegmentCells`(성별·달력 — 달력이 날짜보다 먼저), `SquareCheck`×2, `Callout{required,error,info,note}`, 나/상대 서브탭(`_personTab`), 골격 명판(`MyeongpanBoard.skeleton`, 時 해치), 복원 안내 1줄, 하단 독(`missingFor()` 남은 항목) | L | 해당 없음 | 정적 | F26 해제 콜백(input_screen.dart:431-468, 525-566)은 이동만. 리뷰 diff로 검증 |
| **P03 시트·피커** | `FateSheet`(compact = `showModalBottomSheet(isScrollControlled, enableDrag:false)` / 그 외 `Dialog`). 날짜 = 테마 드롭다운(D8). 시간 = 기존 `ListWheelScrollView` 3단(선택 밴드는 정적 오버레이) + `SijinPreviewBanner` + `SijinDial12` 미니 링(입력 빈 점·보정 찬 점, `describeSijin` 결과만 사용, 정적 링 + 점 레이어). 지역 = `UnderlineSearch` + 권역 칩 + `ListView.builder` | M | 해당 없음 | 휠 변경 시 링 점 레이어만 repaint | 데스크톱 휠 드래그는 main.dart:14-25 ScrollBehavior 의존. 시트 안에서 재정의 금지 |
| **P04 STEP 2 명식 확인** | K08 요약 스트립 + `MyeongpanBoard.full`×2(일주 `日·나` 반전 탭) + `K08AnnotationStrip`(collapsible 없음)×2 + `TextAction('직접 수정 (K04)')` + `SealStamp('K04 確定')`(조건 `manualOverride`) + `ElementBars`(8/6 라벨) + `DaeunRibbon`(가로 스크롤) + 세운 마커(공개 API) + 해설 탭 + MEDIUM 고지 + 하단 버튼(D16) | L | 해당 없음 | 정적 페인터만 | 도장이 F26 해제 후 남는 버그. 위젯 테스트 "입력 변경 ⇒ 도장 소멸" |
| **P06 생성 중·에러** | `GapjaRing60`(정적 래스터 + `RotationTransition` 12s, 재페인트 0) + 4주 월백 점 오버레이 + 잠긴 미니 명판 + F40 문구 + 사각 스켈레톤. 에러: 정지 링 + 유형별 메시지 + `다시 시도` | S | 해당 없음 | 무한 루프 1개(허용 예외), reduce-motion 정지 | 컨트롤러 dispose 누락 시 결과 화면에서도 래스터 점유. dispose 테스트로 방지 |
| **P07 일반 리포트** | `ChapterIndex`(sticky, 리포트 `ListView` 밖, GlobalKey + `Scrollable.ensureVisible`, 스크롤 스파이는 `ScrollNotification` 스로틀) + `buildReportBody`(Q 배너·결론·확신도 칩+사유·전략·강점 ■/리스크 ▲·`BriefingView`·`InspectionSeal`·주의) + 근거 레이어(`ExpandableSection`, 캡처 밖) | M | `buildReportBody(scope: capture)`로 오프스크린 렌더. 근거 레이어·장 인덱스 제외 | 브리핑 장문 텍스트만, 그림자 0 | 화면 트리와 캡처 트리의 조립 불일치 → 단일 조립 함수로 해소 |
| **P08 궁합 리포트** | 계측 구역(`TickRing100` + `TrafficLampHousing` + 라벨 + `ShiftNoticeStrip`) → Q/A → `MyeongpanBoard.dual`(D2) → `WeightedScoreRow`(만점 비례·기본점 눈금·`FormulaText` 상시) + `DivergingHourBar` 또는 `HourAdjExcludedRow` → 결론+실행 → 시너지 ◆/마찰 ▲ → 브리핑 → 검인 → compatNotice. GRAY는 `HoldFlowLayout`(링·채점표 위젯 트리 미포함, 3구 소등, `保留`) | L | 대좌는 `명식 포함` OFF 시 캡처 트리에서 제외(D14). 링은 `animate:false` | 신호등 발광 BoxShadow는 점등 램프 1개만 | 임계 0.7/0.45·`(v+5)/10`(result_screen.dart:1138-1180)은 `AppSignal` 상수로 1:1. harness 신규 검사로 고정 |
| **P09 꼬리질문·공유** | `QuestionDock` + 비모달 시트 / 데스크톱 패널(`FollowUpPanel` 1개), 본문 F59 유지, `ChatBubble`(AI 하이라이트·`#` 제거)·턴별 `檢` 미니 인장, `ChatComposer`(빈값·중복 차단). 저장 버튼 위 `명식 포함` 토글(기본 OFF) + 지원 기기만 `이미지 공유하기` | M | 캡처 범위 밖(F58) | 정적 | iOS 키보드는 D15 완화책과 같다 |

---

## 3. harness_verify.js 갱신 정합성 (Phase 0)

- **필수 변경**: `read('lib/screens/input_screen.dart')`(:35)와 `read('lib/screens/result_screen.dart')`(:37)을 디렉터리 연결 읽기 `readScreen(dir, legacyFile)`로 바꾼다(E4 S3 v2 §8 코드). 레거시 파일이 있으면 그것을 읽으므로 **Phase 0 시점(분할 전)에도 그대로 통과**하고, Phase 2 분할 후에도 통과한다.
- **유지 검사**: `_BirthTimePickerDialog`, `ListWheelScrollView`(D8로 휠 유지 확정 → 문제 없음), `_stripBoldMarkers`(:193). `_PillarConfirmCard`(:163)는 Phase 4에서 `MyeongpanBoard`로 바뀌므로 `inp.includes('_PillarConfirmCard') || ds.includes('class MyeongpanBoard')`로 완화한다. 완화는 Phase 4 해당 PR에서 동시에 한다.
- **신규 검사**(Phase 0에 골격, 대상 파일이 생기는 Phase에 활성화):
  - F54: `barGood = 0.7` / `barMid = 0.45`
  - F37: K08 띠에 `collapsible` 없음
  - F58: `kCaptureMaxPixelRatio = 2.5`, `kCaptureMinPixelRatio = 1.75`, `kCaptureWidth = 440`, 파일명 접두 `fate_report_`
  - D6: `assets/fonts` 합계 ≤ 1,572,864 bytes, `pubspec.yaml`에 `google_fonts` 없음(있으면 `allowRuntimeFetching = false` 필수)
- `build_web.yml` 순서(harness → analyze → test → build)는 그대로 둔다. `harness_verify.js:219` github.io base-href 검사는 D5(URL 라우팅 없음)로 영향이 없다.

---

## 4. 종합

- 구현 불가 항목: **없음.** D1~D19 모두 현 스택(Flutter Web CanvasKit, Navigator 1.0, provider, 신규 대형 패키지 0)으로 구현된다. 추가 의존성은 0개다(`google_fonts`는 오히려 제거).
- 캡처 호환(D14): 오프스크린 전용 캡처 트리 + 슬라이스 스티칭으로 440 고정 폭·pr 2.5 기본·하한 1.75·16MP/16,384px 한도·`명식 포함` 토글·애니메이션 최종값을 모두 만족한다. 화면 레이아웃(데스크톱 2컬럼·도크·시트·장 인덱스)과 독립적이다.
- 예산(D6·모션): 폰트 추정 1.0~1.2MB(게이트 ≤ 1.5MB), 히어로 ≤ 80KB, BackdropFilter 0, 그림자 0(점등 램프 1개 예외), 무한 루프는 P06 고리 1개(재페인트 0 회전)뿐이다.
- 조건부 이행 사항(PASS를 유지하기 위한 구현 조건, S5 QA 체크리스트로 이관):
  1. OFL Reserved Font Name 대응: 서브셋 폰트 패밀리명 변경(D6).
  2. iOS Safari 실기기 확인: PopScope 뒤로가기(D5), 시트 + 키보드(D15), Canvas2D 스티칭 저장(D14).
  3. `buildReportBody` 단일 조립 함수로 화면·캡처 트리 일치(D14·P07·P08).
  4. D18 문서 정합: S4 §0 "7단계" 정정 확인 완료(조건 해소).
  5. D17 C항목 비교는 `sixCharElements`(saju_calculator.dart:42) 개수 표시만, 가감 판정은 엔진 수식 원문 병기(UI 재계산 금지).

G3 판정: PASS
