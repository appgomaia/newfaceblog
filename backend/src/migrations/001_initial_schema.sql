-- Initial database schema for Blog-as-a-Service
-- Multi-tenant architecture with schema isolation

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Tenants table (shared across all schemas)
CREATE TABLE IF NOT EXISTS public.tenants (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(255) NOT NULL,
    slug VARCHAR(100) UNIQUE NOT NULL,
    domain VARCHAR(255),
    subdomain VARCHAR(100) UNIQUE,
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'suspended')),
    plan VARCHAR(50) DEFAULT 'basic' CHECK (plan IN ('basic', 'pro', 'enterprise')),
    settings JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    deleted_at TIMESTAMP WITH TIME ZONE
);

-- API Keys table (shared across all schemas)
CREATE TABLE IF NOT EXISTS public.api_keys (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    key_hash VARCHAR(255) NOT NULL UNIQUE,
    permissions JSONB DEFAULT '[]',
    last_used_at TIMESTAMP WITH TIME ZONE,
    expires_at TIMESTAMP WITH TIME ZONE,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Function to create tenant schema and tables
CREATE OR REPLACE FUNCTION create_tenant_schema(tenant_id UUID, schema_name VARCHAR(100))
RETURNS VOID AS $$
BEGIN
    -- Create schema
    EXECUTE format('CREATE SCHEMA IF NOT EXISTS %I', schema_name);
    
    -- Set search path to new schema
    EXECUTE format('SET search_path TO %I', schema_name);
    
    -- Users table
    EXECUTE format('
        CREATE TABLE %I.users (
            id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
            tenant_id UUID NOT NULL DEFAULT %L,
            email VARCHAR(255) UNIQUE NOT NULL,
            password_hash VARCHAR(255) NOT NULL,
            first_name VARCHAR(100) NOT NULL,
            last_name VARCHAR(100) NOT NULL,
            role VARCHAR(50) DEFAULT ''author'' CHECK (role IN (''admin'', ''editor'', ''author'', ''subscriber'')),
            permissions JSONB DEFAULT ''[]'',
            avatar_url VARCHAR(500),
            bio TEXT,
            is_active BOOLEAN DEFAULT true,
            email_verified BOOLEAN DEFAULT false,
            last_login_at TIMESTAMP WITH TIME ZONE,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            deleted_at TIMESTAMP WITH TIME ZONE
        )', schema_name, tenant_id);
    
    -- Categories table
    EXECUTE format('
        CREATE TABLE %I.categories (
            id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
            tenant_id UUID NOT NULL DEFAULT %L,
            name VARCHAR(255) NOT NULL,
            slug VARCHAR(255) UNIQUE NOT NULL,
            description TEXT,
            parent_id UUID REFERENCES %I.categories(id) ON DELETE SET NULL,
            article_count INTEGER DEFAULT 0,
            sort_order INTEGER DEFAULT 0,
            is_active BOOLEAN DEFAULT true,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
        )', schema_name, tenant_id, schema_name);
    
    -- Tags table
    EXECUTE format('
        CREATE TABLE %I.tags (
            id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
            tenant_id UUID NOT NULL DEFAULT %L,
            name VARCHAR(255) NOT NULL,
            slug VARCHAR(255) UNIQUE NOT NULL,
            description TEXT,
            color VARCHAR(7) DEFAULT ''#6B7280'',
            article_count INTEGER DEFAULT 0,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
        )', schema_name, tenant_id);
    
    -- Articles table
    EXECUTE format('
        CREATE TABLE %I.articles (
            id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
            tenant_id UUID NOT NULL DEFAULT %L,
            title VARCHAR(255) NOT NULL,
            slug VARCHAR(255) UNIQUE NOT NULL,
            content TEXT NOT NULL,
            excerpt TEXT,
            status VARCHAR(20) DEFAULT ''draft'' CHECK (status IN (''draft'', ''published'', ''archived'')),
            author_id UUID NOT NULL REFERENCES %I.users(id) ON DELETE RESTRICT,
            category_id UUID REFERENCES %I.categories(id) ON DELETE SET NULL,
            featured_image_url VARCHAR(500),
            meta_title VARCHAR(255),
            meta_description TEXT,
            view_count INTEGER DEFAULT 0,
            like_count INTEGER DEFAULT 0,
            comment_count INTEGER DEFAULT 0,
            reading_time_minutes INTEGER DEFAULT 0,
            published_at TIMESTAMP WITH TIME ZONE,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            deleted_at TIMESTAMP WITH TIME ZONE
        )', schema_name, tenant_id, schema_name, schema_name);
    
    -- Article Tags junction table
    EXECUTE format('
        CREATE TABLE %I.article_tags (
            article_id UUID NOT NULL REFERENCES %I.articles(id) ON DELETE CASCADE,
            tag_id UUID NOT NULL REFERENCES %I.tags(id) ON DELETE CASCADE,
            PRIMARY KEY (article_id, tag_id)
        )', schema_name, schema_name, schema_name);
    
    -- Comments table
    EXECUTE format('
        CREATE TABLE %I.comments (
            id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
            tenant_id UUID NOT NULL DEFAULT %L,
            article_id UUID NOT NULL REFERENCES %I.articles(id) ON DELETE CASCADE,
            parent_id UUID REFERENCES %I.comments(id) ON DELETE CASCADE,
            author_name VARCHAR(255) NOT NULL,
            author_email VARCHAR(255) NOT NULL,
            author_url VARCHAR(500),
            content TEXT NOT NULL,
            status VARCHAR(20) DEFAULT ''pending'' CHECK (status IN (''pending'', ''approved'', ''spam'', ''trash'')),
            ip_address INET,
            user_agent TEXT,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
        )', schema_name, tenant_id, schema_name, schema_name);
    
    -- Media table
    EXECUTE format('
        CREATE TABLE %I.media (
            id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
            tenant_id UUID NOT NULL DEFAULT %L,
            filename VARCHAR(255) NOT NULL,
            original_filename VARCHAR(255) NOT NULL,
            mime_type VARCHAR(100) NOT NULL,
            file_size INTEGER NOT NULL,
            width INTEGER,
            height INTEGER,
            url VARCHAR(500) NOT NULL,
            alt_text VARCHAR(255),
            caption TEXT,
            uploaded_by UUID NOT NULL REFERENCES %I.users(id) ON DELETE RESTRICT,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
        )', schema_name, tenant_id, schema_name);
    
    -- BigWriter jobs table
    EXECUTE format('
        CREATE TABLE %I.bigwriter_jobs (
            id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
            tenant_id UUID NOT NULL DEFAULT %L,
            user_id UUID NOT NULL REFERENCES %I.users(id) ON DELETE CASCADE,
            request_data JSONB NOT NULL,
            status VARCHAR(20) DEFAULT ''pending'' CHECK (status IN (''pending'', ''processing'', ''completed'', ''failed'')),
            title VARCHAR(255),
            content TEXT,
            excerpt TEXT,
            meta_description TEXT,
            suggested_tags JSONB,
            error_message TEXT,
            imported_article_id UUID REFERENCES %I.articles(id) ON DELETE SET NULL,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            completed_at TIMESTAMP WITH TIME ZONE
        )', schema_name, tenant_id, schema_name, schema_name);
    
    -- Webhooks table
    EXECUTE format('
        CREATE TABLE %I.webhooks (
            id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
            tenant_id UUID NOT NULL DEFAULT %L,
            name VARCHAR(255) NOT NULL,
            url VARCHAR(500) NOT NULL,
            events JSONB NOT NULL DEFAULT ''[]'',
            secret VARCHAR(255),
            is_active BOOLEAN DEFAULT true,
            last_triggered_at TIMESTAMP WITH TIME ZONE,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
        )', schema_name, tenant_id);
    
    -- Integrations table
    EXECUTE format('
        CREATE TABLE %I.integrations (
            id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
            tenant_id UUID NOT NULL DEFAULT %L,
            type VARCHAR(50) NOT NULL CHECK (type IN (''bigwriter'', ''social'', ''newsletter'', ''analytics'')),
            name VARCHAR(255) NOT NULL,
            config JSONB NOT NULL DEFAULT ''{}''::jsonb,
            credentials JSONB NOT NULL DEFAULT ''{}''::jsonb,
            is_active BOOLEAN DEFAULT true,
            last_sync_at TIMESTAMP WITH TIME ZONE,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
        )', schema_name, tenant_id);
    
    -- Create indexes for better performance
    EXECUTE format('CREATE INDEX idx_%I_users_email ON %I.users(email)', schema_name, schema_name);
    EXECUTE format('CREATE INDEX idx_%I_users_role ON %I.users(role)', schema_name, schema_name);
    EXECUTE format('CREATE INDEX idx_%I_articles_status ON %I.articles(status)', schema_name, schema_name);
    EXECUTE format('CREATE INDEX idx_%I_articles_author ON %I.articles(author_id)', schema_name, schema_name);
    EXECUTE format('CREATE INDEX idx_%I_articles_category ON %I.articles(category_id)', schema_name, schema_name);
    EXECUTE format('CREATE INDEX idx_%I_articles_published ON %I.articles(published_at)', schema_name, schema_name);
    EXECUTE format('CREATE INDEX idx_%I_comments_article ON %I.comments(article_id)', schema_name, schema_name);
    EXECUTE format('CREATE INDEX idx_%I_comments_status ON %I.comments(status)', schema_name, schema_name);
    EXECUTE format('CREATE INDEX idx_%I_bigwriter_status ON %I.bigwriter_jobs(status)', schema_name, schema_name);
    EXECUTE format('CREATE INDEX idx_%I_bigwriter_user ON %I.bigwriter_jobs(user_id)', schema_name, schema_name);
    
    -- Reset search path
    SET search_path TO public;
    
END;
$$ LANGUAGE plpgsql;

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create triggers for updated_at on public tables
CREATE TRIGGER update_tenants_updated_at
    BEFORE UPDATE ON public.tenants
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_api_keys_updated_at
    BEFORE UPDATE ON public.api_keys
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Create indexes on public tables
CREATE INDEX IF NOT EXISTS idx_tenants_slug ON public.tenants(slug);
CREATE INDEX IF NOT EXISTS idx_tenants_subdomain ON public.tenants(subdomain);
CREATE INDEX IF NOT EXISTS idx_tenants_status ON public.tenants(status);
CREATE INDEX IF NOT EXISTS idx_api_keys_tenant ON public.api_keys(tenant_id);
CREATE INDEX IF NOT EXISTS idx_api_keys_hash ON public.api_keys(key_hash);

-- Insert default tenant for development
INSERT INTO public.tenants (id, name, slug, subdomain, status, plan, settings)
VALUES (
    '00000000-0000-0000-0000-000000000001',
    'Demo Blog',
    'demo',
    'demo',
    'active',
    'pro',
    '{
        "integrations": {
            "bigwriter": true,
            "social": true,
            "newsletter": true,
            "analytics": true
        },
        "features": {
            "comments": true,
            "media_upload": true,
            "seo_tools": true,
            "custom_domain": true
        }
    }'::jsonb
) ON CONFLICT (id) DO NOTHING;

-- Create schema for demo tenant
SELECT create_tenant_schema('00000000-0000-0000-0000-000000000001', 'tenant_demo');
