// Cloudflare Pages Function — AI 프록시 (앱 → 여기 → Gemini / OpenRouter 백업)
// 앱에서 { system, prompt } 를 받아 무료 최상위 Gemini 실존 모델 체인
// (Flash → Flash-Lite 자동 폴백 + 선택적 OpenRouter :free 2차 백업)으로 호출하고
// 순수 JSON 결과만 돌려준다. API 키는 서버 환경변수(GEMINI_API_KEY)에만 존재.
//
// 경로: POST /api/analyze

const PROXY_VERSION = 'v2-fallback-5models';

// Google Gemini v1beta generateContent 실존 모델 체인
const DEFAULT_GEMINI_MODELS = [
  'gemini-2.5-flash',
  'gemini-2.5-flash-lite',
  'gemini-2.0-flash',
  'gemini-2.0-flash-lite',
];

const DEFAULT_OPENROUTER_MODEL = 'qwen/qwen3-235b-a22b:free';
const MODEL_TIMEOUT_MS = 18000;
// 클라이언트(60초)가 먼저 끊기지 않도록 서버 전체 폴백 데드라인을 46초로 제한
const TOTAL_BUDGET_MS = 46000;

const STEMS = ['갑', '을', '병', '정', '무', '기', '경', '신', '임', '계'];
const STEMS_HANJA = ['甲', '乙', '丙', '丁', '戊', '己', '庚', '辛', '壬', '癸'];
const BRANCHES = ['자', '축', '인', '묘', '진', '사', '오', '미', '신', '유', '술', '해'];
const BRANCHES_HANJA = ['子', '丑', '寅', '卯', '辰', '巳', '午', '未', '申', '酉', '戌', '亥'];

// 2024~2035년 정밀 입춘 시각 (KST: [월, 일, 시, 분] — solar_term_table.dart와 동일)
const IPCHUN_KST = {
  2024: [2, 4, 17, 27],
  2025: [2, 3, 23, 10],
  2026: [2, 4, 5, 2],
  2027: [2, 4, 10, 46],
  2028: [2, 4, 16, 31],
  2029: [2, 3, 22, 20],
  2030: [2, 4, 4, 8],
  2031: [2, 4, 9, 57],
  2032: [2, 4, 15, 48],
  2033: [2, 3, 21, 41],
  2034: [2, 4, 3, 34],
  2035: [2, 4, 9, 25],
};

function yearGanzhi(y) {
  const idx = ((y - 4) % 60 + 60) % 60;
  const s = idx % 10;
  const b = idx % 12;
  return `${STEMS[s]}${BRANCHES[b]}(${STEMS_HANJA[s]}${BRANCHES_HANJA[b]})`;
}

function isBeforeIpchunKst(y, m, d, h, mi) {
  const entry = IPCHUN_KST[y] || [2, 4, 5, 0];
  const cur = Date.UTC(y, m - 1, d, h, mi);
  const ip = Date.UTC(y, entry[0] - 1, entry[1], entry[2], entry[3]);
  return cur < ip;
}

function buildKstTimeAnchor(nowMs = Date.now()) {
  const kst = new Date(nowMs + 9 * 60 * 60 * 1000);
  const rawY = kst.getUTCFullYear();
  const y = rawY >= 2026 ? rawY : 2026;
  const m = kst.getUTCMonth() + 1;
  const d = kst.getUTCDate();
  const h = kst.getUTCHours();
  const mi = kst.getUTCMinutes();
  const beforeIpchun = isBeforeIpchunKst(y, m, d, h, mi);
  const activeSeunYear = beforeIpchun ? y - 1 : y;
  const seunLine = beforeIpchun
    ? `- 양력 올해는 ${y}년(${yearGanzhi(y)}년)이나 입춘 전이므로 지금 적용 세운은 ${activeSeunYear}년(${yearGanzhi(activeSeunYear)}년)이며, ${y}년 입춘 후 ${yearGanzhi(y)}년 / 내년(${y + 1}년)은 ${yearGanzhi(y + 1)}년입니다.`
    : `- '올해(현재 연도)' = ${y}년 ${yearGanzhi(y)}년 세운 | '내년' = ${y + 1}년 ${yearGanzhi(y + 1)}년 | '작년' = ${y - 1}년 ${yearGanzhi(y - 1)}년`;

  const pastMonthRule = m > 1
    ? `- [지나간 달 추천 금지]: 오늘은 ${y}년 ${m}월 ${d}일입니다. ${y}년 1월~${m - 1}월은 이미 지난 과거이므로 미래의 기회·이직·연애 타이밍으로 절대 추천하지 마세요. 앞으로 다가올 달(${y}년 ${m}월 이후~${y + 1}년)만 추천하세요.`
    : `- [지나간 날짜 추천 금지]: 오늘은 ${y}년 ${m}월 ${d}일입니다. 오늘 이후 다가올 달에서만 미래 타이밍을 추천하세요.`;
  const yearEndRule = m >= 11
    ? `- [연말 센스 가이드]: 현재 ${y}년이 얼마 남지 않은 ${m}월입니다. 사용자가 ${y}년 회고를 묻지 않는 한, 남은 연말 정리와 다가오는 ${y + 1}년(${yearGanzhi(y + 1)}년) 흐름·타이밍을 중심으로 안내하세요.`
    : null;

  return [
    `[서버 실시간 KST 시계 기준 (KST Hard Lock)]`,
    `- 서버 기준 오늘 날짜(KST): ${y}년 ${m}월 ${d}일`,
    seunLine,
    pastMonthRule,
    ...(yearEndRule ? [yearEndRule] : []),
    `- [절대 금지 경고]: 모델의 과거 사전학습 시점(2024년 갑진년, 2025년 을사년 등 ${y}년 이전 연도)을 '올해/현재'라고 부르거나 과거 연도 기준으로 나이와 대운을 역산하는 환각을 엄격히 금지합니다.`,
  ].join('\n');
}

