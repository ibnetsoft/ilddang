# 기획서: 프로젝트 페이지 개인화 주제 추천 기능

## 1. 개요

### 1.1 목적
- 웹어드민에서 생성된 주제 큐(`topics_queue`)에서 로그인한 사용자의 선호도에 맞는 주제를 자동 추천
- 사용자가 관심있는 주제를 한눈에 확인하고 즉시 작업을 시작할 수 있도록 개선
- 기존 "오늘의 주제 가져오기" 기능은 그대로 유지

### 1.2 사용자 시나리오
1. 사용자가 프로젝트 페이지 접속
2. 페이지 상단에 회원가입 시 선택한 선호정보(관심주제, 영상길이, 언어)를 분석한 맞춤 주제 카드 20개 표시
3. 각 카드는 주제, 영상길이, 영상언어, 이미지스타일, 예상수당(USDT) 정보를 포함
4. 사용자가 카드를 클릭하면 해당 주제로 즉시 프로젝트 생성 및 스크립트 기획 페이지로 이동
5. 선호시간/언어/주제와 무관하게 다른 주제들을 볼 수 있는 필터 버튼 제공

---

## 2. 데이터 구조

### 2.1 사용자 프로필 (profiles 테이블)
```sql
-- 기존 컬럼 활용
preferred_category_ids       -- JSONB: 선택한 카테고리 ID 배열
preferred_category_names     -- JSONB: 선택한 카테고리 이름 배열
preferred_video_length       -- TEXT: '15m', '30m', '60m_plus'
preferred_languages          -- TEXT[]: ['ko', 'en', 'ja']
email                        -- TEXT: 워커 이메일 (topics_queue 할당 매핑용)
```

### 2.2 주제 큐 (topics_queue 테이블)
```sql
-- 기존 컬럼 활용
id                           -- UUID
topic                        -- TEXT: 주제 제목
category_id                  -- UUID: 카테고리 ID
assigned_employee_email      -- TEXT: 할당된 워커 이메일
assigned_script_style        -- TEXT: 대본 스타일
assigned_image_style         -- TEXT: 이미지 스타일
language                     -- TEXT: 'ko' | 'en' | 'ja'
recommended_duration_minutes -- INT: 추천 영상 길이 (분)
assigned_duration_minutes    -- INT: 할당된 영상 길이
estimated_payout             -- INT: 예상 수당 (USDT)
status                       -- TEXT: 'pending' | 'assigned' | 'completed'
created_at                   -- TIMESTAMPTZ
categories.name              -- TEXT: 카테고리 이름 (JOIN)
categories.video_type        -- TEXT: 'longform' | 'shorts'
```

---

## 3. UI/UX 설계

### 3.1 레이아웃 구조
```
┌─────────────────────────────────────────────────────────────────┐
│ 프로젝트 페이지 상단 영역                                         │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  📌 추천 주제 (개인화)                                           │
│  ┌───────────────────────────────────────────────────────────┐  │
│  │ [필터]  전체  |  긴 영상  |  전체 언어  |  전체 주제      │  │
│  └───────────────────────────────────────────────────────────┘  │
│                                                                 │
│  ┌─────┐ ┌─────┐ ┌─────┐ ┌─────┐  (카드 20개 그리드)       │
│  │ 카드│ │ 카드│ │ 카드│ │ 카드│                            │
│  │  1  │ │  2  │ │  3  │ │  4  │                            │
│  └─────┘ └─────┘ └─────┘ └─────┘                            │
│  ... (4열 x 5행 또는 반응형 그리드)                            │
│                                                                 │
├─────────────────────────────────────────────────────────────────┤
│ 기존: 오늘의 주제 가져오기 버튼, 정렬/페이지네이션 컨트롤      │
│ 기존: 프로젝트 테이블                                           │
└─────────────────────────────────────────────────────────────────┘
```

### 3.2 카드 디자인 (라운드 박스)
```
┌─────────────────────────────────┐
│  🔥 [카테고리명]                 │  ← 상단: 카테고리 + 언어 뱃지
│                                 │
│  주제 제목이 여기에 표시됩니다    │  ← 중앙: 주제 텍스트 (최대 2줄)
│  (긴 주제는 말줄임표 처리)        │
│                                 │
│  ┌───────────────────────────┐  │
│  │ ⏱️ 20분  🌐 한국어         │  │  ← 하단: 메타 정보
│  │ 🎨 realistic  💰 12.5 USDT│  │
│  └───────────────────────────┘  │
└─────────────────────────────────┘
```

