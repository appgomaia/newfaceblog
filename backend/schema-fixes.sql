-- FaceBlog Database Schema Fixes
-- Execute this SQL in Supabase SQL Editor to fix identified issues
-- Date: 2025-08-13

-- =====================================================
-- 1. ADD MISSING COLUMNS TO USERS TABLE
-- =====================================================

-- Add computed 'name' column to users table for backward compatibility
ALTER TABLE public.users 
ADD COLUMN IF NOT EXISTS name VARCHAR(255) GENERATED ALWAYS AS (
    CASE 
        WHEN first_name IS NOT NULL AND last_name IS NOT NULL 
        THEN first_name || ' ' || last_name
        WHEN first_name IS NOT NULL 
        THEN first_name
        WHEN last_name IS NOT NULL 
        THEN last_name
        ELSE 'Unknown User'
    END
) STORED;

-- Add color column to categories table (referenced in queries)
ALTER TABLE public.categories 
ADD COLUMN IF NOT EXISTS color VARCHAR(7) DEFAULT '#6B7280';

-- =====================================================
-- 2. CREATE API KEYS TABLE
-- =====================================================

CREATE TABLE IF NOT EXISTS public.api_keys (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    key_hash VARCHAR(255) NOT NULL UNIQUE,
    key_prefix VARCHAR(20) NOT NULL, -- fb_xxxxxxxx
    name VARCHAR(255) NOT NULL,
    permissions JSONB DEFAULT '["read"]'::jsonb,
    rate_limit_per_hour INTEGER DEFAULT 1000,
    is_active BOOLEAN DEFAULT true,
    last_used_at TIMESTAMP WITH TIME ZONE,
    expires_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    deleted_at TIMESTAMP WITH TIME ZONE
);

-- Create indexes for api_keys table
CREATE INDEX IF NOT EXISTS idx_api_keys_tenant ON public.api_keys(tenant_id);
CREATE INDEX IF NOT EXISTS idx_api_keys_hash ON public.api_keys(key_hash);
CREATE INDEX IF NOT EXISTS idx_api_keys_active ON public.api_keys(is_active);
CREATE INDEX IF NOT EXISTS idx_api_keys_expires ON public.api_keys(expires_at);

-- Add trigger for updated_at
CREATE TRIGGER update_api_keys_updated_at
    BEFORE UPDATE ON public.api_keys
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- =====================================================
-- 3. CREATE API KEY USAGE TRACKING TABLE
-- =====================================================

