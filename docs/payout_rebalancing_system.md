# 기획서: 웹어드민 다이내믹 보상 리밸런싱 시스템

## 1. 개요

### 1.1 문제 정의
- 사용자들이 특정 주제(인기 있는 카테고리, 높은 보상의 주제)만 선호하여 선택
- 결과적으로 특정 채널/카테고리에만 영상이 몰리고, 다른 채널은 소외되는 현상 발생
- 콘텐츠 생태계의 다양성 저하 및 특정 채널의 과도한 경쟁 유발

### 1.2 해결 방안
- **수요-공급 기반 동적 보상 조정 시스템** 도입
- 선택이 적은 주제의 보상을 상향, 많이 선택되는 주제의 보상을 하향
- 실시간 수요 분석 대시보드 제공
- 자동/수동 조정 옵션 지원

### 1.3 목표
| 목표 | 지표 | 목표치 |
|-----|------|--------|
| 콘텐츠 다양성 | 카테고리별 생산량 표준편차 | ≤ 20% |
| 수요 균형 | 선택률 최댓값/최솟값 비율 | ≤ 3.0 |
| 보상 효율 | 잘 안 선택되는 주제의 선택률 상승 | +30% |

---

## 2. 시스템 구조

### 2.1 데이터 흐름

```
┌─────────────────────────────────────────────────────────────────┐
│ 사용자 액션                                                      │
│  - 주제 선택 (프로젝트 생성)                                     │
│  - 작업 완료                                                     │
└──────────────────────┬──────────────────────────────────────────┘
                       │
                       ▼
┌─────────────────────────────────────────────────────────────────┐
│ 수요 집계 (Demand Aggregation)                                  │
│  - 주제별 선택 횟수                                              │
│  - 카테고리별 선택 횟수                                          │
│  - 시간대별 선택 추이                                            │
└──────────────────────┬──────────────────────────────────────────┘
                       │
                       ▼
┌─────────────────────────────────────────────────────────────────┐
│ 수요 분석 (Demand Analysis)                                      │
│  - 선택률 계산 (선택 횟수 / 전체 주제 수)                        │
│  - 기준 대비 편차 계산                                            │
│  - 트렌드 감지 (급증/급감)                                       │
└──────────────────────┬──────────────────────────────────────────┘
                       │
                       ▼
┌─────────────────────────────────────────────────────────────────┐
│ 보상 배수 계산 (Payout Multiplier Calculation)                   │
│  - 기본 배수: 1.0                                                │
│  - 수요 기반 조정: 0.5 ~ 2.0                                     │
│  - 최종 보상 = 기본 보상 × 배수                                  │
└──────────────────────┬──────────────────────────────────────────┘
                       │
                       ▼
┌─────────────────────────────────────────────────────────────────┐
│ 보상 적용 (Payout Application)                                   │
│  - topics_queue estimated_payout 업데이트                       │
│  - 카테고리 기본 보상 조정                                       │
└──────────────────────┬──────────────────────────────────────────┘
                       │
                       ▼
┌─────────────────────────────────────────────────────────────────┐
│ 사용자 노출 (User Exposure)                                      │
│  - 추천 주제 카드에 보상 표시                                    │
│  - 배수 뱃지 표시 (예: "🔥 1.5x 보상")                           │
└─────────────────────────────────────────────────────────────────┘
```

### 2.2 새로운 테이블 구조

#### 2.2.1 `topic_demand_stats` - 주제 수요 통계
```sql
CREATE TABLE IF NOT EXISTS public.topic_demand_stats (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    topic_id UUID REFERENCES public.topics_queue(id) ON DELETE CASCADE,
    category_id UUID REFERENCES public.categories(id) ON DELETE CASCADE,
    
    -- 집계 기간
    period_start TIMESTAMPTZ NOT NULL,
    period_end TIMESTAMPTZ NOT NULL,
    period_type TEXT NOT NULL CHECK (period_type IN ('hourly', 'daily', 'weekly')),
    
    -- 수요 통계
    selection_count INT DEFAULT 0,           -- 선택 횟수
    claim_count INT DEFAULT 0,               -- 할당 횟수
    completion_count INT DEFAULT 0,          -- 완료 횟수
    
    -- 계산된 메트릭
    selection_rate NUMERIC(5,2) DEFAULT 0,   -- 선택률 (%)
    demand_score NUMERIC(5,2) DEFAULT 0,     -- 수요 점수 (0-100)
    
    -- 보상 조정
    base_payout INT DEFAULT 0,               -- 기본 보상
    payout_multiplier NUMERIC(4,2) DEFAULT 1.0,  -- 보상 배수
    adjusted_payout INT DEFAULT 0,           -- 조정된 보상
    
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_topic_demand_stats_period ON public.topic_demand_stats(period_type, period_start, period_end);
CREATE INDEX idx_topic_demand_stats_topic ON public.topic_demand_stats(topic_id);
CREATE INDEX idx_topic_demand_stats_category ON public.topic_demand_stats(category_id);
```

