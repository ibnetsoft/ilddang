-- =============================================================
-- Migration: Payout Rebalancing System
-- 다이내믹 보상 리밸런싱 시스템을 위한 테이블 생성
-- =============================================================

-- 1. payout_demand_analytics: 카테고리별 수요 통계
CREATE TABLE IF NOT EXISTS public.payout_demand_analytics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id INTEGER REFERENCES public.categories(id) ON DELETE SET NULL,
    category_name TEXT,
    language VARCHAR(5) DEFAULT 'ko',
    period_start TIMESTAMPTZ NOT NULL,
    period_end TIMESTAMPTZ NOT NULL,
    period_type TEXT DEFAULT 'daily' CHECK (period_type IN ('hourly', 'daily', 'weekly')),
    total_topics_available INT DEFAULT 0,
    total_topics_claimed INT DEFAULT 0,
    claim_rate DECIMAL(5,2),
    avg_completion_hours DECIMAL(10,2),
    avg_payout INT,
    current_multiplier DECIMAL(5,2) DEFAULT 1.0,
    recommended_multiplier DECIMAL(5,2) DEFAULT 1.0,
    priority_score INT DEFAULT 0,
    trend TEXT DEFAULT 'stable' CHECK (trend IN ('rising', 'falling', 'stable', 'spiking', 'plummeting')),
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_payout_demand_analytics_period
    ON public.payout_demand_analytics(period_start, period_end);

CREATE INDEX IF NOT EXISTS idx_payout_demand_analytics_category
    ON public.payout_demand_analytics(category_id, period_start DESC);

CREATE INDEX IF NOT EXISTS idx_payout_demand_analytics_type
    ON public.payout_demand_analytics(period_type, period_start DESC);