// ── 호출 보호 ─────────────────────────────────────────────
// 우리 사이트에서 온 요청만 받는다. 환경변수 ALLOWED_ORIGINS(쉼표 구분)로 추가할 수 있다.
const DEFAULT_ALLOWED_ORIGINS = [
  'https://fate-report.pages.dev',
  'https://fate-report.github.io',
];
// Cloudflare 미리보기 주소(예: https://abc123.fate-report.pages.dev)도 허용한다.
const PREVIEW_ORIGIN = /^https:\/\/[a-z0-9-]+\.fate-report\.pages\.dev$/;
// 앱이 보내는 시스템 지시문에는 항상 이 표식이 있다 (PromptBuilder.systemInstruction).
const SYSTEM_MARKER = 'Temporal Hard Lock';
// 실제 앱 요청 크기에 여유를 둔 상한 (시스템 지시문 실측 약 1만6천 자).
const MAX_SYSTEM_CHARS = 30000;
const MAX_PROMPT_CHARS = 60000;

function allowedOrigins(env) {
  const extra = (env && env.ALLOWED_ORIGINS ? env.ALLOWED_ORIGINS : '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  return [...DEFAULT_ALLOWED_ORIGINS, ...extra];
}

function isAllowedOrigin(origin, env) {
  if (!origin) return false;
  return allowedOrigins(env).includes(origin) || PREVIEW_ORIGIN.test(origin);
}

// 같은 주소에서 부른 요청과 허용 목록의 요청에만 CORS 허용 헤더를 돌려준다.
const CORS = {
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
  'Access-Control-Expose-Headers': 'X-Fate-Model, X-Fate-Proxy-Version',
  Vary: 'Origin',
};

function corsFor(request, env) {
  const origin = request.headers.get('Origin');
  const headers = { ...CORS };
  if (isAllowedOrigin(origin, env)) headers['Access-Control-Allow-Origin'] = origin;
  return headers;
}

function json(obj, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: {
      'Content-Type': 'application/json',
      'X-Fate-Proxy-Version': PROXY_VERSION,
      ...CORS,
      ...extraHeaders,
    },
  });
}

function tryParseObject(str) {
  if (!str) return null;
  try {
    const v = JSON.parse(str.trim());
    return v && typeof v === 'object' && !Array.isArray(v) ? v : null;
  } catch (_) {
    return null;
  }
}

function parseJsonSafely(text) {
  if (!text) return null;
  // 1) 바로 파싱 시도
  const direct = tryParseObject(text);
  if (direct) return direct;

  // 2) 추론 모델의 <think>...</think> 블록 제거
  const stripped = String(text).replace(/<think>[\s\S]*?<\/think>/gi, '').trim();
  const afterThink = tryParseObject(stripped);
  if (afterThink) return afterThink;

  // 3) ```json ... ``` 또는 ``` ... ``` 코드펜스 내부 최우선 파싱
  const fenceRegex = /```(?:json)?\s*([\s\S]*?)```/gi;
  let m;
  while ((m = fenceRegex.exec(stripped)) !== null) {
    const candidate = tryParseObject(m[1]);
    if (candidate) return candidate;
  }

  // 4) 중괄호 균형 스캐너(문자열 내부 이스케이프 포함)로 유효 JSON 객체 추출
  let depth = 0;
  let start = -1;
  let inString = false;
  let escaped = false;
  for (let i = 0; i < stripped.length; i++) {
    const ch = stripped[i];
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (ch === '\\') {
        escaped = true;
      } else if (ch === '"') {
        inString = false;
      }
      continue;
    }
    if (ch === '"') {
      inString = true;
    } else if (ch === '{') {
      if (depth === 0) start = i;
      depth++;
    } else if (ch === '}') {
      if (depth > 0) {
        depth--;
        if (depth === 0 && start !== -1) {
          const parsed = tryParseObject(stripped.slice(start, i + 1));
          if (parsed) return parsed;
          start = -1;
        }
      }
    }
  }
  return null;
}

