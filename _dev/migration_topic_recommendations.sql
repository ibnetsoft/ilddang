-- =============================================================
-- Migration: Topic Recommendations System
-- 로컬 앱 추천 주제 기능을 위한 테이블 생성
-- =============================================================

-- 1. user_topic_recommendations: 사용자별 추천 주제 캐시
CREATE TABLE IF NOT EXISTS public.user_topic_recommendations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    employee_email TEXT,
    topic_queue_id INTEGER REFERENCES public.topics_queue(id) ON DELETE SET NULL,
    topic TEXT NOT NULL,
    language VARCHAR(5) DEFAULT 'ko',
    recommended_duration_minutes INT,
    estimated_payout INT,
    script_style TEXT DEFAULT 'default',
    image_style TEXT DEFAULT 'realistic',
    category_id INTEGER REFERENCES public.categories(id) ON DELETE SET NULL,
    category_name TEXT,
    payout_multiplier DECIMAL(4,2) DEFAULT 1.0,
    is_claimed BOOLEAN DEFAULT FALSE,
    claimed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    expires_at TIMESTAMPTZ DEFAULT NOW() + INTERVAL '7 days'
);

CREATE INDEX IF NOT EXISTS idx_user_topic_recommendations_user
    ON public.user_topic_recommendations(user_id, is_claimed, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_user_topic_recommendations_email
    ON public.user_topic_recommendations(employee_email, is_claimed, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_user_topic_recommendations_expires
    ON public.user_topic_recommendations(expires_at);

-- 2. user_recommendation_preferences: 사용자 선호도 저장
CREATE TABLE IF NOT EXISTS public.user_recommendation_preferences (
    user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    employee_email TEXT UNIQUE,
    preferred_duration_min INT DEFAULT 15,
    preferred_duration_max INT DEFAULT 30,
    preferred_languages TEXT[] DEFAULT ARRAY['ko'::text],
    preferred_category_ids INTEGER[],
    priority_categories INTEGER[],
    recently_claimed_topic_ids INTEGER[],
    recommendation_count INT DEFAULT 0,
    last_refreshed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_user_recommendation_preferences_email
    ON public.user_recommendation_preferences(employee_email);

-- 3. recommendation_refresh_log: 추천 생성 로그
CREATE TABLE IF NOT EXISTS public.recommendation_refresh_log (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    employee_email TEXT,
    recommendations_generated INT,
    generation_time_ms INT,
    algorithm_version TEXT DEFAULT 'v1.0',
    filter_duration TEXT,
    filter_language TEXT,
    filter_category TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_recommendation_refresh_log_user
    ON public.recommendation_refresh_log(user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_recommendation_refresh_log_email
    ON public.recommendation_refresh_log(employee_email, created_at DESC);

-- RLS (Row Level Security) 정책 설정
ALTER TABLE public.user_topic_recommendations ENABLE ROW LEVEL SECURITY;

-- 사용자는 자신의 추천만 읽기/쓰기 가능
DROP POLICY IF EXISTS "user_topic_recommendations_self_read" ON public.user_topic_recommendations;
CREATE POLICY "user_topic_recommendations_self_read" ON public.user_topic_recommendations
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "user_topic_recommendations_self_write" ON public.user_topic_recommendations;
CREATE POLICY "user_topic_recommendations_self_write" ON public.user_topic_recommendations
    FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "user_topic_recommendations_self_update" ON public.user_topic_recommendations;
CREATE POLICY "user_topic_recommendations_self_update" ON public.user_topic_recommendations
    FOR UPDATE USING (auth.uid() = user_id);

-- Service role(어드민 백엔드)은 RLS bypass 가능

ALTER TABLE public.user_recommendation_preferences ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "user_recommendation_preferences_self_read" ON public.user_recommendation_preferences;
CREATE POLICY "user_recommendation_preferences_self_read" ON public.user_recommendation_preferences
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "user_recommendation_preferences_self_write" ON public.user_recommendation_preferences;
CREATE POLICY "user_recommendation_preferences_self_write" ON public.user_recommendation_preferences
    FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "user_recommendation_preferences_self_update" ON public.user_recommendation_preferences;
CREATE POLICY "user_recommendation_preferences_self_update" ON public.user_recommendation_preferences
    FOR UPDATE USING (auth.uid() = user_id);

-- 만료된 추천 정리 함수 (주기적 실행용)
CREATE OR REPLACE FUNCTION public.clean_expired_recommendations()
RETURNS INT AS $$
DECLARE
    deleted_count INT;
BEGIN
    DELETE FROM public.user_topic_recommendations
    WHERE expires_at < NOW();

    GET DIAGNOSTICS deleted_count = ROW_COUNT;

    RETURN deleted_count;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;