-- 2. payout_adjustment_history: 조정 이력
CREATE TABLE IF NOT EXISTS public.payout_adjustment_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id INTEGER REFERENCES public.categories(id) ON DELETE SET NULL,
    category_name TEXT,
    language VARCHAR(5) DEFAULT 'ko',
    adjustment_type TEXT NOT NULL CHECK (adjustment_type IN ('manual', 'auto_rebalance', 'policy_change', 'threshold_exceeded')),
    old_multiplier DECIMAL(5,2),
    new_multiplier DECIMAL(5,2),
    adjustment_percent DECIMAL(5,2),
    reason TEXT,
    adjusted_by TEXT,
    adjustment_source TEXT DEFAULT 'system' CHECK (adjustment_source IN ('system', 'admin')),
    trigger_type TEXT CHECK (trigger_type IN ('scheduled', 'manual', 'threshold', 'anomaly')),
    trigger_value DECIMAL(10,2),
    threshold_value DECIMAL(10,2),
    demand_snapshot JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_payout_adjustment_history_category
    ON public.payout_adjustment_history(category_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_payout_adjustment_history_type
    ON public.payout_adjustment_history(adjustment_type, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_payout_adjustment_history_created
    ON public.payout_adjustment_history(created_at DESC);

-- 3. payout_rebalancing_settings: 리밸런싱 설정
CREATE TABLE IF NOT EXISTS public.payout_rebalancing_settings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    enabled BOOLEAN DEFAULT TRUE,
    rebalance_interval_hours INT DEFAULT 6,
    min_multiplier DECIMAL(5,2) DEFAULT 0.5,
    max_multiplier DECIMAL(5,2) DEFAULT 2.0,
    claim_rate_threshold_low DECIMAL(5,2) DEFAULT 10.0,
    claim_rate_threshold_high DECIMAL(5,2) DEFAULT 50.0,
    completion_hours_threshold INT DEFAULT 72,
    priority_category_boost DECIMAL(5,2) DEFAULT 1.2,
    adjustment_intensity TEXT DEFAULT 'medium' CHECK (adjustment_intensity IN ('low', 'medium', 'high')),
    auto_apply_adjustments BOOLEAN DEFAULT FALSE,
    spike_detection_enabled BOOLEAN DEFAULT TRUE,
    spike_threshold_percent DECIMAL(5,2) DEFAULT 200.0,
    category_diversity_enabled BOOLEAN DEFAULT TRUE,
    category_diversity_target DECIMAL(5,2) DEFAULT 80.0,
    last_rebalance_at TIMESTAMPTZ,
    next_rebalance_at TIMESTAMPTZ,
    last_analysis_at TIMESTAMPTZ,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 기본 설정 삽입
INSERT INTO public.payout_rebalancing_settings (enabled, rebalance_interval_hours)
VALUES (TRUE, 6)
ON CONFLICT DO NOTHING;

-- 4. category_priority_boosts: 카테고리 우선순위 부스트
CREATE TABLE IF NOT EXISTS public.category_priority_boosts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id INTEGER REFERENCES public.categories(id) ON DELETE CASCADE,
    category_name TEXT,
    boost_multiplier DECIMAL(5,2) DEFAULT 1.0,
    reason TEXT,
    expires_at TIMESTAMPTZ,
    created_by TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_category_priority_boosts_category
    ON public.category_priority_boosts(category_id);

CREATE INDEX IF NOT EXISTS idx_category_priority_boosts_expires
    ON public.category_priority_boosts(expires_at)
    WHERE expires_at IS NOT NULL;

-- 5. topic_demand_stats: 주제별 수요 통계 (상세)
CREATE TABLE IF NOT EXISTS public.topic_demand_stats (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    topic_id INTEGER REFERENCES public.topics_queue(id) ON DELETE CASCADE,
    category_id INTEGER REFERENCES public.categories(id) ON DELETE SET NULL,
    period_start TIMESTAMPTZ NOT NULL,
    period_end TIMESTAMPTZ NOT NULL,
    period_type TEXT DEFAULT 'daily' CHECK (period_type IN ('hourly', 'daily', 'weekly')),
    selection_count INT DEFAULT 0,
    claim_count INT DEFAULT 0,
    completion_count INT DEFAULT 0,
    selection_rate DECIMAL(5,2) DEFAULT 0,
    demand_score DECIMAL(5,2) DEFAULT 0,
    base_payout INT DEFAULT 0,
    payout_multiplier DECIMAL(5,2) DEFAULT 1.0,
    adjusted_payout INT DEFAULT 0,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_topic_demand_stats_topic
    ON public.topic_demand_stats(topic_id, period_start DESC);

CREATE INDEX IF NOT EXISTS idx_topic_demand_stats_category
    ON public.topic_demand_stats(category_id, period_start DESC);

-- RLS 정책 (관리자 전용 접근)
ALTER TABLE public.payout_demand_analytics ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "payout_demand_analytics_admin_read" ON public.payout_demand_analytics;
CREATE POLICY "payout_demand_analytics_admin_read" ON public.payout_demand_analytics
    FOR SELECT USING (auth.jwt() ->> 'role' = 'service_role');

ALTER TABLE public.payout_adjustment_history ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "payout_adjustment_history_admin_read" ON public.payout_adjustment_history;
CREATE POLICY "payout_adjustment_history_admin_read" ON public.payout_adjustment_history
    FOR SELECT USING (auth.jwt() ->> 'role' = 'service_role');

DROP POLICY IF EXISTS "payout_adjustment_history_admin_write" ON public.payout_adjustment_history;
CREATE POLICY "payout_adjustment_history_admin_write" ON public.payout_adjustment_history
    FOR INSERT WITH CHECK (auth.jwt() ->> 'role' = 'service_role');

ALTER TABLE public.payout_rebalancing_settings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "payout_rebalancing_settings_admin_read" ON public.payout_rebalancing_settings;
CREATE POLICY "payout_rebalancing_settings_admin_read" ON public.payout_rebalancing_settings
    FOR SELECT USING (auth.jwt() ->> 'role' = 'service_role');

DROP POLICY IF EXISTS "payout_rebalancing_settings_admin_write" ON public.payout_rebalancing_settings;
CREATE POLICY "payout_rebalancing_settings_admin_write" ON public.payout_rebalancing_settings
    FOR ALL USING (auth.jwt() ->> 'role' = 'service_role');

ALTER TABLE public.category_priority_boosts ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "category_priority_boosts_admin_read" ON public.category_priority_boosts;
CREATE POLICY "category_priority_boosts_admin_read" ON public.category_priority_boosts
    FOR SELECT USING (auth.jwt() ->> 'role' = 'service_role');

DROP POLICY IF EXISTS "category_priority_boosts_admin_write" ON public.category_priority_boosts;
CREATE POLICY "category_priority_boosts_admin_write" ON public.category_priority_boosts
    FOR ALL USING (auth.jwt() ->> 'role' = 'service_role');

ALTER TABLE public.topic_demand_stats ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "topic_demand_stats_admin_read" ON public.topic_demand_stats;
CREATE POLICY "topic_demand_stats_admin_read" ON public.topic_demand_stats
    FOR SELECT USING (auth.jwt() ->> 'role' = 'service_role');

DROP POLICY IF EXISTS "topic_demand_stats_admin_write" ON public.topic_demand_stats;
CREATE POLICY "topic_demand_stats_admin_write" ON public.topic_demand_stats
    FOR ALL USING (auth.jwt() ->> 'role' = 'service_role');

-- 수요 분석 함수
CREATE OR REPLACE FUNCTION public.calculate_demand_diversity(analytics_array JSONB)
RETURNS TABLE (
    stddev_rate DECIMAL(5,2),
    mean_rate DECIMAL(5,2),
    min_rate DECIMAL(5,2),
    max_rate DECIMAL(5,2),
    range_rate DECIMAL(5,2),
    diversity_score DECIMAL(5,2)
) AS $$
BEGIN
    RETURN QUERY
    WITH rates AS (
        SELECT (elem->>'claim_rate')::DECIMAL(5,2) AS rate
        FROM jsonb_array_elements(analytics_array) AS elem
    )
    SELECT
        COALESCE(stddev(rate), 0) AS stddev_rate,
        COALESCE(avg(rate), 0) AS mean_rate,
        COALESCE(min(rate), 0) AS min_rate,
        COALESCE(max(rate), 0) AS max_rate,
        COALESCE(max(rate) - min(rate), 0) AS range_rate,
        CASE
            WHEN COALESCE(stddev(rate), 0) = 0 THEN 100
            ELSE GREATEST(0, LEAST(100, 100 - (stddev(rate) * 2)))
        END AS diversity_score
    FROM rates;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 보상 배수 계산 함수
CREATE OR REPLACE FUNCTION public.calculate_payout_multiplier(
    claim_rate DECIMAL(5,2),
    priority_score INT,
    current_multiplier DECIMAL(5,2),
    min_mult DECIMAL(5,2),
    max_mult DECIMAL(5,2)
)
RETURNS DECIMAL(5,2) AS $$
DECLARE
    new_multiplier DECIMAL(5,2);
BEGIN
    new_multiplier := 1.0;

    -- 청구율 기반 조정
    IF claim_rate < 10 THEN
        new_multiplier := 1.5;  -- 저수요: 높은 배수
    ELSIF claim_rate < 30 THEN
        new_multiplier := 1.2;
    ELSIF claim_rate > 50 THEN
        new_multiplier := 0.9;  -- 고수요: 낮은 배수
    ELSIF claim_rate > 80 THEN
        new_multiplier := 0.7;  -- 과수요: 더 낮은 배수
    END IF;

    -- 우선순위 점수 기반 조정
    IF priority_score > 70 THEN
        new_multiplier := new_multiplier * 1.2;
    ELSIF priority_score > 50 THEN
        new_multiplier := new_multiplier * 1.1;
    END IF;

    -- 범위 제한
    new_multiplier := GREATEST(min_mult, LEAST(max_mult, new_multiplier));

    -- 부드러운 조정 (최대 20% 변화)
    IF current_multiplier > 0 THEN
        new_multiplier := current_multiplier + (new_multiplier - current_multiplier) * 0.2;
        new_multiplier := GREATEST(min_mult, LEAST(max_mult, new_multiplier));
    END IF;

    RETURN ROUND(new_multiplier, 2);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;