async function callGeminiModel({ model, apiKey, finalSystem, finalPrompt, timeoutMs }) {
  const endpoint =
    `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`;

  const generationConfig = {
    responseMimeType: 'application/json',
    temperature: 0.65,
    maxOutputTokens: 8192,
  };
  if (model.startsWith('gemini-2.5-')) {
    generationConfig.thinkingConfig = { thinkingBudget: 0 };
  }

  const geminiBody = {
    system_instruction: { parts: [{ text: finalSystem }] },
    contents: [{ role: 'user', parts: [{ text: finalPrompt }] }],
    generationConfig,
    safetySettings: [
      { category: 'HARM_CATEGORY_HARASSMENT', threshold: 'BLOCK_ONLY_HIGH' },
      { category: 'HARM_CATEGORY_HATE_SPEECH', threshold: 'BLOCK_ONLY_HIGH' },
      { category: 'HARM_CATEGORY_SEXUALLY_EXPLICIT', threshold: 'BLOCK_ONLY_HIGH' },
      { category: 'HARM_CATEGORY_DANGEROUS_CONTENT', threshold: 'BLOCK_ONLY_HIGH' },
    ],
  };

  let resp;
  try {
    resp = await fetch(endpoint, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': apiKey,
      },
      body: JSON.stringify(geminiBody),
      signal: AbortSignal.timeout(timeoutMs),
    });
  } catch (_) {
    return { ok: false, status: 502, reason: 'network_or_timeout' };
  }

  if (!resp.ok) {
    const detail = (await resp.text()).slice(0, 250);
    return { ok: false, status: resp.status, reason: `http_${resp.status}`, detail };
  }

  let data;
  try {
    data = await resp.json();
  } catch (_) {
    return { ok: false, status: 502, reason: 'response_json_error' };
  }

  const parts = data?.candidates?.[0]?.content?.parts ?? [];
  const textPart =
    parts.find((p) => !p.thought && typeof p.text === 'string') ||
    parts[parts.length - 1];
  const text = textPart?.text ?? '';
  const parsed = parseJsonSafely(text);
  if (!parsed || typeof parsed !== 'object') {
    return { ok: false, status: 502, reason: 'parse_error', detail: text.slice(0, 200) };
  }

  return { ok: true, status: 200, model, parsed };
}