### 3.3 카드 상호작용
- **Hover**: 카드가 약간 커지고(border 확대), 그림자가 강해짐
- **Click**: 해당 주제로 프로젝트 생성 후 스크립트 기획 페이지(`/script-plan`)로 이동
- **Loading**: 클릭 시 스피너 표시

### 3.4 필터 버튼
```
┌────────────────────────────────────────────────────────────────┐
│ 영상 길이: [전체] [15분 이하] [30분 이하] [긴 영상 보기▼]       │
│ 언어:     [전체] [한국어] [영어] [일본어] [다른 언어 보기▼]       │
│ 주제:     [전체] [선호 주제만] [다른 주제 보기▼]                  │
└────────────────────────────────────────────────────────────────┘
```

- 기본: 사용자의 선호도에 맞는 주제만 표시
- "다른 X 보기" 클릭 시 해당 기준 무시하고 재조회
- 여러 필터 조합 가능

---

## 4. API 설계

### 4.1 새로운 엔드포인트: `/api/user/recommended-topics`

**요청:**
```http
GET /api/user/recommended-topics?filter=duration&language=all&category=all
```

**파라미터:**
| 파라미터 | 타입 | 설명 |
|---------|------|------|
| `filter` | string | `all`, `duration_ignore`, `language_ignore`, `category_ignore` |
| `language` | string | `all`, `ko`, `en`, `ja` |
| `category` | string | `all` 또는 카테고리 ID |
| `limit` | number | 기본값 20 |

**응답:**
```json
{
  "status": "ok",
  "topics": [
    {
      "id": "uuid",
      "topic": "조선 왕조의 숨겨진 비화",
      "category_name": "역사",
      "category_id": "uuid",
      "language": "ko",
      "language_label": "한국어",
      "duration_minutes": 20,
      "script_style": "story",
      "image_style": "oriental_ink",
      "estimated_payout": 12500,
      "estimated_payout_usdt": 12.5,
      "created_at": "2024-06-25T10:00:00Z"
    },
    // ... 최대 20개
  ]
}
```

### 4.2 로직 설계

**기본 필터링 로직:**
1. `topics_queue`에서 `status = 'pending'`인 주제 조회
2. `assigned_employee_email`이 현재 사용자의 이메일과 일치하는 주제 우선
3. 남은 자리는 할당되지 않은 주제(`assigned_employee_email IS NULL`)로 채움
4. 사용자의 `preferred_languages`, `preferred_video_length`, `preferred_category_ids`로 점수 계산
5. 점수 높은 순으로 정렬 후 상위 20개 반환

**필터 적용 로직:**
| 필터 | 동작 |
|-----|------|
| `duration_ignore` | `preferred_video_length` 무시, 모든 길이 포함 |
| `language_ignore` | `preferred_languages` 무시, 모든 언어 포함 |
| `category_ignore` | `preferred_category_ids` 무시, 모든 카테고리 포함 |

**점수 계산 알고리즘:**
```javascript
function calculateTopicScore(topic, userProfile) {
  let score = 0;

  // 언어 매칭: +30점
  if (userProfile.preferred_languages.includes(topic.language)) {
    score += 30;
  }

  // 영상 길이 매칭: +25점
  const userBucket = durationToBucket(userProfile.preferred_video_length);
  const topicBucket = durationToBucket(topic.duration_minutes);
  if (userBucket === topicBucket) {
    score += 25;
  }

  // 카테고리 매칭: +20점
  if (userProfile.preferred_category_ids.includes(topic.category_id)) {
    score += 20;
  }

  // 자신에게 할당된 주제: +50점
  if (topic.assigned_employee_email === userProfile.email) {
    score += 50;
  }

  // 최신 주제 우선: 생성 시간 기준 +10점 (최근 24시간 내)
  if (isRecent(topic.created_at)) {
    score += 10;
  }

  return score;
}
```

---

## 5. 프론트엔드 구현

### 5.1 프로젝트 페이지 수정 (`templates/pages/projects.html`)

