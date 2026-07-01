-- =============================================================
-- Migration: Shorts Videos Table
-- 숏폼 비디오 생성 관리 테이블 생성
-- =============================================================

-- 숏폼 비디오 테이블 생성
CREATE TABLE IF NOT EXISTS shorts_videos (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    short_index INTEGER DEFAULT 0,
    short_title TEXT,
    hook TEXT,
    script TEXT,
    video_style TEXT DEFAULT 'vlog',
    avatar_style TEXT DEFAULT 'default',
    project_id INTEGER,
    topview_task_id TEXT,
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'processing', 'completed', 'failed')),
    video_url TEXT,
    thumbnail_url TEXT,
    error_message TEXT,
    meta_data TEXT, -- JSON 형식의 추가 데이터
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 인덱스 생성
CREATE INDEX IF NOT EXISTS idx_shorts_videos_project ON shorts_videos(project_id);
CREATE INDEX IF NOT EXISTS idx_shorts_videos_status ON shorts_videos(status);
CREATE INDEX IF NOT EXISTS idx_shorts_videos_created ON shorts_videos(created_at DESC);

-- 기존 커머스 비디오 테이블이 있는지 확인 후 없으면 생성
-- (이미 존재한다면 무시)
CREATE TABLE IF NOT EXISTS commerce_videos (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    product_url TEXT,
    product_name TEXT,
    product_price TEXT,
    product_description TEXT,
    product_images TEXT, -- JSON 배열
    style_preset TEXT DEFAULT 'electronics',
    model_type TEXT,
    background_type TEXT,
    music_type TEXT,
    message TEXT,
    cta TEXT DEFAULT 'buy_now',
    project_id INTEGER,
    topview_task_id TEXT,
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'processing', 'completed', 'failed')),
    video_url TEXT,
    thumbnail_url TEXT,
    error_message TEXT,
    meta_data TEXT, -- JSON 형식의 추가 데이터
    engine TEXT DEFAULT 'topview',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 커머스 비디오 인덱스
CREATE INDEX IF NOT EXISTS idx_commerce_videos_project ON commerce_videos(project_id);
CREATE INDEX IF NOT EXISTS idx_commerce_videos_status ON commerce_videos(status);
CREATE INDEX IF NOT EXISTS idx_commerce_videos_created ON commerce_videos(created_at DESC);