async function callOpenRouterFallback({ apiKey, model, finalSystem, finalPrompt, timeoutMs }) {
  let resp;
  try {
    resp = await fetch('https://openrouter.ai/api/v1/chat/completions', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${apiKey}`,
        'HTTP-Referer': 'https://fate-report.github.io/',
        'X-Title': 'Fate Report',
      },
      body: JSON.stringify({
        model,
        temperature: 0.65,
        max_tokens: 4096,
        response_format: { type: 'json_object' },
        messages: [
          { role: 'system', content: finalSystem },
          { role: 'user', content: finalPrompt },
        ],
      }),
      signal: AbortSignal.timeout(timeoutMs),
    });
  } catch (_) {
    return { ok: false, status: 502, reason: 'openrouter_network_or_timeout' };
  }

  if (!resp.ok) {
    return { ok: false, status: resp.status, reason: `openrouter_${resp.status}` };
  }

  let data;
  try {
    data = await resp.json();
  } catch (_) {
    return { ok: false, status: 502, reason: 'openrouter_json_error' };
  }

  const text = data?.choices?.[0]?.message?.content ?? '';
  const parsed = parseJsonSafely(text);
  if (!parsed || typeof parsed !== 'object') {
    return { ok: false, status: 502, reason: 'openrouter_parse_error' };
  }
  return { ok: true, status: 200, model: `openrouter:${model}`, parsed };
}

export async function onRequestOptions(context) {
  const { request, env } = context;
  return new Response(null, { status: 204, headers: corsFor(request, env) });
}

export async function onRequestGet(context) {
  const { env } = context;
  const modelList = env.GEMINI_MODELS
    ? env.GEMINI_MODELS.split(',').map((m) => m.trim()).filter(Boolean)
    : DEFAULT_GEMINI_MODELS;
  return json({
    ok: true,
    version: PROXY_VERSION,
    models: modelList,
    hasGeminiKey: Boolean(env.GEMINI_API_KEY),
    hasOpenRouterKey: Boolean(env.OPENROUTER_API_KEY),
  });
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const cors = corsFor(request, env);
  const reply = (obj, status = 200, extra = {}) => json(obj, status, { ...cors, ...extra });

  // 우리 사이트(허용 목록)에서 온 요청만 AI를 호출한다.
  if (!isAllowedOrigin(request.headers.get('Origin'), env)) {
    return reply({ error: 'forbidden', message: '허용되지 않은 출처의 요청' }, 403);
  }

  const geminiKey = env.GEMINI_API_KEY;
  const openRouterKey = env.OPENROUTER_API_KEY;
  if (!geminiKey && !openRouterKey) {
    return reply({ error: 'server_misconfigured', message: 'API 키(GEMINI_API_KEY) 없음' }, 500);
  }

  let body;
  try {
    body = await request.json();
  } catch (_) {
    return reply({ error: 'bad_request', message: '잘못된 요청' }, 400);
  }
  const system = (body.system || '').toString();
  const prompt = (body.prompt || '').toString();
  if (!prompt) {
    return reply({ error: 'bad_request', message: 'prompt 없음' }, 400);
  }
  if (system.length > MAX_SYSTEM_CHARS || prompt.length > MAX_PROMPT_CHARS) {
    return reply({ error: 'too_large', message: '요청이 너무 큼' }, 413);
  }
  // 앱의 시스템 지시문이 아닌 임의 지시문으로 AI를 쓰는 것을 막는다.
  if (!system.includes(SYSTEM_MARKER)) {
    return reply({ error: 'bad_request', message: '지원하지 않는 요청 형식' }, 400);
  }

  // 클라이언트 기기 시계 오설정에 대비해 서버의 실시간 KST 시간 앵커를 항상 최상단에 보강
  const serverTimeAnchor = buildKstTimeAnchor();
  const finalSystem = `${serverTimeAnchor}\n\n${system}`;
  const finalPrompt = prompt;

  const modelList = env.GEMINI_MODELS
    ? env.GEMINI_MODELS.split(',').map((m) => m.trim()).filter(Boolean)
    : DEFAULT_GEMINI_MODELS;

  const deadline = Date.now() + TOTAL_BUDGET_MS;
  const failures = [];

  if (geminiKey) {
    for (const model of modelList) {
      const remaining = deadline - Date.now();
      if (remaining < 2500) break;
      const result = await callGeminiModel({
        model,
        apiKey: geminiKey,
        finalSystem,
        finalPrompt,
        timeoutMs: Math.min(MODEL_TIMEOUT_MS, remaining),
      });
      if (result.ok) {
        return reply(result.parsed, 200, { 'X-Fate-Model': result.model });
      }
      failures.push(result);
    }
  }

  if (openRouterKey) {
    const remaining = deadline - Date.now();
    if (remaining >= 2500) {
      const orModel = (env.OPENROUTER_MODEL || DEFAULT_OPENROUTER_MODEL).trim();
      const fallback = await callOpenRouterFallback({
        apiKey: openRouterKey,
        model: orModel,
        finalSystem,
        finalPrompt,
        timeoutMs: Math.min(MODEL_TIMEOUT_MS, remaining),
      });
      if (fallback.ok) {
        return reply(fallback.parsed, 200, { 'X-Fate-Model': fallback.model });
      }
      failures.push(fallback);
    }
  }

  const lastError = failures.length > 0 ? failures[failures.length - 1] : null;
  const allRateLimited = failures.length > 0 && failures.every((f) => f.status === 429);
  const sawCreditError = failures.some((f) => f.status === 402 || f.status === 403);
  const sawRateLimit = failures.some((f) => f.status === 429);

  if (allRateLimited) {
    return reply({ error: 'rate_limit', message: '요청 과다 (모든 무료 모델 한도 도달)' }, 429);
  }
  if (sawCreditError) {
    return reply({ error: 'credit', message: '크레딧/권한 문제' }, 402);
  }
  if (sawRateLimit && lastError && lastError.status === 429) {
    return reply({ error: 'rate_limit', message: '요청 과다 (모든 무료 모델 한도 도달)' }, 429);
  }
  return reply(
    {
      error: 'upstream',
      message: lastError?.reason || 'AI 응답 실패',
      detail: lastError?.detail || '',
    },
    502,
  );
}
