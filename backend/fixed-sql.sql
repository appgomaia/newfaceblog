-- FaceBlog Database Fix Script - CORRECTED VERSION
-- Execute this in Supabase SQL Editor

-- 1. Add missing columns to users table (name is generated, so we skip it)
ALTER TABLE users ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'active';

-- 2. Update existing users to have status
UPDATE users SET status = 'active' WHERE status IS NULL;

-- 3. Create missing tables with proper structure

-- Quizzes table
CREATE TABLE IF NOT EXISTS quizzes (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    tenant_id UUID REFERENCES tenants(id),
    title TEXT NOT NULL,
    slug TEXT,
    description TEXT,
    questions JSONB NOT NULL DEFAULT '[]',
    points INTEGER DEFAULT 10,
    status TEXT DEFAULT 'active',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- User points table (for leaderboard)
CREATE TABLE IF NOT EXISTS user_points (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES users(id),
    tenant_id UUID REFERENCES tenants(id),
    total_points INTEGER DEFAULT 0,
    level INTEGER DEFAULT 1,
    badges JSONB DEFAULT '[]',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(user_id, tenant_id)
);

-- Rewards table
CREATE TABLE IF NOT EXISTS rewards (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    tenant_id UUID REFERENCES tenants(id),
    title TEXT NOT NULL,
    slug TEXT,
    description TEXT,
    points_required INTEGER NOT NULL,
    reward_type TEXT DEFAULT 'badge',
    reward_data JSONB DEFAULT '{}',
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Social integrations table
CREATE TABLE IF NOT EXISTS social_integrations (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    tenant_id UUID REFERENCES tenants(id),
    platform TEXT NOT NULL,
    slug TEXT,
    access_token TEXT,
    refresh_token TEXT,
    settings JSONB DEFAULT '{}',
    status TEXT DEFAULT 'active',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Quiz responses table
CREATE TABLE IF NOT EXISTS quiz_responses (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    quiz_id UUID REFERENCES quizzes(id),
    user_id UUID REFERENCES users(id),
    tenant_id UUID REFERENCES tenants(id),
    answers JSONB NOT NULL,
    score INTEGER DEFAULT 0,
    completed_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- User rewards junction table
CREATE TABLE IF NOT EXISTS user_rewards (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES users(id),
    reward_id UUID REFERENCES rewards(id),
    tenant_id UUID REFERENCES tenants(id),
    earned_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(user_id, reward_id)
);

-- 4. Insert sample data for testing (CORRECTED - no 'name' column)

-- Get demo tenant ID and insert sample data
DO $$
DECLARE
    demo_tenant_id UUID;
    sample_user_id UUID;
BEGIN
    SELECT id INTO demo_tenant_id FROM tenants WHERE slug = 'demo' LIMIT 1;
    
    IF demo_tenant_id IS NOT NULL THEN
        -- Insert sample quiz
        INSERT INTO quizzes (tenant_id, title, slug, description, questions, points)
        VALUES (
            demo_tenant_id,
            'React Knowledge Quiz',
            'react-knowledge-quiz',
            'Test your React skills',
            '[{"question": "What is JSX?", "options": ["JavaScript XML", "Java Syntax Extension", "JSON XML"], "correct": 0}]'::jsonb,
            50
        ) ON CONFLICT DO NOTHING;

        -- Insert sample reward
        INSERT INTO rewards (tenant_id, title, slug, description, points_required, reward_type)
        VALUES (
            demo_tenant_id,
            'React Master',
            'react-master',
            'Completed React quiz with perfect score',
            50,
            'badge'
        ) ON CONFLICT DO NOTHING;

        -- Insert sample social integration
        INSERT INTO social_integrations (tenant_id, platform, slug, settings, status)
        VALUES (
            demo_tenant_id,
            'facebook',
            'facebook',
            '{"auto_post": true, "page_id": "demo"}'::jsonb,
            'active'
        ) ON CONFLICT DO NOTHING;

        -- Insert sample user (including required first_name)
        INSERT INTO users (tenant_id, email, password_hash, first_name, last_name, status, role)
        VALUES (
            demo_tenant_id,
            'demo@example.com',
            '$2b$10$example.hash.for.testing',
            'Demo',
            'User',
            'active',
            'user'
        ) ON CONFLICT (email) DO NOTHING
        RETURNING id INTO sample_user_id;

        -- Insert user points for the sample user
        IF sample_user_id IS NOT NULL THEN
            INSERT INTO user_points (user_id, tenant_id, total_points, level)
            VALUES (sample_user_id, demo_tenant_id, 100, 2)
            ON CONFLICT (user_id, tenant_id) DO NOTHING;
        END IF;

    END IF;
END $$;

-- 5. Update slugs for existing records
UPDATE quizzes SET slug = LOWER(REPLACE(REPLACE(title, ' ', '-'), '''', '')) WHERE slug IS NULL;
UPDATE rewards SET slug = LOWER(REPLACE(REPLACE(title, ' ', '-'), '''', '')) WHERE slug IS NULL;
UPDATE social_integrations SET slug = platform WHERE slug IS NULL;

-- 6. Verify tables exist and show counts
SELECT 'users' as table_name, count(*) as record_count FROM users
UNION ALL
SELECT 'quizzes', count(*) FROM quizzes
UNION ALL
SELECT 'rewards', count(*) FROM rewards
UNION ALL
SELECT 'social_integrations', count(*) FROM social_integrations
UNION ALL
SELECT 'user_points', count(*) FROM user_points;