#### 2.2.2 `category_demand_stats` - 카테고리 수요 통계
```sql
CREATE TABLE IF NOT EXISTS public.category_demand_stats (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id UUID REFERENCES public.categories(id) ON DELETE CASCADE,
    
    -- 집계 기간
    period_start TIMESTAMPTZ NOT NULL,
    period_end TIMESTAMPTZ NOT NULL,
    period_type TEXT NOT NULL CHECK (period_type IN ('hourly', 'daily', 'weekly')),
    
    -- 수요 통계
    selection_count INT DEFAULT 0,
    claim_count INT DEFAULT 0,
    completion_count INT DEFAULT 0,
    
    -- 카테고리 내 주제 수
    total_topics_count INT DEFAULT 0,
    pending_topics_count INT DEFAULT 0,
    
    -- 계산된 메트릭
    selection_rate NUMERIC(5,2) DEFAULT 0,
    demand_score NUMERIC(5,2) DEFAULT 0,
    diversity_score NUMERIC(5,2) DEFAULT 0,   -- 다양성 점수
    
    -- 보상 조정
    base_payout_multiplier NUMERIC(4,2) DEFAULT 1.0,
    adjusted_payout_multiplier NUMERIC(4,2) DEFAULT 1.0,
    
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_category_demand_stats_period ON public.category_demand_stats(period_type, period_start, period_end);
CREATE INDEX idx_category_demand_stats_category ON public.category_demand_stats(category_id);
```

#### 2.2.3 `payout_rebalance_history` - 보상 조정 이력
```sql
CREATE TABLE IF NOT EXISTS public.payout_rebalance_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    
    -- 조정 대상
    target_type TEXT NOT NULL CHECK (target_type IN ('topic', 'category')),
    target_id UUID NOT NULL,
    
    -- 조정 전/후
    before_multiplier NUMERIC(4,2) NOT NULL,
    after_multiplier NUMERIC(4,2) NOT NULL,
    before_payout INT NOT NULL,
    after_payout INT NOT NULL,
    
    -- 조정 사유
    reason TEXT NOT NULL,
    reason_type TEXT CHECK (reason_type IN ('auto_low_demand', 'auto_high_demand', 'manual', 'threshold_exceeded', 'trend_reversal')),
    
    -- 조정 트리거
    trigger_type TEXT CHECK (trigger_type IN ('scheduled', 'manual', 'threshold', 'anomaly')),
    trigger_value NUMERIC(10,2),
    threshold_value NUMERIC(10,2),
    
    -- 수요 정보 (조정 시점 스냅샷)
    demand_snapshot JSONB DEFAULT '{}',
    
    -- 조정자 정보
    adjusted_by UUID REFERENCES auth.users(id),
    adjustment_source TEXT CHECK (adjustment_source IN ('system', 'admin')),
    
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_payout_rebalance_history_target ON public.payout_rebalance_history(target_type, target_id);
CREATE INDEX idx_payout_rebalance_history_created ON public.payout_rebalance_history(created_at DESC);
```