**추가할 영역:**
```html
<!-- 기존 버튼들 앞에 추가 -->
<div id="recommendedTopicsSection" class="mb-6">
  <!-- 헤더 -->
  <div class="flex items-center justify-between mb-4">
    <h2 class="text-xl font-bold text-gray-800 dark:text-white flex items-center gap-2">
      <span>🎯</span>
      <span>{{ t('label_recommended_topics') }}</span>
    </h2>

    <!-- 필터 버튼 그룹 -->
    <div class="flex flex-wrap items-center gap-2">
      <button onclick="refreshRecommendedTopics()" class="px-3 py-1.5 text-xs font-bold border border-gray-600 bg-transparent hover:bg-[#0a0f1d] text-white rounded transition-all">
        🔄 {{ t('btn_refresh') }}
      </button>
    </div>
  </div>

  <!-- 필터 탭 -->
  <div class="flex flex-wrap gap-2 mb-4">
    <button id="filter-duration-all" onclick="setFilter('duration', 'all')" class="filter-btn active px-3 py-1.5 text-xs font-bold rounded-full border border-indigo-500 bg-indigo-500/20 text-indigo-300">
      {{ t('label_all_duration') }}
    </button>
    <button id="filter-duration-long" onclick="setFilter('duration', 'ignore')" class="filter-btn px-3 py-1.5 text-xs font-bold rounded-full border border-gray-600 bg-transparent hover:bg-[#0a0f1d] text-white">
      {{ t('label_show_long_videos') }}
    </button>

    <button id="filter-language-all" onclick="setFilter('language', 'all')" class="filter-btn active px-3 py-1.5 text-xs font-bold rounded-full border border-indigo-500 bg-indigo-500/20 text-indigo-300">
      {{ t('label_all_language') }}
    </button>
    <button id="filter-language-other" onclick="setFilter('language', 'ignore')" class="filter-btn px-3 py-1.5 text-xs font-bold rounded-full border border-gray-600 bg-transparent hover:bg-[#0a0f1d] text-white">
      {{ t('label_show_other_language') }}
    </button>

    <button id="filter-category-all" onclick="setFilter('category', 'all')" class="filter-btn active px-3 py-1.5 text-xs font-bold rounded-full border border-indigo-500 bg-indigo-500/20 text-indigo-300">
      {{ t('label_all_category') }}
    </button>
    <button id="filter-category-other" onclick="setFilter('category', 'ignore')" class="filter-btn px-3 py-1.5 text-xs font-bold rounded-full border border-gray-600 bg-transparent hover:bg-[#0a0f1d] text-white">
      {{ t('label_show_other_category') }}
    </button>
  </div>

  <!-- 카드 그리드 -->
  <div id="topicCardsGrid" class="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-5 gap-3">
    <!-- 로딩 상태 -->
    <div id="topicsLoading" class="col-span-full py-8 text-center">
      <div class="loader mx-auto mb-2"></div>
      <p class="text-sm text-gray-500">{{ t('status_loading_topics') }}</p>
    </div>

    <!-- 빈 상태 -->
    <div id="topicsEmpty" class="col-span-full py-8 text-center hidden">
      <div class="text-4xl mb-2">📭</div>
      <p class="text-sm text-gray-500">{{ t('status_no_recommended_topics') }}</p>
    </div>
  </div>
</div>
```

### 5.2 자바스크립트 함수

