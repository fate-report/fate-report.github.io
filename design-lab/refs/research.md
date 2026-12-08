# 유명 앱 조사 → 장면별 결정표 (2026-12-06)

> 사용자가 장면마다 하나씩 고른다. "추천"은 내 의견일 뿐 확정이 아니다.
> 다른 앱 화면 사진은 공개 저장소라 넣지 않는다. 링크와 설명만.

## 조사 방법과 한계 (솔직하게)

- 웹 검색으로 디자인 비평 글, 공식 블로그·뉴스룸, 앱스토어 설명, 논문을 봤다.
- **앱을 직접 깔아서 써 본 것은 없다.** 화면 순서·움직임 시간 같은 세부는 글로만 확인했다.
- 찾았지만 근거가 약한 것: The Pattern(화면 순서 글 없음), 포켓몬 슬립(결과 공개 연구 없음), 점신(명식 화면 리뷰 없음).
- 이번에 못 본 것: 29CM, 카카오뱅크, Apple Wallet 카드 추가. 필요하면 다음에 따로 본다.

## 조사에서 나온 핵심 7가지

| # | 배운 것 | 근거 (출처 종류) |
|---|---|---|
| 1 | 한 화면엔 메시지 하나. 3초 안에 답할 수 있게 | 토스 디자인 원칙 (블로그 정리) |
| 2 | 운세 앱이 고급스러워 보이는 이유는 "일기장처럼 글 중심 + 여백 + 하루 한 번" | Co–Star 비평 여러 개 |
| 3 | 단, 너무 덜어내면 길을 잃는다 (뒤로가기·다음 할 일이 안 보임) | Co–Star 비평 (Pratt) |
| 4 | 입력을 "내 차트가 만들어지는 과정"으로 바꾸면 귀찮음이 기대가 된다. 가입을 먼저 받으면 사람이 떠난다 | CHANI 화면 분석 |
| 5 | 캐릭터가 말을 걸며 이끌면 정이 붙는다. 한 번에 하나씩 묻는 게 덜 지친다 | Finch 화면 분석·비평 |
| 6 | 기다릴 때 "지금 무슨 일을 하는지" 보여주면, 같은 결과도 더 값지게 느낀다 | Buell·Norton 2011 논문 (Management Science) |
| 7 | 큰 순간은 "한 장씩 넘기는 이야기" + 바로 공유되는 세로 카드 | Spotify Wrapped 뉴스룸·디자인 기사 |

캐릭터 움직임 기술: 듀오링고는 Rive로 표정·입 모양을 상태별로 나눠 움직인다 (공식 블로그). 헤드스페이스는 Lottie로 아주 작은 파일의 움직임을 쓴다 (공식 사례).

## 장면별 결정표

### F1 첫 화면

| 후보 | 모습 | 따온 곳 | 좋은 점 | 아쉬운 점 |
|---|---|---|---|---|
| **A 한 줄 + 칩 넷 (추천)** | 큰 토끼와 달, "오늘 마음에 걸린 거 있어요?", 질문 칩 4개 | 토스 한 화면 한 메시지, Co–Star 여백 | 3초 안에 뭘 할지 안다 | 평범해 보일 위험 → 토끼 반응으로 살린다 |
| B 토끼가 말 걸기 | 말풍선으로 토끼가 먼저 인사하고 대답을 고른다 | Finch 대화형 시작 | 정이 빨리 붙는다 | 처음부터 대화가 길면 귀찮다 |
| C 오늘의 한 줄 먼저 | 첫 화면에 "오늘의 한 줄" | Co–Star 하루 요약, 포스텔러 투데이 | 다시 오게 만든다 | 생일을 모르는 첫 방문엔 못 쓴다 → 두 번째 방문부터 |

### F2 생년월일 입력

| 후보 | 모습 | 따온 곳 | 좋은 점 | 아쉬운 점 |
|---|---|---|---|---|
| A 한 화면 한 질문 | 생일 → 시간 → 곳 → 성별, 화면마다 버튼 하나 | CHANI, Finch | 덜 지친다 | 화면 수가 많아 보인다 |
| **B A + 기둥이 하나씩 채워짐 (추천)** | 답할 때마다 화면 위 빈 기둥 자리에 글자가 하나씩 들어간다 | CHANI "내 차트가 만들어지는 과정" | 입력이 곧 F3 예고편. "진짜 계산하네" | 만들기가 조금 더 어렵다 |
| C 한 화면에 다 | 전통 만세력 앱처럼 입력칸 한 번에 | 천을귀인 등 만세력 앱 | 아는 사람은 빠르다 | 처음 온 사람에겐 시험지 같다 |

