-- =====================================================
-- FACEBLOG MULTI-TENANT SCHEMA SETUP
-- =====================================================

-- Enable Row Level Security globally
ALTER DATABASE postgres SET row_security = on;

-- =====================================================
-- 1. MASTER SCHEMA (public) - Tenant Management
-- =====================================================

-- Tenants table (master control)
CREATE TABLE IF NOT EXISTS public.tenants (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name VARCHAR(255) NOT NULL,
  slug VARCHAR(100) UNIQUE NOT NULL,
  subdomain VARCHAR(100) UNIQUE NOT NULL,
  domain VARCHAR(255),
  schema_name VARCHAR(63) NOT NULL UNIQUE, -- PostgreSQL schema name limit
  api_key VARCHAR(255) UNIQUE NOT NULL,
  api_secret VARCHAR(255) NOT NULL,
  plan VARCHAR(50) DEFAULT 'free' CHECK (plan IN ('free', 'starter', 'pro', 'enterprise')),
  status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'suspended')),
  settings JSONB DEFAULT '{}',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- API Keys table for granular access control
CREATE TABLE IF NOT EXISTS public.api_keys (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  key_name VARCHAR(100) NOT NULL,
  api_key VARCHAR(255) UNIQUE NOT NULL,
  permissions JSONB DEFAULT '[]', -- ['read', 'write', 'admin']
  rate_limit INTEGER DEFAULT 1000, -- requests per hour
  last_used_at TIMESTAMP WITH TIME ZONE,
  expires_at TIMESTAMP WITH TIME ZONE,
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(tenant_id, key_name)
);

-- Usage tracking for rate limiting
CREATE TABLE IF NOT EXISTS public.api_usage (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  api_key_id UUID NOT NULL REFERENCES public.api_keys(id) ON DELETE CASCADE,
  endpoint VARCHAR(255) NOT NULL,
  method VARCHAR(10) NOT NULL,
  requests_count INTEGER DEFAULT 1,
  hour_bucket TIMESTAMP WITH TIME ZONE NOT NULL, -- Truncated to hour
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(api_key_id, endpoint, method, hour_bucket)
);

-- =====================================================
-- 2. TENANT SCHEMA TEMPLATE FUNCTIONS
-- =====================================================

-- Function to create a new tenant schema
CREATE OR REPLACE FUNCTION create_tenant_schema(tenant_slug TEXT, schema_name TEXT)
RETURNS BOOLEAN AS $$
DECLARE
  sql_command TEXT;