```javascript
// 상태 관리
let recommendedTopics = [];
let currentFilters = {
  duration: 'all',
  language: 'all',
  category: 'all'
};

// 추천 주제 로드
async function loadRecommendedTopics() {
  const grid = document.getElementById('topicCardsGrid');
  const loading = document.getElementById('topicsLoading');
  const empty = document.getElementById('topicsEmpty');

  // 로딩 표시
  loading.classList.remove('hidden');
  empty.classList.add('hidden');
  grid.querySelectorAll('.topic-card').forEach(el => el.remove());

  try {
    const params = new URLSearchParams({
      filter: getCombinedFilter(),
      limit: 20
    });

    const res = await fetch(`/api/user/recommended-topics?${params}`);
    const data = await res.json();

    if (data.status === 'ok' && data.topics && data.topics.length > 0) {
      recommendedTopics = data.topics;
      renderTopicCards(data.topics);
    } else {
      empty.classList.remove('hidden');
    }
  } catch (e) {
    console.error('Failed to load recommended topics:', e);
    empty.classList.remove('hidden');
  } finally {
    loading.classList.add('hidden');
  }
}

// 카드 렌더링
function renderTopicCards(topics) {
  const grid = document.getElementById('topicCardsGrid');
  const loading = document.getElementById('topicsLoading');
  const empty = document.getElementById('topicsEmpty');

  loading.classList.add('hidden');
  empty.classList.add('hidden');

  // 기존 카드 제거
  grid.querySelectorAll('.topic-card').forEach(el => el.remove());

  // 카드 생성
  const cards = topics.map(topic => createTopicCard(topic)).join('');
  grid.insertAdjacentHTML('beforeend', cards);
}

// 카드 HTML 생성
function createTopicCard(topic) {
  const languageLabel = {
    'ko': '한국어',
    'en': 'English',
    'ja': '日本語'
  }[topic.language] || topic.language;

  const payoutUsdt = (topic.estimated_payout / 1000).toFixed(1);

  return `
    <div class="topic-card bg-[#1c2027] border border-gray-700 rounded-2xl p-4 cursor-pointer hover:border-indigo-500/50 hover:shadow-lg hover:shadow-indigo-500/20 hover:-translate-y-1 transition-all duration-300 group"
         onclick="startProjectFromTopic('${topic.id}', '${topic.topic}', '${topic.language}')">
      <!-- 카테고리 & 언어 뱃지 -->
      <div class="flex items-center justify-between mb-2">
        <span class="text-xs font-bold text-indigo-400 bg-indigo-500/10 px-2 py-0.5 rounded-full">
          ${topic.category_name || '기타'}
        </span>
        <span class="text-xs text-gray-500 bg-gray-800 px-2 py-0.5 rounded-full">
          ${languageLabel}
        </span>
      </div>

      <!-- 주제 텍스트 -->
      <h3 class="text-sm font-semibold text-white mb-3 line-clamp-2 group-hover:text-indigo-300 transition-colors">
        ${topic.topic}
      </h3>

      <!-- 메타 정보 -->
      <div class="grid grid-cols-2 gap-2 text-xs">
        <div class="flex items-center gap-1 text-gray-400">
          <span>⏱️</span>
          <span>${topic.duration_minutes}분</span>
        </div>
        <div class="flex items-center gap-1 text-gray-400">
          <span>🎨</span>
          <span class="truncate">${topic.image_style}</span>
        </div>
      </div>

      <!-- 수당 -->
      <div class="mt-3 pt-3 border-t border-gray-700 flex items-center justify-center gap-1">
        <span class="text-yellow-400">💰</span>
        <span class="text-sm font-bold text-yellow-400">${payoutUsdt} USDT</span>
      </div>
    </div>
  `;
}

// 주제에서 프로젝트 시작
async function startProjectFromTopic(topicId, topic, language) {
  const card = document.querySelector(`[onclick*="${topicId}"]`);
  if (card) {
    card.innerHTML = `<div class="flex items-center justify-center h-full">
      <div class="loader"></div>
    </div>`;
  }

  try {
    // 프로젝트 생성
    const result = await API.project.create(
      topic.substring(0, 30),
      topic,
      language
    );

    if (result.project_id) {
      // 주제 할당 상태 변경 (API 호출)
      await fetch(`/api/user/claim-topic`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ topic_id: topicId })
      });

      // 스크립트 기획 페이지로 이동
      window.location.href = `/script-plan?project_id=${result.project_id}&auto=true&topic=${encodeURIComponent(topic)}`;
    } else {
      Utils.showToast(i18n.status_project_create_failed, 'error');
      loadRecommendedTopics(); // 카드 복원
    }
  } catch (e) {
    console.error('Failed to start project:', e);
    Utils.showToast(i18n.status_error_occurred, 'error');
    loadRecommendedTopics(); // 카드 복원
  }
}

// 필터 설정
function setFilter(type, value) {
  currentFilters[type] = value;

  // 버튼 상태 업데이트
  document.querySelectorAll(`.filter-btn[id^="filter-${type}-"]`).forEach(btn => {
    btn.classList.remove('active', 'bg-indigo-500/20', 'text-indigo-300', 'border-indigo-500');
    btn.classList.add('bg-transparent', 'text-white', 'border-gray-600');
  });

  const activeBtn = document.getElementById(`filter-${type}-${value}`);
  if (activeBtn) {
    activeBtn.classList.add('active', 'bg-indigo-500/20', 'text-indigo-300', 'border-indigo-500');
    activeBtn.classList.remove('bg-transparent', 'text-white', 'border-gray-600');
  }

  loadRecommendedTopics();
}

// 복합 필터 계산
function getCombinedFilter() {
  const filters = [];
  if (currentFilters.duration === 'ignore') filters.push('duration_ignore');
  if (currentFilters.language === 'ignore') filters.push('language_ignore');
  if (currentFilters.category === 'ignore') filters.push('category_ignore');
  return filters.join(',') || 'all';
}

// 새로고침
function refreshRecommendedTopics() {
  loadRecommendedTopics();
}

// 페이지 로드 시 초기화
document.addEventListener('DOMContentLoaded', () => {
  loadRecommendedTopics();
});
```