#### 2.2.4 `payout_rebalance_settings` - 리밸런싱 설정
```sql
CREATE TABLE IF NOT EXISTS public.payout_rebalance_settings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    
    -- 자동 조정 설정
    auto_rebalance_enabled BOOLEAN DEFAULT true,
    auto_rebalance_interval_hours INT DEFAULT 6,
    
    -- 배수 범위
    min_multiplier NUMERIC(4,2) DEFAULT 0.5,
    max_multiplier NUMERIC(4,2) DEFAULT 2.0,
    
    -- 임계값 설정
    low_demand_threshold NUMERIC(5,2) DEFAULT 10.0,    -- 선택률 10% 미만 = 저수요
    high_demand_threshold NUMERIC(5,2) DEFAULT 50.0,   -- 선택률 50% 초과 = 고수요
    
    -- 조정 강도
    adjustment_intensity TEXT DEFAULT 'medium' CHECK (adjustment_intensity IN ('low', 'medium', 'high')),
    
    -- 급증/급감 감지
    spike_detection_enabled BOOLEAN DEFAULT true,
    spike_threshold_percent NUMERIC(5,2) DEFAULT 200.0,  -- 200% 이상 급증
    
    -- 카테고리 다양성 유지
    category_diversity_enabled BOOLEAN DEFAULT true,
    category_diversity_target NUMERIC(5,2) DEFAULT 80.0,  -- 카테고리 선택률 표준편차 80% 이하 목표
    
    metadata JSONB DEFAULT '{}',
    updated_at TIMESTAMPTZ DEFAULT NOW()
);
```

---

## 3. 다이내믹 보상 계산 알고리즘

### 3.1 기본 로직

```python
def calculate_payout_multiplier(topic_id, category_id, time_window_hours=24):
    """
    주제에 대한 보상 배수 계산
    
    배수 = 기본 배수 × 수요 반영 계수 × 최근 트렌드 계수
    """
    # 1. 설정 로드
    settings = get_rebalance_settings()
    
    if not settings.auto_rebalance_enabled:
        return 1.0
    
    # 2. 수요 데이터 로드
    demand = get_topic_demand(topic_id, time_window_hours)
    category_demand = get_category_demand(category_id, time_window_hours)
    
    # 3. 기본 배수 계산 (수요 기반)
    base_multiplier = 1.0
    
    # 저수요 주제 보상 상향
    if demand.selection_rate < settings.low_demand_threshold:
        # 선택률이 낮을수록 배수 증가
        ratio = demand.selection_rate / settings.low_demand_threshold
        base_multiplier = 1.0 + (1.0 - ratio) * 0.5  # 최대 1.5배
    
    # 고수요 주제 보상 하향
    elif demand.selection_rate > settings.high_demand_threshold:
        # 선택률이 높을수록 배수 감소
        ratio = (demand.selection_rate - settings.high_demand_threshold) / (100 - settings.high_demand_threshold)
        base_multiplier = 1.0 - ratio * 0.3  # 최소 0.7배
    
    # 4. 카테고리 다양성 보정
    category_multiplier = 1.0
    if settings.category_diversity_enabled:
        # 카테고리 전체 선택률이 높으면 개별 주제 배수 감소
        if category_demand.selection_rate > 40:
            category_multiplier = 0.9
        # 카테고리 전체 선택률이 낮으면 개별 주제 배수 증가
        elif category_demand.selection_rate < 20:
            category_multiplier = 1.1
    
    # 5. 최근 트렌드 보정
    trend_multiplier = 1.0
    if settings.spike_detection_enabled:
        trend = calculate_demand_trend(topic_id, time_window_hours)
        if trend > settings.spike_threshold_percent:
            # 급증: 배수 감소 (과열 방지)
            trend_multiplier = 0.85
        elif trend < -settings.spike_threshold_percent:
            # 급감: 배수 증가 (부양)
            trend_multiplier = 1.15
    
    # 6. 최종 배수 계산 및 제한
    final_multiplier = base_multiplier * category_multiplier * trend_multiplier
    final_multiplier = max(settings.min_multiplier, min(settings.max_multiplier, final_multiplier))
    
    return round(final_multiplier, 2)
```

### 3.2 배수 계산 예시

| 시나리오 | 선택률 | 기본 배수 | 카테고리 배수 | 트렌드 배수 | 최종 배수 |
|---------|--------|----------|-------------|-------------|-----------|
| 인기 있는 주제 | 60% | 0.80 | 0.90 | 0.85 | **0.61** |
| 보통 주제 | 30% | 1.00 | 1.00 | 1.00 | **1.00** |
| 인기 없는 주제 | 5% | 1.45 | 1.10 | 1.00 | **1.60** |
| 급증 중인 주제 | 40% → 150% | 1.00 | 1.00 | 0.85 | **0.85** |