BEGIN
  -- Create the schema
  sql_command := format('CREATE SCHEMA IF NOT EXISTS %I', schema_name);
  EXECUTE sql_command;
  
  -- Set search path for this session
  sql_command := format('SET search_path TO %I, public', schema_name);
  EXECUTE sql_command;
  
  -- Create tenant-specific tables
  
  -- Users table (tenant-specific)
  sql_command := format('
    CREATE TABLE %I.users (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      email VARCHAR(255) UNIQUE NOT NULL,
      name VARCHAR(255) NOT NULL,
      role VARCHAR(50) DEFAULT ''author'' CHECK (role IN (''admin'', ''editor'', ''author'', ''subscriber'')),
      avatar_url TEXT,
      bio TEXT,
      password_hash VARCHAR(255),
      status VARCHAR(20) DEFAULT ''active'' CHECK (status IN (''active'', ''inactive'', ''suspended'')),
      last_login_at TIMESTAMP WITH TIME ZONE,
      created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
      updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
    )', schema_name);
  EXECUTE sql_command;
  
  -- Categories table
  sql_command := format('
    CREATE TABLE %I.categories (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      name VARCHAR(255) NOT NULL,
      slug VARCHAR(255) UNIQUE NOT NULL,
      description TEXT,
      color VARCHAR(7) DEFAULT ''#3B82F6'',
      parent_id UUID REFERENCES %I.categories(id) ON DELETE SET NULL,
      sort_order INTEGER DEFAULT 0,
      is_active BOOLEAN DEFAULT true,
      created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
      updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
    )', schema_name, schema_name);
  EXECUTE sql_command;
  
  -- Tags table
  sql_command := format('
    CREATE TABLE %I.tags (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      name VARCHAR(100) NOT NULL,
      slug VARCHAR(100) UNIQUE NOT NULL,
      color VARCHAR(7) DEFAULT ''#6B7280'',
      description TEXT,
      article_count INTEGER DEFAULT 0,
      created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
      updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
    )', schema_name);
  EXECUTE sql_command;
  
  -- Articles table
  sql_command := format('
    CREATE TABLE %I.articles (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      title VARCHAR(500) NOT NULL,
      slug VARCHAR(500) UNIQUE NOT NULL,
      content TEXT,
      excerpt TEXT,
      featured_image_url TEXT,
      author_id UUID NOT NULL REFERENCES %I.users(id) ON DELETE CASCADE,
      category_id UUID REFERENCES %I.categories(id) ON DELETE SET NULL,
      status VARCHAR(20) DEFAULT ''draft'' CHECK (status IN (''draft'', ''published'', ''archived'')),
      published_at TIMESTAMP WITH TIME ZONE,
      scheduled_at TIMESTAMP WITH TIME ZONE,
      meta_title VARCHAR(255),
      meta_description TEXT,
      meta_keywords TEXT,
      view_count INTEGER DEFAULT 0,
      like_count INTEGER DEFAULT 0,
      comment_count INTEGER DEFAULT 0,
      reading_time INTEGER DEFAULT 0, -- in minutes
      is_featured BOOLEAN DEFAULT false,
      created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
      updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
    )', schema_name, schema_name, schema_name);
  EXECUTE sql_command;
  
  -- Article Tags junction table
  sql_command := format('
    CREATE TABLE %I.article_tags (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      article_id UUID NOT NULL REFERENCES %I.articles(id) ON DELETE CASCADE,
      tag_id UUID NOT NULL REFERENCES %I.tags(id) ON DELETE CASCADE,
      created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
      UNIQUE(article_id, tag_id)
    )', schema_name, schema_name, schema_name);
  EXECUTE sql_command;
  
  -- Comments table
  sql_command := format('
    CREATE TABLE %I.comments (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      article_id UUID NOT NULL REFERENCES %I.articles(id) ON DELETE CASCADE,
      parent_id UUID REFERENCES %I.comments(id) ON DELETE CASCADE,
      author_name VARCHAR(255) NOT NULL,
      author_email VARCHAR(255) NOT NULL,
      author_url TEXT,
      content TEXT NOT NULL,
      status VARCHAR(20) DEFAULT ''pending'' CHECK (status IN (''pending'', ''approved'', ''rejected'', ''spam'')),
      ip_address INET,
      user_agent TEXT,
      created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
      updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
    )', schema_name, schema_name, schema_name);
  EXECUTE sql_command;
  
  -- Media table
  sql_command := format('
    CREATE TABLE %I.media (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      filename VARCHAR(255) NOT NULL,
      original_name VARCHAR(255) NOT NULL,
      mime_type VARCHAR(100) NOT NULL,
      file_size INTEGER NOT NULL,
      file_path TEXT NOT NULL,
      url TEXT NOT NULL,
      alt_text TEXT,
      caption TEXT,
      width INTEGER,
      height INTEGER,
      uploaded_by UUID REFERENCES %I.users(id) ON DELETE SET NULL,
      created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
    )', schema_name, schema_name);
  EXECUTE sql_command;
  
  -- Gamification: Quizzes
  sql_command := format('
    CREATE TABLE %I.quizzes (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      title VARCHAR(255) NOT NULL,
      description TEXT,
      article_id UUID REFERENCES %I.articles(id) ON DELETE CASCADE,
      status VARCHAR(20) DEFAULT ''active'' CHECK (status IN (''active'', ''inactive'', ''draft'')),
      points_reward INTEGER DEFAULT 10,
      time_limit INTEGER, -- in seconds
      created_by UUID NOT NULL REFERENCES %I.users(id) ON DELETE CASCADE,
      created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
      updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
    )', schema_name, schema_name, schema_name);
  EXECUTE sql_command;
  
  -- Quiz Questions
  sql_command := format('
    CREATE TABLE %I.quiz_questions (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      quiz_id UUID NOT NULL REFERENCES %I.quizzes(id) ON DELETE CASCADE,
      question TEXT NOT NULL,
      question_type VARCHAR(20) DEFAULT ''multiple_choice'' CHECK (question_type IN (''multiple_choice'', ''true_false'', ''text'')),
      options JSONB, -- Array of options for multiple choice
      correct_answer TEXT NOT NULL,
      points INTEGER DEFAULT 1,
      order_index INTEGER DEFAULT 0,
      created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
    )', schema_name, schema_name);
  EXECUTE sql_command;
  
  -- User Points
  sql_command := format('
    CREATE TABLE %I.user_points (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      user_email VARCHAR(255) NOT NULL, -- Using email for anonymous users
      user_name VARCHAR(255),
      points INTEGER DEFAULT 0,
      source VARCHAR(50) NOT NULL, -- ''quiz'', ''reading'', ''comment'', etc.
      source_id UUID, -- ID of quiz, article, etc.
      earned_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
    )', schema_name);
  EXECUTE sql_command;
  
  -- Rewards
  sql_command := format('
    CREATE TABLE %I.rewards (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      title VARCHAR(255) NOT NULL,
      description TEXT,
      points_required INTEGER NOT NULL,
      reward_type VARCHAR(50) DEFAULT ''badge'' CHECK (reward_type IN (''badge'', ''discount'', ''content'', ''physical'')),
      reward_data JSONB DEFAULT ''{}''::jsonb,
      max_claims INTEGER, -- NULL for unlimited
      current_claims INTEGER DEFAULT 0,
      status VARCHAR(20) DEFAULT ''active'' CHECK (status IN (''active'', ''inactive'', ''expired'')),
      expires_at TIMESTAMP WITH TIME ZONE,
      created_by UUID NOT NULL REFERENCES %I.users(id) ON DELETE CASCADE,
      created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
      updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
    )', schema_name, schema_name);
  EXECUTE sql_command;
  
  -- Social Integrations
  sql_command := format('
    CREATE TABLE %I.social_integrations (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      platform VARCHAR(50) NOT NULL CHECK (platform IN (''facebook'', ''twitter'', ''instagram'', ''linkedin'', ''youtube'', ''tiktok'')),
      platform_user_id VARCHAR(255) NOT NULL,
      platform_username VARCHAR(255),
      access_token TEXT,
      refresh_token TEXT,
      token_expires_at TIMESTAMP WITH TIME ZONE,
      status VARCHAR(20) DEFAULT ''active'' CHECK (status IN (''active'', ''inactive'', ''error'')),
      settings JSONB DEFAULT ''{}''::jsonb,
      last_sync_at TIMESTAMP WITH TIME ZONE,
      created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
      updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
      UNIQUE(platform, platform_user_id)
    )', schema_name);
  EXECUTE sql_command;
  
  -- Create indexes for performance
  sql_command := format('CREATE INDEX idx_%s_articles_status ON %I.articles(status)', replace(schema_name, '-', '_'), schema_name);
  EXECUTE sql_command;
  
  sql_command := format('CREATE INDEX idx_%s_articles_published_at ON %I.articles(published_at)', replace(schema_name, '-', '_'), schema_name);
  EXECUTE sql_command;
  
  sql_command := format('CREATE INDEX idx_%s_comments_article_id ON %I.comments(article_id)', replace(schema_name, '-', '_'), schema_name);
  EXECUTE sql_command;
  
  sql_command := format('CREATE INDEX idx_%s_user_points_email ON %I.user_points(user_email)', replace(schema_name, '-', '_'), schema_name);
  EXECUTE sql_command;
  
  RETURN TRUE;
EXCEPTION
  WHEN OTHERS THEN
    RAISE NOTICE 'Error creating tenant schema: %', SQLERRM;
    RETURN FALSE;
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- 3. ROW LEVEL SECURITY POLICIES
-- =====================================================

-- Enable RLS on master tables
ALTER TABLE public.tenants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.api_keys ENABLE ROLS LEVEL SECURITY;
ALTER TABLE public.api_usage ENABLE ROW LEVEL SECURITY;

-- Policy for tenants (only accessible by system admin or tenant owner)
CREATE POLICY tenant_isolation ON public.tenants
  FOR ALL USING (
    current_setting('app.current_tenant_id', true)::uuid = id OR
    current_setting('app.user_role', true) = 'system_admin'
  );

-- Policy for API keys (only accessible by tenant owner)
CREATE POLICY api_key_isolation ON public.api_keys
  FOR ALL USING (
    tenant_id = current_setting('app.current_tenant_id', true)::uuid
  );

-- Policy for API usage (only accessible by tenant owner)
CREATE POLICY api_usage_isolation ON public.api_usage
  FOR ALL USING (
    api_key_id IN (
      SELECT id FROM public.api_keys 
      WHERE tenant_id = current_setting('app.current_tenant_id', true)::uuid
    )
  );

-- =====================================================
-- 4. HELPER FUNCTIONS
-- =====================================================

-- Function to set tenant context
CREATE OR REPLACE FUNCTION set_tenant_context(tenant_id UUID, user_role TEXT DEFAULT 'user')
RETURNS VOID AS $$
BEGIN
  PERFORM set_config('app.current_tenant_id', tenant_id::text, true);
  PERFORM set_config('app.user_role', user_role, true);
END;
$$ LANGUAGE plpgsql;

-- Function to get tenant by API key
CREATE OR REPLACE FUNCTION get_tenant_by_api_key(api_key TEXT)
RETURNS TABLE(
  tenant_id UUID,
  tenant_slug TEXT,
  schema_name TEXT,
  permissions JSONB,
  rate_limit INTEGER
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    t.id,
    t.slug,
    t.schema_name,
    ak.permissions,
    ak.rate_limit
  FROM public.tenants t
  JOIN public.api_keys ak ON ak.tenant_id = t.id
  WHERE ak.api_key = get_tenant_by_api_key.api_key
    AND ak.is_active = true
    AND t.status = 'active'
    AND (ak.expires_at IS NULL OR ak.expires_at > NOW());
END;
$$ LANGUAGE plpgsql;

-- Function to generate API key
CREATE OR REPLACE FUNCTION generate_api_key()
RETURNS TEXT AS $$
BEGIN
  RETURN 'fb_' || encode(gen_random_bytes(32), 'hex');
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- 5. INITIAL DATA
-- =====================================================

-- Create demo tenant
INSERT INTO public.tenants (
  name, slug, subdomain, schema_name, api_key, api_secret, plan, status
) VALUES (
  'Demo Blog',
  'demo',
  'demo',
  'tenant_demo',
  generate_api_key(),
  encode(gen_random_bytes(32), 'hex'),
  'pro',
  'active'
) ON CONFLICT (slug) DO NOTHING;

-- Create demo tenant schema
SELECT create_tenant_schema('demo', 'tenant_demo');

-- Create API key for demo tenant
INSERT INTO public.api_keys (
  tenant_id,
  key_name,
  api_key,
  permissions,
  rate_limit
) SELECT 
  id,
  'default',
  generate_api_key(),
  '["read", "write", "admin"]'::jsonb,
  5000
FROM public.tenants 
WHERE slug = 'demo'
ON CONFLICT (tenant_id, key_name) DO NOTHING;
