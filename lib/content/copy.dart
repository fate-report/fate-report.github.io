/// 모든 노출 문구를 한 곳에 모아둠 (일반 이용자 눈높이의 쉬운 한국어 기준).
library;

class AppCopy {
  // ── 홈 문구 ──
  static const appName = 'Fate Report';
  static const homeMainHeadline =
      '좋은 말만 해주는 운세가 아니라,\n만세력 기준으로 지금 고민을 풀어주는 사주 리포트';
  static const homeSubHeadline =
      '생년월일시와 명식(지장간·대운·세운)을 바탕으로 성향, 연애, 궁합, 진로·재물, 앞으로의 흐름을 다정하고 깊이 있게 분석합니다.';
  static const homeCtaLabel = '내 사주 리포트 시작하기';

  // ── 신뢰 포인트 3개 (화면 표시 전용 · 내부 규칙 코드명 노출 없이 쉬운 말로) ──
  static const trustCards = <TrustCard>[
    TrustCard('만세력을 직접 계산해요',
        '절기·출생시간·출생지역까지 반영해 사주 여덟 글자를 코드로 정확히 계산해요.'),
    TrustCard('궁합 점수에 근거가 보여요',
        '100점 만점 점수를 네 가지 항목으로 나누고, 1점 단위 근거를 함께 보여드려요.'),
    TrustCard('검산하고, 억지로 단정하지 않아요',
        'AI 풀이는 네 단계 검산을 거치고, 애매한 경계 시간은 솔직하게 알려드려요.'),
  ];

  // ── 홈 하단 안내 (화면 표시 전용) ──
  static const homeNotice =
      '이 리포트는 만세력과 명리학 해석을 바탕으로 한 참고용이에요. '
      '건강·투자·법률·결혼·이별·합격 같은 중요한 결정을 확정하는 근거로 쓰지 마세요.';

  // ── 공통 주의 문구 ──
  static const commonNotice =
      '이 분석은 만세력과 명리학적 해석을 바탕으로 한 참고용 리포트입니다. '
      '건강, 투자, 법률, 결혼, 이별, 합격, 실패를 확정하는 판단으로 사용해서는 안 됩니다.';

  static const compatNotice =
      '궁합 점수는 관계의 성공과 실패를 확정하는 점수가 아닙니다. '
      '두 사람의 중심축, 소통 방식, 오행 보완성, 장기 안정성을 보는 정량 참고 지표입니다.';

  // ── FAQ ──
  static const faqs = <FaqItem>[
    FaqItem(
      '만세력 정보가 없으면 분석이 안 되나요?',
      '생년월일시를 입력하면 자동 계산되며, 다음 단계에서 알고 계신 만세력 글자(년·월·일·시주)로 직접 수정할 수도 있습니다.',
    ),
    FaqItem(
      '궁합 점수는 어떻게 계산되나요?',
      '정량 채점 기준에 따라 관계 중심축(35점), 생각·표현(20점), 오행 보완(25점), 장기 안정성(20점) 및 시주 보정(±4점)을 코드로 정밀 합산합니다.',
    ),
    FaqItem(
      '출생시간을 모르면 감점되나요?',
      '아닙니다. 한쪽이라도 출생시간을 모르면 감점 없이 시주만 제외하고 3주 6글자 기준으로 공정하게 분석합니다.',
    ),
    FaqItem(
      '리포트를 본 뒤 추가 질문도 할 수 있나요?',
      '네! 결과 화면 하단의 [이어서 물어보기] 창에서 올해·내년 비교, 명리적 상세 근거, 한 줄 요약 등 꼬리 질문을 바로 이어가실 수 있습니다.',
    ),
    FaqItem(
      '이 분석을 투자나 결혼 결정에 그대로 써도 되나요?',
      '아닙니다. 참고용 리포트이며 건강, 투자, 결혼, 합격 등을 확정하는 판단으로 쓰면 안 됩니다.',
    ),
  ];

  // ── 신호등 설명 (분포 보정 기준: 64~100 GREEN / 54~63 YELLOW / 0~53 RED) ──
  static const signalGreenDesc =
      '중심축과 오행 보완성이 탄탄하여 관계 관리 난이도가 낮고 시너지가 좋은 편입니다.';
  static const signalYellowDesc =
      '서로 끌리고 보완되는 면과 조율이 필요한 면이 함께 있어 대화 규칙과 관리가 중요합니다.';
  static const signalRedDesc =
      '생활 리듬이나 감정 표현 방식에서 부딪힘이 생기기 쉬워 세심한 거리 조절과 배려가 필요합니다.';
  static const signalGrayDesc = '핵심 명식 정보가 부족해 신호등을 확정하지 않았습니다 (판정 보류).';

  static const loadingMessage = '명식을 분석하고 있어요...';
  static const rateLimitMessage = '지금 이용자가 많습니다. 잠시 후 다시 시도해주세요.';
}

class TrustCard {
  final String title;
  final String desc;
  const TrustCard(this.title, this.desc);
}

class FaqItem {
  final String q;
  final String a;
  const FaqItem(this.q, this.a);
}

/// 분석 카테고리 (4대 코어 + 꼬리질문 확장)
enum AnalysisCategory { basic, compatibility, love, pattern }

/// [questionTitle]은 홈 카드 전용이며, 의미 단위 줄바꿈(\n)을 포함한다.
class CategoryInfo {
  final AnalysisCategory category;
  final String questionTitle;
  final String plainName;
  final String desc;
  final bool needsPartner;

  const CategoryInfo({
    required this.category,
    required this.questionTitle,
    required this.plainName,
    required this.desc,
    this.needsPartner = false,
  });
}

const categoryList = <CategoryInfo>[
  CategoryInfo(
    category: AnalysisCategory.compatibility,
    questionTitle: '이 사람과\n계속 만나도 될까?',
    plainName: '궁합 신호등',
    desc: '잘 맞는 점과 부딪히는 지점을 점수와 신호등으로 짚어드려요.',
    needsPartner: true,
  ),
  CategoryInfo(
    category: AnalysisCategory.love,
    questionTitle: '그 사람이 나를\n어떻게 볼까?',
    plainName: '연애 · 속마음',
    desc: '상대 속마음과 지금 다가가도 될 타이밍을 읽어드려요.',
    needsPartner: true,
  ),
  CategoryInfo(
    category: AnalysisCategory.pattern,
    questionTitle: '나는 왜 비슷한\n문제를 반복할까?',
    plainName: '반복 패턴 · 일 · 돈',
    desc: '자꾸 반복되는 고민의 원인과 일·돈·관계 해법을 찾아요.',
  ),
  CategoryInfo(
    category: AnalysisCategory.basic,
    questionTitle: '내 타고난 기질과\n앞으로의 흐름은?',
    plainName: '내 사주 종합',
    desc: '타고난 성향과 앞으로 다가올 흐름을 쉽게 풀어드려요.',
  ),
];

/// 결과 화면 꼬리 질문에서 즉시 사용 가능한 확장 주제 배지
const comingSoonList = <String>[
  '올해 vs 내년 세운 비교',
  '대운·세운·월운 타이밍',
  '재회·연락 가능성 점검',
  '돈·재물 흐름 관리',
  '직업·진로 적성 설계',
];
