-- Blog-as-a-Service Schema for Supabase
-- Execute this SQL in Supabase SQL Editor: https://supabase.com/dashboard/project/frtbsyxzhnqukwlcxrkx/sql

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Tenants table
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

-- Users table
CREATE TABLE IF NOT EXISTS public.users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    role VARCHAR(50) DEFAULT 'author' CHECK (role IN ('admin', 'editor', 'author', 'subscriber')),
    permissions JSONB DEFAULT '[]',
    avatar_url VARCHAR(500),
    bio TEXT,
    is_active BOOLEAN DEFAULT true,
    email_verified BOOLEAN DEFAULT false,
    last_login_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    deleted_at TIMESTAMP WITH TIME ZONE
);

-- Categories table
CREATE TABLE IF NOT EXISTS public.categories (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    slug VARCHAR(255) NOT NULL,
    description TEXT,
    parent_id UUID REFERENCES public.categories(id) ON DELETE SET NULL,
    article_count INTEGER DEFAULT 0,
    sort_order INTEGER DEFAULT 0,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(tenant_id, slug)
);

-- Tags table
CREATE TABLE IF NOT EXISTS public.tags (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    slug VARCHAR(255) NOT NULL,
    description TEXT,
    color VARCHAR(7) DEFAULT '#6B7280',
    article_count INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(tenant_id, slug)
);

-- Articles table
CREATE TABLE IF NOT EXISTS public.articles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    slug VARCHAR(255) NOT NULL,
    content TEXT NOT NULL,
    excerpt TEXT,
    status VARCHAR(20) DEFAULT 'draft' CHECK (status IN ('draft', 'published', 'archived')),
    author_id UUID NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
    category_id UUID REFERENCES public.categories(id) ON DELETE SET NULL,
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
    deleted_at TIMESTAMP WITH TIME ZONE,
    UNIQUE(tenant_id, slug)
);

-- Article Tags junction table
CREATE TABLE IF NOT EXISTS public.article_tags (
    article_id UUID NOT NULL REFERENCES public.articles(id) ON DELETE CASCADE,
    tag_id UUID NOT NULL REFERENCES public.tags(id) ON DELETE CASCADE,
    PRIMARY KEY (article_id, tag_id)
);

-- Comments table
CREATE TABLE IF NOT EXISTS public.comments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    article_id UUID NOT NULL REFERENCES public.articles(id) ON DELETE CASCADE,
    parent_id UUID REFERENCES public.comments(id) ON DELETE CASCADE,
    author_name VARCHAR(255) NOT NULL,
    author_email VARCHAR(255) NOT NULL,
    author_url VARCHAR(500),
    content TEXT NOT NULL,
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'spam', 'trash')),
    ip_address INET,
    user_agent TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- BigWriter jobs table
CREATE TABLE IF NOT EXISTS public.bigwriter_jobs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    request_data JSONB NOT NULL,
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending', 'processing', 'completed', 'failed')),
    title VARCHAR(255),
    content TEXT,
    excerpt TEXT,
    meta_description TEXT,
    suggested_tags JSONB,
    error_message TEXT,
    imported_article_id UUID REFERENCES public.articles(id) ON DELETE SET NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    completed_at TIMESTAMP WITH TIME ZONE
);

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_tenants_slug ON public.tenants(slug);
CREATE INDEX IF NOT EXISTS idx_tenants_subdomain ON public.tenants(subdomain);
CREATE INDEX IF NOT EXISTS idx_tenants_status ON public.tenants(status);

CREATE INDEX IF NOT EXISTS idx_users_email ON public.users(email);
CREATE INDEX IF NOT EXISTS idx_users_tenant ON public.users(tenant_id);
CREATE INDEX IF NOT EXISTS idx_users_role ON public.users(role);

CREATE INDEX IF NOT EXISTS idx_articles_tenant ON public.articles(tenant_id);
CREATE INDEX IF NOT EXISTS idx_articles_status ON public.articles(status);
CREATE INDEX IF NOT EXISTS idx_articles_author ON public.articles(author_id);
CREATE INDEX IF NOT EXISTS idx_articles_category ON public.articles(category_id);
CREATE INDEX IF NOT EXISTS idx_articles_published ON public.articles(published_at);

CREATE INDEX IF NOT EXISTS idx_categories_tenant ON public.categories(tenant_id);
CREATE INDEX IF NOT EXISTS idx_categories_parent ON public.categories(parent_id);

CREATE INDEX IF NOT EXISTS idx_tags_tenant ON public.tags(tenant_id);

CREATE INDEX IF NOT EXISTS idx_comments_article ON public.comments(article_id);
CREATE INDEX IF NOT EXISTS idx_comments_status ON public.comments(status);
CREATE INDEX IF NOT EXISTS idx_comments_tenant ON public.comments(tenant_id);

