-- =============================================================
-- Migration: Membership & Tiered Access Control
-- =============================================================

CREATE TABLE IF NOT EXISTS memberships (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_email TEXT NOT NULL UNIQUE,
    tier TEXT NOT NULL DEFAULT 'free',
    status TEXT DEFAULT 'active',
    start_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    end_date TIMESTAMP,
    auto_renew BOOLEAN DEFAULT 0,
    subscription_id TEXT,
    payment_provider TEXT DEFAULT 'stripe',
    cancel_at_date TIMESTAMP,
    metadata TEXT DEFAULT '{}',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS user_credits (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_email TEXT NOT NULL,
    credits_remaining INTEGER DEFAULT 0,
    credits_total INTEGER DEFAULT 0,
    tier TEXT DEFAULT 'free',
    reset_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    subscription_id TEXT,
    usage_history TEXT DEFAULT '[]',
    metadata TEXT DEFAULT '{}',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_email, reset_date)
);

CREATE TABLE IF NOT EXISTS usage_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_email TEXT NOT NULL,
    action_type TEXT NOT NULL,
    content_type TEXT DEFAULT 'shorts',
    resource_type TEXT NOT NULL,
    amount INTEGER DEFAULT 1,
    project_id INTEGER,
    video_id INTEGER,
    topview_task_id TEXT,
    tier TEXT DEFAULT 'free',
    status TEXT DEFAULT 'completed',
    metadata TEXT DEFAULT '{}',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS menu_access_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_email TEXT,
    accessed_endpoint TEXT,
    tier_at_access TEXT,
    access_granted BOOLEAN,
    ip_address TEXT,
    user_agent TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS tier_permissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tier TEXT NOT NULL,
    feature_name TEXT NOT NULL,
    access_level TEXT DEFAULT 'denied',
    limits TEXT DEFAULT '{}',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(tier, feature_name)
);

INSERT INTO tier_permissions (tier, feature_name, access_level, limits) VALUES
('free', 'shorts_content', 'denied', '{"generate_limit": 0, "view_limit": 10}'),
('free', 'commerce_content', 'denied', '{"generate_limit": 0, "view_limit": 5}'),
('free', 'music_content', 'limited', '{"generate_limit": 3, "view_limit": 10}'),
('free', 'longform_content', 'limited', '{"generate_limit": 5, "view_limit": 10}'),
('free', 'youtube_upload', 'denied', '{"upload_limit": 0}'),
('free', 'topview_render', 'denied', '{"render_limit": 0}'),
('free', 'google_drive_upload', 'denied', '{"upload_limit": 0}'),
('free', 'export_subtitle', 'limited', '{"export_limit": 5}'),
('pro', 'shorts_content', 'limited', '{"generate_limit": 50, "view_limit": 100}'),
('pro', 'commerce_content', 'limited', '{"generate_limit": 20, "view_limit": 50}'),
('pro', 'music_content', 'full', '{"generate_limit": 100, "view_limit": 500}'),
('pro', 'longform_content', 'full', '{"generate_limit": 50, "view_limit": 200}'),
('pro', 'youtube_upload', 'limited', '{"upload_limit": 10}'),
('pro', 'topview_render', 'limited', '{"render_limit": 10}'),
('pro', 'google_drive_upload', 'limited', '{"upload_limit": 20}'),
('pro', 'export_subtitle', 'full', '{"export_limit": 100}'),
('enterprise', 'shorts_content', 'full', '{"generate_limit": "unlimited", "view_limit": "unlimited"}'),
('enterprise', 'commerce_content', 'full', '{"generate_limit": "unlimited", "view_limit": "unlimited"}'),
('enterprise', 'music_content', 'full', '{"generate_limit": "unlimited", "view_limit": "unlimited"}'),
('enterprise', 'longform_content', 'full', '{"generate_limit": "unlimited", "view_limit": "unlimited"}'),
('enterprise', 'youtube_upload', 'full', '{"upload_limit": "unlimited"}'),
('enterprise', 'topview_render', 'full', '{"render_limit": "unlimited"}'),
('enterprise', 'google_drive_upload', 'full', '{"upload_limit": "unlimited"}'),
('enterprise', 'export_subtitle', 'full', '{"export_limit": "unlimited"}')
ON CONFLICT(tier, feature_name) DO UPDATE SET
    access_level = EXCLUDED.access_level,
    limits = EXCLUDED.limits;

CREATE INDEX IF NOT EXISTS idx_memberships_user_email ON memberships(user_email);
CREATE INDEX IF NOT EXISTS idx_memberships_tier ON memberships(tier);
CREATE INDEX IF NOT EXISTS idx_memberships_status ON memberships(status);
CREATE INDEX IF NOT EXISTS idx_user_credits_user_email ON user_credits(user_email);
CREATE INDEX IF NOT EXISTS idx_user_credits_tier ON user_credits(tier);
CREATE INDEX IF NOT EXISTS idx_usage_logs_user_email ON usage_logs(user_email);
CREATE INDEX IF NOT EXISTS idx_usage_logs_action_type ON usage_logs(action_type);
CREATE INDEX IF NOT EXISTS idx_usage_logs_content_type ON usage_logs(content_type);
CREATE INDEX IF NOT EXISTS idx_usage_logs_created_at ON usage_logs(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_tier_permissions_tier ON tier_permissions(tier);
CREATE INDEX IF NOT EXISTS idx_tier_permissions_feature ON tier_permissions(feature_name);