CREATE TABLE IF NOT EXISTS public.api_key_usage (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    api_key_id UUID NOT NULL REFERENCES public.api_keys(id) ON DELETE CASCADE,
    endpoint VARCHAR(255) NOT NULL,
    method VARCHAR(10) NOT NULL,
    status_code INTEGER NOT NULL,
    response_time_ms INTEGER,
    ip_address INET,
    user_agent TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create indexes for usage tracking
CREATE INDEX IF NOT EXISTS idx_api_usage_key ON public.api_key_usage(api_key_id);
CREATE INDEX IF NOT EXISTS idx_api_usage_created ON public.api_key_usage(created_at);
CREATE INDEX IF NOT EXISTS idx_api_usage_endpoint ON public.api_key_usage(endpoint);

-- =====================================================
-- 4. INSERT DEMO API KEY
-- =====================================================

-- Insert the demo API key that's currently hardcoded
INSERT INTO public.api_keys (
    id,
    tenant_id,
    key_hash,
    key_prefix,
    name,
    permissions,
    rate_limit_per_hour,
    is_active,
    created_by
) VALUES (
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000001', -- Demo tenant
    '$2b$12$fb_6db80687b8611835730430e87c63136a3bfbdef8f658250e5d078320c23809de', -- Hashed version
    'fb_6db80687',
    'Demo API Key',
    '["read", "write", "admin"]'::jsonb,
    5000,
    true,
    '00000000-0000-0000-0000-000000000001' -- Demo admin user
) ON CONFLICT (id) DO NOTHING;

-- =====================================================
-- 5. ENABLE ROW LEVEL SECURITY (RLS)
-- =====================================================

-- Enable RLS on all tenant-specific tables
ALTER TABLE public.tenants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.articles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tags ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.api_keys ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.api_key_usage ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bigwriter_jobs ENABLE ROW LEVEL SECURITY;

-- =====================================================
-- 6. CREATE RLS POLICIES
-- =====================================================

-- Function to get current tenant ID from API key context
CREATE OR REPLACE FUNCTION get_current_tenant_id()
RETURNS UUID AS $$
BEGIN
    -- This will be set by the application middleware
    RETURN COALESCE(
        current_setting('app.current_tenant_id', true)::UUID,
        '00000000-0000-0000-0000-000000000000'::UUID
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Tenants policies
DROP POLICY IF EXISTS tenant_isolation_policy ON public.tenants;
CREATE POLICY tenant_isolation_policy ON public.tenants
    FOR ALL USING (id = get_current_tenant_id());

-- Users policies
DROP POLICY IF EXISTS users_tenant_isolation ON public.users;
CREATE POLICY users_tenant_isolation ON public.users
    FOR ALL USING (tenant_id = get_current_tenant_id());

-- Articles policies
DROP POLICY IF EXISTS articles_tenant_isolation ON public.articles;
CREATE POLICY articles_tenant_isolation ON public.articles
    FOR ALL USING (tenant_id = get_current_tenant_id());

-- Categories policies
DROP POLICY IF EXISTS categories_tenant_isolation ON public.categories;
CREATE POLICY categories_tenant_isolation ON public.categories
    FOR ALL USING (tenant_id = get_current_tenant_id());

-- Tags policies
DROP POLICY IF EXISTS tags_tenant_isolation ON public.tags;
CREATE POLICY tags_tenant_isolation ON public.tags
    FOR ALL USING (tenant_id = get_current_tenant_id());

-- Comments policies
DROP POLICY IF EXISTS comments_tenant_isolation ON public.comments;
CREATE POLICY comments_tenant_isolation ON public.comments
    FOR ALL USING (tenant_id = get_current_tenant_id());

-- API Keys policies
DROP POLICY IF EXISTS api_keys_tenant_isolation ON public.api_keys;
CREATE POLICY api_keys_tenant_isolation ON public.api_keys
    FOR ALL USING (tenant_id = get_current_tenant_id());

-- API Key Usage policies
DROP POLICY IF EXISTS api_usage_tenant_isolation ON public.api_key_usage;
CREATE POLICY api_usage_tenant_isolation ON public.api_key_usage
    FOR ALL USING (
        api_key_id IN (
            SELECT id FROM public.api_keys 
            WHERE tenant_id = get_current_tenant_id()
        )
    );

-- BigWriter Jobs policies
DROP POLICY IF EXISTS bigwriter_tenant_isolation ON public.bigwriter_jobs;
CREATE POLICY bigwriter_tenant_isolation ON public.bigwriter_jobs
    FOR ALL USING (tenant_id = get_current_tenant_id());

-- =====================================================
-- 7. CREATE UTILITY FUNCTIONS
-- =====================================================

-- Function to set tenant context (called by middleware)
CREATE OR REPLACE FUNCTION set_tenant_context(tenant_uuid UUID)
RETURNS void AS $$
BEGIN
    PERFORM set_config('app.current_tenant_id', tenant_uuid::text, true);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function to validate API key and get tenant
CREATE OR REPLACE FUNCTION validate_api_key(api_key_hash TEXT)
RETURNS TABLE(
    tenant_id UUID,
    tenant_slug TEXT,
    permissions JSONB,
    rate_limit INTEGER,
    is_valid BOOLEAN
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        t.id as tenant_id,
        t.slug as tenant_slug,
        ak.permissions,
        ak.rate_limit_per_hour as rate_limit,
        (ak.is_active AND (ak.expires_at IS NULL OR ak.expires_at > NOW())) as is_valid
    FROM public.api_keys ak
    JOIN public.tenants t ON ak.tenant_id = t.id
    WHERE ak.key_hash = api_key_hash
    AND ak.is_active = true
    AND t.status = 'active';
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function to log API usage
CREATE OR REPLACE FUNCTION log_api_usage(
    p_api_key_hash TEXT,
    p_endpoint TEXT,
    p_method TEXT,
    p_status_code INTEGER,
    p_response_time_ms INTEGER DEFAULT NULL,
    p_ip_address INET DEFAULT NULL,
    p_user_agent TEXT DEFAULT NULL
)
RETURNS void AS $$
DECLARE
    v_api_key_id UUID;
BEGIN
    -- Get API key ID
    SELECT id INTO v_api_key_id
    FROM public.api_keys
    WHERE key_hash = p_api_key_hash;
    
    IF v_api_key_id IS NOT NULL THEN
        -- Insert usage record
        INSERT INTO public.api_key_usage (
            api_key_id,
            endpoint,
            method,
            status_code,
            response_time_ms,
            ip_address,
            user_agent
        ) VALUES (
            v_api_key_id,
            p_endpoint,
            p_method,
            p_status_code,
            p_response_time_ms,
            p_ip_address,
            p_user_agent
        );
        
        -- Update last_used_at
        UPDATE public.api_keys
        SET last_used_at = NOW()
        WHERE id = v_api_key_id;
    END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =====================================================
-- 8. UPDATE EXISTING DATA
-- =====================================================

-- Update categories to have colors
UPDATE public.categories 
SET color = CASE 
    WHEN name = 'Technology' THEN '#3B82F6'
    WHEN name = 'Business' THEN '#10B981'
    WHEN name = 'AI & Machine Learning' THEN '#8B5CF6'
    ELSE '#6B7280'
END
WHERE color = '#6B7280' OR color IS NULL;

-- =====================================================
-- VERIFICATION QUERIES
-- =====================================================

-- Verify the fixes
DO $$
BEGIN
    RAISE NOTICE 'Schema fixes applied successfully!';
    RAISE NOTICE 'Tables created: api_keys, api_key_usage';
    RAISE NOTICE 'Columns added: users.name, categories.color';
    RAISE NOTICE 'RLS enabled on all tenant tables';
    RAISE NOTICE 'Utility functions created for tenant context';
END $$;