CREATE INDEX IF NOT EXISTS idx_bigwriter_tenant ON public.bigwriter_jobs(tenant_id);
CREATE INDEX IF NOT EXISTS idx_bigwriter_user ON public.bigwriter_jobs(user_id);
CREATE INDEX IF NOT EXISTS idx_bigwriter_status ON public.bigwriter_jobs(status);

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create triggers for updated_at
CREATE TRIGGER update_tenants_updated_at
    BEFORE UPDATE ON public.tenants
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_users_updated_at
    BEFORE UPDATE ON public.users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_categories_updated_at
    BEFORE UPDATE ON public.categories
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_tags_updated_at
    BEFORE UPDATE ON public.tags
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_articles_updated_at
    BEFORE UPDATE ON public.articles
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_comments_updated_at
    BEFORE UPDATE ON public.comments
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_bigwriter_jobs_updated_at
    BEFORE UPDATE ON public.bigwriter_jobs
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Insert demo tenant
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

-- Insert demo admin user (password: admin123)
INSERT INTO public.users (id, tenant_id, email, password_hash, first_name, last_name, role, permissions, bio, is_active, email_verified)
VALUES (
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000001',
    'admin@demo.blogservice.com',
    '$2b$12$LQv3c1yqBwEHFnhQrjjGOe.Wy.KZGZZGZGZGZGZGZGZGZGZGZGZGZGZG',
    'Admin',
    'User',
    'admin',
    '["*"]'::jsonb,
    'Administrator of the demo blog',
    true,
    true
) ON CONFLICT (id) DO NOTHING;

-- Insert sample categories
INSERT INTO public.categories (id, tenant_id, name, slug, description, article_count, sort_order)
VALUES 
    ('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001', 'Technology', 'technology', 'Articles about technology trends and innovations', 1, 1),
    ('00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000001', 'Business', 'business', 'Business insights and strategies', 0, 2),
    ('00000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000001', 'AI & Machine Learning', 'ai-ml', 'Artificial Intelligence and Machine Learning content', 0, 3)
ON CONFLICT (id) DO NOTHING;

-- Insert sample tags
INSERT INTO public.tags (id, tenant_id, name, slug, description, color, article_count)
VALUES 
    ('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001', 'React', 'react', 'React.js framework', '#61DAFB', 1),
    ('00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000001', 'TypeScript', 'typescript', 'TypeScript programming language', '#3178C6', 1),
    ('00000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000001', 'Tutorial', 'tutorial', 'Step-by-step guides', '#45B7D1', 1),
    ('00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000001', 'BigWriter', 'bigwriter', 'AI-powered content generation', '#FF6B6B', 0)
ON CONFLICT (id) DO NOTHING;

-- Insert sample article
INSERT INTO public.articles (id, tenant_id, title, slug, content, excerpt, status, author_id, category_id, meta_title, meta_description, view_count, like_count, reading_time_minutes, published_at)
VALUES (
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000001',
    'Building Modern Web Applications with React and TypeScript',
    'building-modern-web-applications-react-typescript',
    '# Building Modern Web Applications with React and TypeScript

React and TypeScript have become the go-to combination for building scalable, maintainable web applications. In this comprehensive guide, we''ll explore how to leverage these technologies effectively.

## Why React + TypeScript?

TypeScript brings static typing to JavaScript, which helps catch errors early in development and provides better IDE support. When combined with React, it creates a powerful development experience.

### Key Benefits

1. **Type Safety**: Catch errors at compile time
2. **Better IDE Support**: Enhanced autocomplete and refactoring
3. **Improved Maintainability**: Self-documenting code
4. **Team Collaboration**: Clear interfaces and contracts

## Getting Started

To create a new React + TypeScript project:

```bash
npx create-react-app my-app --template typescript
cd my-app
npm start
```

## Best Practices

### Component Definition
Always define prop types for your components:

```typescript
interface ButtonProps {
  label: string;
  onClick: () => void;
  variant?: "primary" | "secondary";
}

const Button: React.FC<ButtonProps> = ({ label, onClick, variant = "primary" }) => {
  return (
    <button className={`btn btn-${variant}`} onClick={onClick}>
      {label}
    </button>
  );
};
```

### State Management
Use proper typing for state:

```typescript
interface User {
  id: number;
  name: string;
  email: string;
}

const [users, setUsers] = useState<User[]>([]);
```

## Conclusion

React and TypeScript together provide a robust foundation for modern web development. The initial learning curve is worth the long-term benefits in code quality and developer experience.',
    'Learn how to build scalable web applications using React and TypeScript. This guide covers best practices, setup, and real-world examples.',
    'published',
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000001',
    'Building Modern Web Applications with React and TypeScript',
    'Complete guide to building scalable web applications with React and TypeScript. Learn best practices, setup, and implementation strategies.',
    156,
    23,
    8,
    NOW() - INTERVAL '2 days'
) ON CONFLICT (id) DO NOTHING;

-- Insert article-tag relationships
INSERT INTO public.article_tags (article_id, tag_id)
VALUES 
    ('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001'), -- React
    ('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002'), -- TypeScript
    ('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000003')  -- Tutorial
ON CONFLICT (article_id, tag_id) DO NOTHING;