---

## 4. 웹어드민 UI 설계

### 4.1 새로운 탭: "수요 & 보상 관리"

```
┌─────────────────────────────────────────────────────────────────┐
│ 웹어드민 대시보드                                                │
│  [주제] [개요] [사용자] [조직] [API] [수요 & 보상 관리★] [...]  │
└─────────────────────────────────────────────────────────────────┘
```

### 4.2 수요 & 보상 관리 페이지 레이아웃

```
┌─────────────────────────────────────────────────────────────────┐
│ 🔧 수요 & 보상 관리                                              │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  [자동 조정 설정]                                               │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ □ 자동 리밸런싱 활성화                                  │   │
│  │   조정 주기: [6시간] ▼                                  │   │
│  │                                                           │   │
│  │ 배수 범위: 최소 [0.5] ~ 최대 [2.0]                      │   │
│  │                                                           │   │
│  │ 임계값: 저수요 [10%] 이하 | 고수요 [50%] 이상           │   │
│  │                                                           │   │
│  │ 조정 강도: ○ 낮음 ● 중간 ○ 높음                        │   │
│  │                                                           │   │
│  │ □ 급증/급감 감지 (200% 이상 변동 시)                    │   │
│  │ □ 카테고리 다양성 유지                                  │   │
│  │                                                           │   │
│  │ [저장]                                                    │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  [실시간 수요 분석]                                             │
│  기간: [최근 24시간] ▼  |  [🔄 새로고침]                     │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ 📊 카테고리별 수요 분포                                 │   │
│  │  [막대 그래프 또는 히트맵]                              │   │
│  │                                                           │   │
│  │  역사  ████████████░░  65%  (배수: 0.8)                 │   │
│  │  금융  ██████████░░░░  50%  (배수: 0.9)                 │   │
│  │  IT    ██████░░░░░░░░  35%  (배수: 1.0)                 │   │
│  │  요리  ████░░░░░░░░░░  25%  (배수: 1.1)                 │   │
│  │  자연  ██░░░░░░░░░░░░  10%  (배수: 1.5) 🔥             │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ 📈 시간대별 선택 추이 (선 그래프)                        │   │
│  │  [X축: 시간, Y축: 선택 횟수]                            │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  🎯 다양성 점수: 78/100 (목표: 80 이상)                      │
│  📊 선택률 표준편차: 22% (목표: 20% 이하)                     │
│                                                                 │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  [보상 배수 현황]                                               │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ 주제 ID | 주제 | 카테고리 | 선택률 | 배수 | 조정된 보상  │   │
│  ├─────────────────────────────────────────────────────────┤   │
│  │ t-001  | 조선...| 역사     | 65%  | 0.8x| 8,000         │   │
│  │ t-002  | 주식...| 금융     | 50%  | 0.9x| 9,000         │   │
│  │ t-003  | 자연...| 자연     | 5%   | 1.5x| 15,000  🔥   │   │
│  │ ...                                                   │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  [수동 조정] [일괄 조정] [이력 보기]                           │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 4.3 카테고리별 상세 모달

```
┌─────────────────────────────────────────────────────────────────┐
│  카테고리: 역사                                                  │
│  [닫기]                                                          │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  기본 정보                                                       │
│  - 전체 주제 수: 45개                                           │
│  - 대기 중 주제: 32개                                           │
│  - 최근 24시간 선택 횟수: 28회                                  │
│  - 선택률: 65%                                                  │
│                                                                 │
│  보상 배수                                                       │
│  - 현재 배수: 0.8x                                              │
│  - 기본 보상: 10,000 USDT                                       │
│  - 조정된 보상: 8,000 USDT                                      │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ 📈 수요 추이 (최근 7일)                                  │   │
│  │  [그래프]                                                 │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  주제별 상태                                                     │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ 주제           | 상태   | 선택횟수 | 배수  | 보상        │   │
│  ├─────────────────────────────────────────────────────────┤   │
│  │ 조선 왕조...  | 대기중 | 15회     | 0.75x | 7,500       │   │
│  │ 고려 시대...  | 대기중 | 8회      | 0.80x | 8,000       │   │
│  │ 신라 미녀...  | 대기중 | 5회      | 0.85x | 8,500       │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  [수동 배수 조정] [주제 보기]                                   │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 4.4 수동 보상 조정 모달