공통: 가입·로그인을 먼저 받지 않는다 (CHANI 비판에서 배움).

### F3 내 사주 확인 (명식)

| 후보 | 모습 | 따온 곳 | 좋은 점 | 아쉬운 점 |
|---|---|---|---|---|
| **A 세 층 (추천, 설계도와 같음)** | 여덟 글자 / 한 줄 풀이 / "자세히"를 눌러야 십성·대운 | 포스텔러 "정보를 층위별로" | 초보도 고수도 만족 | 고수는 한 번 더 눌러야 한다 |
| B 오행 그림 중심 | 여덟 글자 아래 오행 그래프를 크게 | 포스텔러 그래프 | 한눈에 예쁘다 | 정확성 느낌은 약하다 |
| C 전부 표로 | 십성·12운성·신살까지 한 화면, 켜고 끄기 | 천을귀인 화면 설정 | 정확해 보인다 | 처음 온 사람은 도망간다 |

### F4 고민 입력

| 후보 | 모습 | 따온 곳 | 좋은 점 | 아쉬운 점 |
|---|---|---|---|---|
| **A 대화창 (추천)** | 토끼 말풍선 아래 내가 적는 칸. F7 꼬리질문과 같은 모양 | Co–Star 질문 기능, Finch 대화 | F4와 F7이 한 흐름이 된다 | 채팅 앱처럼 흔해 보일 수 있다 |
| B 예시 칩 + 한 줄 칸 | 예시 문장 칩을 누르면 채워진다 | 토스 "3초 안에" | 빠르고 부담 없다 | 결과 뒤 꼬리질문과 모양이 달라진다 |

### F5 기다림

| 후보 | 모습 | 따온 곳 | 좋은 점 | 아쉬운 점 |
|---|---|---|---|---|
| **A 실제 단계 문구 + 절구 (추천)** | "기둥 세우는 중 → 오행 세는 중 → 올해 흐름 보는 중" + 토끼 절구 | Buell·Norton 논문, Co–Star "NASA 데이터 가져오는 중" | 연구로 효과가 확인된 방식. "나를 위해 하는구나" | 문구가 실제 하는 일이어야 한다 (가짜로 늘리면 안 됨) |
| B 짧은 로딩 + 체크 | 빙글 도는 표시 후 체크 | 토스 송금 | 깔끔하고 빠르다 | 정성 느낌이 약하다 |

### F6 결과 (가장 큰 순간)

| 후보 | 모습 | 따온 곳 | 좋은 점 | 아쉬운 점 |
|---|---|---|---|---|
| **A 세 장 넘기기 → 한 페이지 (추천)** | 1장: 한 줄 답만 크게 떠오름 / 2장: 근거 한 줄 / 3장: 풀이. 다 보면 한 페이지로 펼쳐지고 아래에 꼬리질문 | Spotify Wrapped "이야기" | "와" 순간을 만들기 가장 좋다. 장마다 공유 가능 | 빨리 보고 싶은 사람에겐 느리다 → "건너뛰기" 필요 |
| B 한 페이지, 위에서 아래로 | 한 줄 답이 떠오르고 아래로 근거·풀이 | Co–Star 일기장 느낌, The Pattern 차분함 | 차분하고 고급스럽다 | 큰 순간이 덜 크다 |
| C 완료 연출 후 한 줄 | 도장·체크처럼 "완성!" 뒤 한 줄 | 토스 송금 완료 | 짧고 시원하다 | 운세보다 송금 같다 |

### F7 꼬리질문

| 후보 | 모습 | 따온 곳 | 좋은 점 | 아쉬운 점 |
|---|---|---|---|---|
| **A 추천 질문 칩 3개 + 직접 쓰기 (추천)** | 결과 아래 "이건 어때요?" 칩, 그 아래 입력칸 | Finch 고르기 + 대화 | 뭘 물을지 몰라도 이어진다 | 칩 문구를 잘 만들어야 한다 |
| B 직접 쓰기만 | 입력칸 하나 | 일반 채팅 | 단순하다 | 대부분 그냥 나간다 |

### F8 공유 카드

