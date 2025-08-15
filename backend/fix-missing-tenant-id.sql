-- =====================================================
-- FIX MISSING TENANT_ID FIELDS
-- =====================================================

-- First, let's check what tables exist
-- Query to see all current tables
SELECT table_name, column_name, data_type 
FROM information_schema.columns 
WHERE table_schema = 'public' 
ORDER BY table_name, ordinal_position;

-- 1. Create article_tags table if it doesn't exist
CREATE TABLE IF NOT EXISTS public.article_tags (
    article_id UUID NOT NULL REFERENCES public.articles(id) ON DELETE CASCADE,
    tag_id UUID NOT NULL REFERENCES public.tags(id) ON DELETE CASCADE,
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    PRIMARY KEY (article_id, tag_id)
);

-- If table exists but missing tenant_id, add it
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'article_tags' AND table_schema = 'public') THEN
        -- Add tenant_id column if it doesn't exist
        IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'article_tags' AND column_name = 'tenant_id' AND table_schema = 'public') THEN
            ALTER TABLE public.article_tags ADD COLUMN tenant_id UUID REFERENCES public.tenants(id) ON DELETE CASCADE;
        END IF;
        
        -- Update existing records to inherit tenant_id from articles
        UPDATE public.article_tags 
        SET tenant_id = (
            SELECT a.tenant_id 
            FROM public.articles a 
            WHERE a.id = article_tags.article_id
        )
        WHERE tenant_id IS NULL;
        
        -- Make tenant_id NOT NULL after updating existing data
        ALTER TABLE public.article_tags ALTER COLUMN tenant_id SET NOT NULL;
    END IF;
END $$;

-- Create index for performance
CREATE INDEX IF NOT EXISTS idx_article_tags_tenant ON public.article_tags(tenant_id);

-- =====================================================
-- 2. CREATE MISSING GAMIFICATION TABLES WITH TENANT_ID
-- =====================================================

-- Quizzes table
CREATE TABLE IF NOT EXISTS public.quizzes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    article_id UUID REFERENCES public.articles(id) ON DELETE CASCADE,
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'draft')),
    points_reward INTEGER DEFAULT 10,
    time_limit INTEGER, -- in seconds
    questions JSONB DEFAULT '[]'::jsonb,
    created_by UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Quiz Questions table
CREATE TABLE IF NOT EXISTS public.quiz_questions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    quiz_id UUID NOT NULL REFERENCES public.quizzes(id) ON DELETE CASCADE,
    question TEXT NOT NULL,
    question_type VARCHAR(20) DEFAULT 'multiple_choice' CHECK (question_type IN ('multiple_choice', 'true_false', 'text')),
    options JSONB, -- Array of options for multiple choice
    correct_answer TEXT NOT NULL,
    points INTEGER DEFAULT 1,
    order_index INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- User Points table
CREATE TABLE IF NOT EXISTS public.user_points (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    user_email VARCHAR(255) NOT NULL, -- Using email for anonymous users
    user_name VARCHAR(255),
    total_points INTEGER DEFAULT 0,
    level INTEGER DEFAULT 1,
    source VARCHAR(50) NOT NULL, -- 'quiz', 'reading', 'comment', etc.
    source_id UUID, -- ID of quiz, article, etc.
    points_earned INTEGER DEFAULT 0,
    earned_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Rewards table
CREATE TABLE IF NOT EXISTS public.rewards (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    points_required INTEGER NOT NULL,
    reward_type VARCHAR(50) DEFAULT 'badge' CHECK (reward_type IN ('badge', 'discount', 'content', 'physical')),
    reward_data JSONB DEFAULT '{}'::jsonb,
    max_claims INTEGER, -- NULL for unlimited
    current_claims INTEGER DEFAULT 0,
    is_active BOOLEAN DEFAULT true,
    expires_at TIMESTAMP WITH TIME ZONE,
    created_by UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Social Integrations table
CREATE TABLE IF NOT EXISTS public.social_integrations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    platform VARCHAR(50) NOT NULL CHECK (platform IN ('facebook', 'twitter', 'instagram', 'linkedin', 'youtube', 'tiktok')),
    platform_user_id VARCHAR(255) NOT NULL,
    platform_username VARCHAR(255),
    access_token TEXT,
    refresh_token TEXT,
    token_expires_at TIMESTAMP WITH TIME ZONE,
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'error')),
    settings JSONB DEFAULT '{}'::jsonb,
    last_sync_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(tenant_id, platform, platform_user_id)
);

-- =====================================================
-- 3. CREATE INDEXES FOR PERFORMANCE
-- =====================================================

CREATE INDEX IF NOT EXISTS idx_quizzes_tenant ON public.quizzes(tenant_id);
CREATE INDEX IF NOT EXISTS idx_quizzes_article ON public.quizzes(article_id);
CREATE INDEX IF NOT EXISTS idx_quizzes_status ON public.quizzes(status);

CREATE INDEX IF NOT EXISTS idx_quiz_questions_tenant ON public.quiz_questions(tenant_id);
CREATE INDEX IF NOT EXISTS idx_quiz_questions_quiz ON public.quiz_questions(quiz_id);

CREATE INDEX IF NOT EXISTS idx_user_points_tenant ON public.user_points(tenant_id);
CREATE INDEX IF NOT EXISTS idx_user_points_email ON public.user_points(user_email);
CREATE INDEX IF NOT EXISTS idx_user_points_source ON public.user_points(source, source_id);

CREATE INDEX IF NOT EXISTS idx_rewards_tenant ON public.rewards(tenant_id);
CREATE INDEX IF NOT EXISTS idx_rewards_points ON public.rewards(points_required);
CREATE INDEX IF NOT EXISTS idx_rewards_active ON public.rewards(is_active);

CREATE INDEX IF NOT EXISTS idx_social_integrations_tenant ON public.social_integrations(tenant_id);
CREATE INDEX IF NOT EXISTS idx_social_integrations_platform ON public.social_integrations(platform);
CREATE INDEX IF NOT EXISTS idx_social_integrations_status ON public.social_integrations(status);

-- =====================================================
-- 4. CREATE TRIGGERS FOR UPDATED_AT
-- =====================================================

CREATE TRIGGER update_quizzes_updated_at
    BEFORE UPDATE ON public.quizzes
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_user_points_updated_at
    BEFORE UPDATE ON public.user_points
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_rewards_updated_at
    BEFORE UPDATE ON public.rewards
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_social_integrations_updated_at
    BEFORE UPDATE ON public.social_integrations
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- =====================================================
-- 5. VERIFICATION QUERY
-- =====================================================

-- Query to verify all tables have tenant_id
SELECT 
    table_name,
    CASE 
        WHEN EXISTS (
            SELECT 1 FROM information_schema.columns 
            WHERE table_schema = 'public' 
            AND table_name = t.table_name 
            AND column_name = 'tenant_id'
        ) THEN '✅ HAS tenant_id'
        ELSE '❌ MISSING tenant_id'
    END as tenant_id_status
FROM information_schema.tables t
WHERE t.table_schema = 'public' 
AND t.table_type = 'BASE TABLE'
AND t.table_name NOT IN ('tenants') -- Exclude master tenant table
ORDER BY table_name;