```
┌─────────────────────────────────────────────────────────────────┐
│  수동 보상 조정                                                  │
│  [닫기]                                                          │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  조정 대상: [주제] ▼                                             │
│  대상 ID/이름: [조선 왕조의 숨겨진 비화]                         │
│                                                                 │
│  현재 상태                                                       │
│  - 기본 보상: 10,000 USDT                                       │
│  - 현재 배수: 0.8x                                              │
│  - 현재 보상: 8,000 USDT                                        │
│  - 선택률: 65%                                                  │
│                                                                 │
│  조정 설정                                                       │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ 새로운 배수: [0.8] ▼                                    │   │
│  │                                                           │   │
│  │ 최소: 0.5 | 최대: 2.0                                     │   │
│  │                                                           │   │
│  │ 예상 보상: [8,000] USDT                                   │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  조정 사유                                                       │
│  ○ 저수요 주제 부양                                             │
│  ○ 고수요 주제 과열 방지                                        │
│  ● 수동 조정 (관리자 판단)                                      │
│  ○ 기타                                                        │
│                                                                 │
│  사유 상세:                                                      │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │                                                           │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  ⚠️ 주의: 수동 조정 시 자동 조정이 일시적으로 무시됩니다.     │
│                                                                 │
│  [취소] [조정 적용]                                             │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 4.5 보상 조정 이력 페이지

```
┌─────────────────────────────────────────────────────────────────┐
│  보상 조정 이력                                                  │
│  [← 뒤로]                                                       │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  필터: 기간 [최근 7일] ▼  |  대상 [전체] ▼  |  조정자 [전체] ▼ │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │ 시간         | 대상           | 조정자 | 전후 | 사유      │   │
│  ├─────────────────────────────────────────────────────────┤   │
│  │ 06-25 14:30 | 카테고리: 자연 | 시스템 | 1.0→1.5x| 자동 저수요│   │
│  │ 06-25 12:00 | 주제: 주식투자 | 시스템 | 1.0→0.8x| 자동 고수요│   │
│  │ 06-24 18:45 | 주제: 조선왕조 | admin  | 0.8→1.2x| 수동 조정 │   │
│  │ ...                                                   │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  [CSV 내보내]                                                   │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## 5. API 설계

### 5.1 보상 설정 관리

#### `GET /api/admin/payout/settings`
```json
{
  "status": "ok",
  "settings": {
    "auto_rebalance_enabled": true,
    "auto_rebalance_interval_hours": 6,
    "min_multiplier": 0.5,
    "max_multiplier": 2.0,
    "low_demand_threshold": 10.0,
    "high_demand_threshold": 50.0,
    "adjustment_intensity": "medium",
    "spike_detection_enabled": true,
    "spike_threshold_percent": 200.0,
    "category_diversity_enabled": true,
    "category_diversity_target": 80.0
  }
}
```

#### `PUT /api/admin/payout/settings`
```json
{
  "auto_rebalance_enabled": true,
  "auto_rebalance_interval_hours": 6,
  // ... 기타 설정
}
```

### 5.2 수요 분석

#### `GET /api/admin/demand/analytics`
```
파라미터:
- period: 'hourly' | 'daily' | 'weekly'
- hours: 시간 범위 (기본 24)
- category_id: 필터링할 카테고리 ID (선택)

응답:
{
  "status": "ok",
  "period": {
    "start": "2024-06-24T14:00:00Z",
    "end": "2024-06-25T14:00:00Z",
    "type": "hourly"
  },
  "summary": {
    "total_selections": 145,
    "total_topics": 200,
    "diversity_score": 78,
    "selection_rate_stddev": 22
  },
  "categories": [
    {
      "category_id": "uuid",
      "category_name": "역사",
      "selection_count": 28,
      "selection_rate": 65,
      "current_multiplier": 0.8,
      "trend": "stable"  // 'rising' | 'falling' | 'stable' | 'spiking' | 'plummeting'
    },
    // ...
  ],
  "topics": [
    {
      "topic_id": "uuid",
      "topic": "조선 왕조의 숨겨진 비화",
      "category_name": "역사",
      "selection_count": 15,
      "selection_rate": 33,
      "current_multiplier": 0.75,
      "base_payout": 10000,
      "adjusted_payout": 7500
    },
    // ...
  ],
  "time_series": [
    { "timestamp": "2024-06-24T15:00:00Z", "selections": 5 },
    { "timestamp": "2024-06-24T16:00:00Z", "selections": 8 },
    // ...
  ]
}
```