---

## 6. 백엔드 구현 (Python FastAPI)

### 6.1 새로운 라우터: `/api/user/recommended-topics`

```python
# app/routers/user.py 또는 app/routers/topics.py 추가

@router.get("/recommended-topics")
async def get_recommended_topics(
    request: Request,
    filter: str = "all",
    language: str = "all",
    category: str = "all",
    limit: int = 20
):
    """로그인한 사용자에게 추천 주제 반환"""
    from services.auth_service import auth_service
    import database as db

    # 사용자 정보 가져오기
    email = auth_service.get_user_email()
    if not email:
        return {"status": "error", "message": "Not authenticated"}

    # 사용자 프로필 조회 (로컬 DB 또는 Supabase)
    # profiles 테이블에서 preferred_category_ids, preferred_video_length, preferred_languages 가져오기
    user_profile = db.get_user_profile(email)
    if not user_profile:
        return {"status": "error", "message": "User profile not found"}

    # 필터 파싱
    filters = filter.split(',') if filter else []
    ignore_duration = "duration_ignore" in filters
    ignore_language = "language_ignore" in filters
    ignore_category = "category_ignore" in filters

    # 주제 큐 조회 (Supabase)
    # pending 상태, 자신에게 할당된 주제 또는 할당되지 않은 주제
    topics = db.get_topics_queue(
        assigned_email=email,
        status='pending',
        language=language if language != 'all' else None,
        category_id=category if category != 'all' else None,
        limit=limit * 2  # 점수 계산 후 필터링 위해 여유 있게 가져오기
    )

    # 점수 계산 및 필터링
    scored_topics = []
    for topic in topics:
        score = calculate_topic_score(topic, user_profile, {
            'duration': not ignore_duration,
            'language': not ignore_language,
            'category': not ignore_category
        })

        if score > 0:  # 최소 점수 이상만 포함
            scored_topics.append({
                **topic,
                '_score': score
            })

    # 점순 정렬 후 상위 limit개 반환
    scored_topics.sort(key=lambda x: x['_score'], reverse=True)
    result = scored_topics[:limit]

    # 응답 포맷팅
    return {
        "status": "ok",
        "topics": [
            {
                "id": t['id'],
                "topic": t['topic'],
                "category_name": t.get('category_name', ''),
                "category_id": t.get('category_id'),
                "language": t.get('language', 'ko'),
                "language_label": get_language_label(t.get('language', 'ko')),
                "duration_minutes": t.get('assigned_duration_minutes') or t.get('recommended_duration_minutes'),
                "script_style": t.get('assigned_script_style', 'default'),
                "image_style": t.get('assigned_image_style', 'realistic'),
                "estimated_payout": t.get('estimated_payout', 0),
                "created_at": t.get('created_at')
            }
            for t in result
        ]
    }

def calculate_topic_score(topic, profile, filters):
    """주제 점수 계산"""
    score = 0

    # 자신에게 할당된 주제 우선
    if topic.get('assigned_employee_email') == profile.get('email'):
        score += 50

    # 언어 매칭
    if filters.get('language'):
        preferred_langs = profile.get('preferred_languages', ['ko'])
        if topic.get('language') in preferred_langs:
            score += 30

    # 영상 길이 매칭
    if filters.get('duration'):
        pref_length = profile.get('preferred_video_length', '')
        topic_duration = topic.get('assigned_duration_minutes') or topic.get('recommended_duration_minutes')
        if duration_matches_preference(topic_duration, pref_length):
            score += 25

    # 카테고리 매칭
    if filters.get('category'):
        pref_categories = profile.get('preferred_category_ids', [])
        if topic.get('category_id') in pref_categories:
            score += 20

    # 최신 주제 우선 (24시간 내)
    if is_recent_topic(topic.get('created_at')):
        score += 10

    return score
```

### 6.2 주제 할당 엔드포인트: `/api/user/claim-topic`