| 후보 | 모습 | 따온 곳 | 좋은 점 | 아쉬운 점 |
|---|---|---|---|---|
| **A 세로 9:16 카드 (추천)** | 1080×1920, 글자는 가운데 안전 영역 안에. 한 줄 답(명조) + 토끼 도장 | Spotify Wrapped 공유 카드, 인스타 스토리 규격 | 스토리에 바로 올린다 | 카톡 미리보기에선 작게 잘린다 |
| B 정사각 1:1 카드 | 1080×1080 | 카톡·피드용 | 어디든 무난 | 스토리에선 위아래가 빈다 |

공통: 카드에 생년월일·이름은 넣지 않는다 (사생활).

## 공통 결정 하나: 토끼를 무엇으로 움직일까

| 후보 | 따온 곳 | 좋은 점 | 아쉬운 점 |
|---|---|---|---|
| **A Rive (추천)** | 듀오링고 | 상태(기다림·끄덕·귀 쫑긋)를 한 파일로, Flutter 지원 | 토끼를 Rive용으로 새로 그려야 한다 |
| B Lottie | 헤드스페이스 | 파일이 아주 작다 | 상황 따라 반응하기는 Rive보다 불편 |
| C 그림 몇 장 바꿔 끼우기 | — | 지금 바로 가능 | 뚝뚝 끊겨 싸 보일 위험 |

## 출처

- 토스: [토스피드 — 모션으로 금융을 쉽게](https://toss.im/tossfeed/article/why-motion-in-finance), [토스 디자이너들의 프로덕트 원칙](https://brunch.co.kr/@figmaster/8), [토스 인터랙션 디자이너](https://tosspublic.notion.site/75f32c870eee434b8768215efe9c976b)
- Co–Star: [Pratt 비평 2024](https://ixd.prattsi.org/2024/09/design-critique-co-star-ios-app/), [Pratt 비평 2022](https://ixd.prattsi.org/2022/02/design-critique-co-star-iphone-app/), [디자인 분석 (Medium)](https://medium.com/demagsign/how-the-design-of-the-astrology-app-co-star-is-conquering-the-masses-d6b6d235c806), [UX 사례 연구](https://medium.com/@anicole.ramirez/when-being-pretty-is-not-enough-ux-case-study-app-co-star-df922a63225f)
- CHANI: [화면 분석](https://screensdesign.com/showcase/chani-your-astrology-guide)
- The Pattern: [Bustle 리뷰](https://www.bustle.com/life/pattern-app-review-features-price), [화면 기록](https://screensdesign.com/apps/the-pattern/)
- 포스텔러: [사주앱 3개 비교](https://brunch.co.kr/@4e2b4f97d7214af/39), [위클리 UX 챌린지](https://weeklyuxuichallenge.oopy.io/a5da2989-53d3-41fc-89bd-ad7523bb3588), [포스텔러 만세력 앱스토어](https://apps.apple.com/kr/app/%ED%8F%AC%EC%8A%A4%ED%85%94%EB%9F%AC-%EB%A7%8C%EC%84%B8%EB%A0%A5-%EC%82%AC%EC%A3%BC%ED%92%80%EC%9D%B4-%EC%98%A4%ED%96%89-%EC%A0%88%EA%B8%B0-%EA%B7%80%EC%9D%B8/id6480584804)
- 천을귀인: [앱스토어](https://apps.apple.com/kr/app/id1506536946)
- Finch: [온보딩 분석](https://screensdesign.com/articles/finch-app-onboarding-design/), [Pratt 비평 2026](https://ixd.prattsi.org/2026/02/design-critique-finch-self-care-pet-ios-app/)
- 듀오링고: [공식 블로그 — 입 모양](https://blog.duolingo.com/world-character-visemes), [Rive 블로그](https://rive.app/blog/creative-technologists-duolingo-s-solution-to-the-designer-to-developer-handoff)
- 헤드스페이스: [Figma 사례](https://www.figma.com/customers/building-a-design-system-that-breathes-with-headspace/), [Lottie 사례](https://lottiefiles.com/case-studies/headspace)
- Spotify Wrapped: [Fast Company 2026](https://fastcompany.com/91650768/spotify-wrapped-2026-inside-the-design), [Spotify 뉴스룸 2025](https://newsroom.spotify.com/?p=37865)
- 기다림 연구: [Buell & Norton 2011, The Labor Illusion](https://pubsonline.informs.org/doi/fpi/10.1287/mnsc.1110.1376)
- 공유 카드 규격: [Shopify — 스토리 크기](https://www.shopify.com/blog/instagram-story-size)
- 포켓몬 슬립: [공식 소개](https://www.pokemon.com/uk/app/pokemon-sleep) (결과 공개 연출 연구는 못 찾음)