### 5.3 수동 보상 조정

#### `POST /api/admin/payout/adjust`
```json
{
  "target_type": "topic",  // 'topic' | 'category'
  "target_id": "uuid",
  "new_multiplier": 1.5,
  "reason_type": "manual",
  "reason": "관리자 판단에 따른 수동 조정"
}
```

응답:
```json
{
  "status": "ok",
  "history_id": "uuid",
  "before": {
    "multiplier": 0.8,
    "payout": 8000
  },
  "after": {
    "multiplier": 1.5,
    "payout": 15000
  }
}
```

### 5.4 보상 조정 이력

#### `GET /api/admin/payout/history`
```
파라미터:
- limit: 페이지당 개수 (기본 50)
- offset: 오프셋
- target_type: 필터 (선택)
- start_date: 시작일 (선택)
- end_date: 종료일 (선택)

응답:
{
  "status": "ok",
  "history": [
    {
      "id": "uuid",
      "target_type": "category",
      "target_id": "uuid",
      "target_name": "자연",
      "before_multiplier": 1.0,
      "after_multiplier": 1.5,
      "before_payout": 10000,
      "after_payout": 15000,
      "reason": "자동 저수요 주제 부양",
      "reason_type": "auto_low_demand",
      "trigger_type": "scheduled",
      "adjusted_by": null,
      "adjusted_by_email": "system",
      "created_at": "2024-06-25T14:30:00Z"
    },
    // ...
  ],
  "total": 156,
  "page": 1,
  "pages": 4
}
```

### 5.5 자동 리밸런싱 실행 (관리자용)

#### `POST /api/admin/payout/rebalance`
```json
{
  "force": true  // 강제 실행 (일정 무시)
}
```

응답:
```json
{
  "status": "ok",
  "adjusted_count": 23,
  "adjustments": [
    {
      "target_type": "topic",
      "target_id": "uuid",
      "topic": "자연의 숨겨진 비밀",
      "before_multiplier": 1.0,
      "after_multiplier": 1.5,
      "reason": "자동 저수요 주제 부양"
    },
    // ...
  ]
}
```

---

## 6. 자동 리밸런싱 스케줄러

### 6.1 백그라운드 작업

```python
# services/payout_rebalancer.py

import asyncio
from datetime import datetime, timedelta
import logging

logger = logging.getLogger(__name__)

class PayoutRebalancer:
    """보상 리밸런싱 백그라운드 서비스"""
    
    def __init__(self, supabase_client):
        self.supabase = supabase_client
        self.running = False
    
    async def start(self):
        """리밸런싱 서비스 시작"""
        self.running = True
        logger.info("Payout Rebalancer started")
        
        while self.running:
            try:
                await self.run_rebalance_cycle()
            except Exception as e:
                logger.error(f"Rebalance cycle failed: {e}")
            
            # 다음 주기 대기
            settings = await self.get_settings()
            interval_hours = settings.get('auto_rebalance_interval_hours', 6)
            await asyncio.sleep(interval_hours * 3600)
    
    async def stop(self):
        """리밸런싱 서비스 중지"""
        self.running = False
        logger.info("Payout Rebalancer stopped")
    
    async def run_rebalance_cycle(self):
        """리밸런싱 사이클 실행"""
        logger.info("Running rebalance cycle...")
        
        settings = await self.get_settings()
        
        if not settings.get('auto_rebalance_enabled'):
            logger.info("Auto rebalance disabled, skipping")
            return
        
        # 1. 수요 데이터 수집
        demand_data = await self.collect_demand_data(hours=24)
        
        # 2. 주제별 보상 조정
        topic_adjustments = []
        for topic in demand_data['topics']:
            new_multiplier = self.calculate_multiplier(
                topic, 
                settings,
                category_data=demand_data['categories']
            )
            
            if abs(new_multiplier - topic['current_multiplier']) > 0.1:
                # 10% 이상 변동 시 조정
                adjustment = await self.apply_topic_adjustment(
                    topic,
                    new_multiplier,
                    settings,
                    demand_snapshot=demand_data
                )
                if adjustment:
                    topic_adjustments.append(adjustment)
        
        # 3. 카테고리별 다양성 점검
        diversity_metrics = self.calculate_diversity_metrics(demand_data)
        
        if diversity_metrics['stddev'] > settings.get('category_diversity_target', 80):
            # 다양성 목표 미달 시 추가 조정
            await self.balance_diversity(demand_data, settings)
        
        logger.info(f"Rebalance cycle completed: {len(topic_adjustments)} adjustments made")
        
        return {
            'adjusted_count': len(topic_adjustments),
            'adjustments': topic_adjustments,
            'diversity_metrics': diversity_metrics
        }
    
    def calculate_multiplier(self, topic, settings, category_data):
        """주제 보상 배수 계산"""
        # ... (앞서 정의한 알고리즘)
        pass
    
    def calculate_diversity_metrics(self, demand_data):
        """다양성 메트릭 계산"""
        selection_rates = [c['selection_rate'] for c in demand_data['categories']]
        
        import statistics
        return {
            'stddev': statistics.stdev(selection_rates) if len(selection_rates) > 1 else 0,
            'mean': statistics.mean(selection_rates),
            'min': min(selection_rates),
            'max': max(selection_rates),
            'range': max(selection_rates) - min(selection_rates)
        }
```