```python
@router.post("/claim-topic")
async def claim_topic(request: Request, topic_id: str):
    """주제를 현재 사용자에게 할당"""
    from services.auth_service import auth_service

    email = auth_service.get_user_email()
    if not email:
        return {"status": "error", "message": "Not authenticated"}

    # Supabase topics_queue 업데이트
    success = db.assign_topic_to_user(topic_id, email)

    if success:
        return {"status": "ok"}
    else:
        return {"status": "error", "message": "Failed to assign topic"}
```

---

## 7. 다국어 지원 (i18n)

### 7.1 한국어 번역 추가 (`services/i18n.py`)

```python
TRANSLATIONS = {
    # ... 기존 번역들

    # 추천 주제 관련
    'label_recommended_topics': {
        'ko': '추천 주제',
        'en': 'Recommended Topics',
        'ja': 'おすすめトピック'
    },
    'label_all_duration': {
        'ko': '전체 영상길이',
        'en': 'All Duration',
        'ja': '全長尺'
    },
    'label_show_long_videos': {
        'ko': '긴 영상 보기',
        'en': 'Show Long Videos',
        'ja': '長尺動画を表示'
    },
    'label_all_language': {
        'ko': '전체 언어',
        'en': 'All Language',
        'ja': '全言語'
    },
    'label_show_other_language': {
        'ko': '다른 언어 보기',
        'en': 'Show Other Language',
        'ja': '他言語を表示'
    },
    'label_all_category': {
        'ko': '전체 주제',
        'en': 'All Topics',
        'ja': '全カテゴリ'
    },
    'label_show_other_category': {
        'ko': '다른 주제 보기',
        'en': 'Show Other Topics',
        'ja': '他カテゴリを表示'
    },
    'status_loading_topics': {
        'ko': '추천 주제를 불러오는 중...',
        'en': 'Loading recommended topics...',
        'ja': 'おすすめトピックを読み込み中...'
    },
    'status_no_recommended_topics': {
        'ko': '현재 추천할 주제가 없습니다.',
        'en': 'No recommended topics available.',
        'ja': '現在おすすめトピックはありません。'
    },
}
```

---

## 8. 구현 순서

### 8.1 1단계: 백엔드 API 구현
1. `app/routers/user.py`에 `get_recommended_topics` 함수 추가
2. `app/routers/user.py`에 `claim_topic` 함수 추가
3. `database.py`에 주제 큐 조회 함수 추가
4. `database.py`에 주제 할당 함수 추가
5. 로컬 테스트

### 8.2 2단계: 프론트엔드 UI 구현
1. `templates/pages/projects.html`에 추천 주제 섹션 추가
2. 카드 그리드 레이아웃 구현
3. 필터 버튼 UI 추가
4. 자바스크립트 함수 구현

### 8.3 3단계: 연동 및 테스트
1. API 호출 테스트
2. 카드 렌더링 테스트
3. 필터 기능 테스트
4. 주제 선택 및 프로젝트 생성 테스트

### 8.4 4단계: 다국어 및 스타일
1. i18n 번역 추가
2. 다크 모드 스타일 적용
3. 반응형 디자인 검증

---

## 9. 기술 스택

| 구성요소 | 기술 |
|---------|------|
| 프론트엔드 | HTML + Tailwind CSS + Vanilla JS |
| 백엔드 | Python FastAPI |
| 데이터베이스 | SQLite (로컬) + Supabase (클라우드) |
| 인증 | 현재 auth_service 사용 |

---

## 10. 고려사항

### 10.1 성능
- 주제 큐 조회 시 인덱스 활용 (`assigned_employee_email`, `status`, `created_at`)
- 결과 캐싱 고려 (5분 정도)
- 지연 로딩(Lazy Loading) 구현 가능

### 10.2 에러 처리
- API 호출 실패 시 빈 상태 또는 에러 메시지 표시
- 주제 할당 실패 시 사용자에게 알림
- 네트워크 오류 시 재시도 버튼 제공

### 10.3 확장성
- 향후 "더 많이 보기" 버튼으로 페이지네이션 추가
- 북마크 기능으로 좋아하는 주제 저장
- 주제 피드백(좋아요/싫어요) 기능

---

## 11. UI 참고

클라우드 키워드 버블 차트(`topic.html`)의 다음 요소를 차용:
- 버튼 스타일 (둥근 모서리, 호버 효과)
- 로딩 스피너
- 다크 모드 색상 팔레트
- 그리드 레이아웃 구조