---

## 7. 사용자 노출 (프론트엔드)

### 7.1 추천 주제 카드에 배수 표시

```html
<!-- 기존 카드에 추가 -->
<div class="topic-card ...">
  <!-- 배수 뱃지 -->
  <div class="absolute top-2 right-2">
    ${topic.payout_multiplier > 1.2 ? 
      '<span class="text-xs font-bold bg-red-500/20 text-red-400 px-2 py-0.5 rounded-full animate-pulse">🔥 ' + topic.payout_multiplier + 'x</span>' :
      topic.payout_multiplier < 0.9 ?
      '<span class="text-xs font-bold bg-gray-500/20 text-gray-400 px-2 py-0.5 rounded-full">' + topic.payout_multiplier + 'x</span>' :
      ''
    }
  </div>
  
  <!-- 기존 내용... -->
  
  <!-- 수정된 보상 표시 -->
  <div class="mt-3 pt-3 border-t border-gray-700">
    <div class="flex items-center justify-center gap-1">
      <span class="text-yellow-400">💰</span>
      <span class="text-sm font-bold ${topic.payout_multiplier > 1.2 ? 'text-red-400' : 'text-yellow-400'}">
        ${topic.adjusted_payout_usdt} USDT
        ${topic.payout_multiplier > 1.2 ? ' (' + topic.payout_multiplier + 'x)' : ''}
      </span>
    </div>
  </div>
</div>
```

### 7.2 보상 배수 설명 툴팁

```html
<!-- 카드 위에 호버 시 툴팁 -->
<div class="tooltip opacity-0 group-hover:opacity-100 transition-opacity">
  <div class="absolute top-full mt-2 left-1/2 transform -translate-x-1/2 
              bg-gray-900 border border-gray-700 rounded-lg p-3 w-64 text-xs">
    <div class="text-white font-bold mb-1">보상 배수 안내</div>
    <div class="text-gray-400">
      이 주제는 현재 ${topic.selection_rate}%의 선택률을 보이고 있습니다.
      수요가 적은 주제는 높은 배수로 보상됩니다.
    </div>
    ${topic.payout_multiplier > 1.2 ? 
      '<div class="text-red-400 mt-1">🔥 지금 보너스 보상 중!</div>' : ''
    }
  </div>
</div>
```

---

## 8. 모니터링 및 알림

### 8.1 경고 임계값

| 상황 | 임계값 | 알림 수준 |
|-----|--------|----------|
| 카테고리 선택률 표준편차 > 50% | 50% | Warning |
| 특정 카테고리 선택률 > 80% | 80% | Warning |
| 급증 감지 (300% 이상) | 300% | Critical |
| 배수 최소/최대 도달 | 0.5 / 2.0 | Info |
| 다양성 점수 < 60 | 60% | Warning |

### 8.2 웹훅 알림 (선택)

```python
# Slack/Discord 알림 예시
async def send_rebalance_alert(alert_type, data):
    """리밸런싱 관련 알림 전송"""
    webhook_url = get_webhook_url(alert_type)
    if not webhook_url:
        return
    
    message = {
        "text": f"🔔 보상 리밸런싱 알림",
        "blocks": [
            {
                "type": "header",
                "text": {"type": "plain_text", "text": data['title']}
            },
            {
                "type": "section",
                "text": {"type": "mrkdwn", "text": data['message']}
            }
        ]
    }
    
    await send_webhook(webhook_url, message)
```

---

## 9. 구현 순서

### 9.1 1단계: 데이터베이스 스키마
1. `topic_demand_stats` 테이블 생성
2. `category_demand_stats` 테이블 생성
3. `payout_rebalance_history` 테이블 생성
4. `payout_rebalance_settings` 테이블 생성
5. 마이그레이션 파일 작성

### 9.2 2단계: 백엔드 API
1. 보상 설정 관리 API
2. 수요 분석 API
3. 수동 보상 조정 API
4. 보상 조정 이력 API
5. 자동 리밸런싱 실행 API

### 9.3 3단계: 리밸런싱 서비스
1. `PayoutRebalancer` 클래스 구현
2. 배수 계산 알고리즘 구현
3. 다양성 메트릭 계산
4. 백그라운드 스케줄러 연동

### 9.4 4단계: 웹어드민 UI
1. 새로운 탭 추가
2. 자동 조정 설정 UI
3. 실시간 수요 분석 대시보드
4. 카테고리 상세 모달
5. 수동 보상 조정 모달
6. 보상 조정 이력 페이지

### 9.5 5단계: 사용자 노출
1. 추천 주제 카드에 배수 표시
2. 보상 배수 툴팁 추가
3. 배수 뱃지 애니메이션

### 9.6 6단계: 모니터링
1. 경고 임계값 설정
2. 알림 시스템 연동
3. 로그 및 이력 관리

---

## 10. 고려사항

### 10.1 성능
- 수요 통계 집계는 시간대별 배치로 처리
- 실시간 대시보드는 캐시된 데이터 사용 (5분 리프레시)
- 수동 조정 시 즉시 DB 업데이트 및 캐시 무효화

### 10.2 데이터 무결성
- 보상 조정 이력은 변경 불가능한 로그
- 수동 조정 시 사유 강제 입력
- 관리자별 권한 체크

### 10.3 사용자 경험
- 급격한 보상 변화 방지 (최대 변화율 제한)
- 사용자에게 변화 사유 투명하게 공개
- 테스트 환경에서 충분히 검증 후 적용

### 10.4 확장성
- 향후 다른 요인(주말, 공휴일, 시즌) 반영 가능
- 머신러닝 기반 수요 예측 모델 연동 가능
- A/B 테스트로 효과 검증

---

## 11. 부록: 데이터 예시

### 11.1 카테고리별 수요 분포 예시

```json
{
  "categories": [
    {
      "category_id": "cat-001",
      "category_name": "역사",
      "total_topics": 45,
      "pending_topics": 32,
      "selection_count": 28,
      "selection_rate": 87.5,
      "demand_score": 85,
      "current_multiplier": 0.65,
      "trend": "falling",
      "adjusted_payout": 6500
    },
    {
      "category_id": "cat-002",
      "category_name": "금융",
      "total_topics": 38,
      "pending_topics": 25,
      "selection_count": 22,
      "selection_rate": 88.0,
      "demand_score": 82,
      "current_multiplier": 0.70,
      "trend": "stable",
      "adjusted_payout": 7000
    },
    {
      "category_id": "cat-003",
      "category_name": "자연",
      "total_topics": 52,
      "pending_topics": 48,
      "selection_count": 3,
      "selection_rate": 6.25,
      "demand_score": 15,
      "current_multiplier": 1.8,
      "trend": "stable",
      "adjusted_payout": 18000
    }
  ]
}
```

---

## 12. 관련 문서

- [개인화 주제 추천 기능 기획서](./personalized_topic_recommendation_feature.md)
- [Supabase 스키마](../auth-web/supabase_schema.sql)
- [주제 큐 API](../auth-web/app/api/admin/topics-queue/route.ts)