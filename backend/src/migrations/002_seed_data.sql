-- Seed data for demo tenant
-- This script populates the demo tenant with sample data

SET search_path TO tenant_demo;

-- Insert admin user for demo tenant (password: admin123)
INSERT INTO users (id, tenant_id, email, password_hash, first_name, last_name, role, permissions, bio, is_active, email_verified)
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

-- Insert editor user
INSERT INTO users (id, tenant_id, email, password_hash, first_name, last_name, role, permissions, bio, is_active, email_verified)
VALUES (
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000001',
    'editor@demo.blogservice.com',
    '$2b$12$LQv3c1yqBwEHFnhQrjjGOe.Wy.KZGZZGZGZGZGZGZGZGZGZGZGZGZGZG',
    'Jane',
    'Editor',
    'editor',
    '["articles.*", "categories.*", "tags.*", "comments.read", "comments.moderate"]'::jsonb,
    'Content editor and moderator',
    true,
    true
) ON CONFLICT (id) DO NOTHING;

-- Insert categories
INSERT INTO categories (id, tenant_id, name, slug, description, article_count, sort_order)
VALUES 
    ('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001', 'Technology', 'technology', 'Articles about technology trends and innovations', 3, 1),
    ('00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000001', 'Business', 'business', 'Business insights and strategies', 2, 2),
    ('00000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000001', 'Design', 'design', 'UI/UX and graphic design articles', 1, 3),
    ('00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000001', 'Marketing', 'marketing', 'Digital marketing and growth strategies', 1, 4)
ON CONFLICT (id) DO NOTHING;

-- Insert tags
INSERT INTO tags (id, tenant_id, name, slug, description, color, article_count)
VALUES 
    ('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001', 'React', 'react', 'React.js framework', '#61DAFB', 2),
    ('00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000001', 'TypeScript', 'typescript', 'TypeScript programming language', '#3178C6', 2),
    ('00000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000001', 'Node.js', 'nodejs', 'Node.js runtime', '#339933', 1),
    ('00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000001', 'AI', 'ai', 'Artificial Intelligence', '#FF6B6B', 1),
    ('00000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-000000000001', 'SaaS', 'saas', 'Software as a Service', '#4ECDC4', 2),
    ('00000000-0000-0000-0000-000000000006', '00000000-0000-0000-0000-000000000001', 'Tutorial', 'tutorial', 'Step-by-step guides', '#45B7D1', 3)
ON CONFLICT (id) DO NOTHING;

-- Insert sample articles
INSERT INTO articles (id, tenant_id, title, slug, content, excerpt, status, author_id, category_id, meta_title, meta_description, view_count, like_count, reading_time_minutes, published_at)
VALUES 
    (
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
    ),
    (
        '00000000-0000-0000-0000-000000000002',
        '00000000-0000-0000-0000-000000000001',
        'The Future of SaaS: Multi-Tenant Architecture Patterns',
        'future-saas-multi-tenant-architecture-patterns',
        '# The Future of SaaS: Multi-Tenant Architecture Patterns

As SaaS applications grow in complexity and scale, choosing the right multi-tenant architecture becomes crucial for success. Let''s explore the different patterns and their trade-offs.

## What is Multi-Tenancy?

Multi-tenancy is an architecture where a single instance of software serves multiple tenants (customers), with each tenant''s data isolated and invisible to other tenants.

## Architecture Patterns

### 1. Shared Database, Shared Schema
- **Pros**: Cost-effective, easy to maintain
- **Cons**: Limited customization, security concerns

### 2. Shared Database, Separate Schemas
- **Pros**: Good isolation, moderate costs
- **Cons**: Schema management complexity

### 3. Separate Databases
- **Pros**: Maximum isolation and customization
- **Cons**: Higher costs, operational complexity

## Implementation Considerations

When implementing multi-tenant architecture, consider:

1. **Data Isolation**: Ensure tenant data is properly separated
2. **Performance**: Avoid noisy neighbor problems
3. **Scalability**: Plan for growth and resource allocation
4. **Security**: Implement proper access controls
5. **Customization**: Allow tenant-specific configurations

## Best Practices

- Use connection pooling for database efficiency
- Implement proper logging and monitoring
- Design for horizontal scaling
- Consider regulatory compliance requirements
- Plan for disaster recovery

## Conclusion

Multi-tenant architecture is essential for modern SaaS applications. Choose the pattern that best fits your requirements, considering factors like isolation needs, cost constraints, and scalability requirements.',
        'Explore different multi-tenant architecture patterns for SaaS applications. Learn about trade-offs, implementation strategies, and best practices.',
        'published',
        '00000000-0000-0000-0000-000000000002',
        '00000000-0000-0000-0000-000000000002',
        'The Future of SaaS: Multi-Tenant Architecture Patterns',
        'Comprehensive guide to multi-tenant architecture patterns for SaaS applications. Learn about different approaches and their trade-offs.',
        89,
        12,
        6,
        NOW() - INTERVAL '1 day'
    ),
    (
        '00000000-0000-0000-0000-000000000003',
        '00000000-0000-0000-0000-000000000001',
        'AI-Powered Content Generation: The BigWriter Integration',
        'ai-powered-content-generation-bigwriter-integration',
        '# AI-Powered Content Generation: The BigWriter Integration

Artificial Intelligence is revolutionizing content creation. Our BigWriter integration demonstrates how AI can enhance the blogging experience while maintaining quality and authenticity.

## The Challenge

Content creation is time-consuming and requires:
- Research and ideation
- Writing and editing
- SEO optimization
- Consistent quality

## Our Solution: BigWriter Integration

BigWriter is an AI-powered content generation service that helps create high-quality blog posts based on:

- **Topic**: What you want to write about
- **Keywords**: SEO-focused terms to include
- **Tone**: Professional, casual, technical, or friendly
- **Length**: Short, medium, or long-form content
- **Target Audience**: Who you''re writing for

## How It Works

1. **Input Parameters**: Provide topic, keywords, and preferences
2. **AI Processing**: BigWriter analyzes and generates content
3. **Review & Edit**: Human review ensures quality and accuracy
4. **Publish**: Seamlessly integrate into your blog

## Benefits

- **Time Savings**: Generate drafts in minutes, not hours
- **SEO Optimization**: Built-in keyword integration
- **Consistency**: Maintain tone and style across posts
- **Inspiration**: Overcome writer''s block with AI assistance

## Best Practices

- Always review AI-generated content
- Add personal insights and experiences
- Fact-check information and claims
- Maintain your unique voice and perspective

## The Future

AI will continue to enhance content creation, but human creativity and expertise remain irreplaceable. The best results come from AI-human collaboration.',
        'Discover how AI-powered content generation can enhance your blogging workflow. Learn about our BigWriter integration and best practices.',
        'published',
        '00000000-0000-0000-0000-000000000001',
        '00000000-0000-0000-0000-000000000001',
        'AI-Powered Content Generation: The BigWriter Integration',
        'Learn how AI-powered content generation can streamline your blogging workflow with our BigWriter integration.',
        67,
        8,
        5,
        NOW() - INTERVAL '3 hours'
    )
ON CONFLICT (id) DO NOTHING;

-- Insert article-tag relationships
INSERT INTO article_tags (article_id, tag_id)
VALUES 
    ('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001'), -- React
    ('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002'), -- TypeScript
    ('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000006'), -- Tutorial
    ('00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000005'), -- SaaS
    ('00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000003'), -- Node.js
    ('00000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000004'), -- AI
    ('00000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000005')  -- SaaS
ON CONFLICT (article_id, tag_id) DO NOTHING;

-- Insert sample comments
INSERT INTO comments (id, tenant_id, article_id, author_name, author_email, content, status, ip_address)
VALUES 
    (
        '00000000-0000-0000-0000-000000000001',
        '00000000-0000-0000-0000-000000000001',
        '00000000-0000-0000-0000-000000000001',
        'John Developer',
        'john@example.com',
        'Great article! I''ve been using React with TypeScript for a while now and it''s definitely a game-changer. The type safety really helps catch bugs early.',
        'approved',
        '192.168.1.100'
    ),
    (
        '00000000-0000-0000-0000-000000000002',
        '00000000-0000-0000-0000-000000000001',
        '00000000-0000-0000-0000-000000000001',
        'Sarah Designer',
        'sarah@example.com',
        'Thanks for the detailed examples! The Button component example is exactly what I needed for my current project.',
        'approved',
        '192.168.1.101'
    ),
    (
        '00000000-0000-0000-0000-000000000003',
        '00000000-0000-0000-0000-000000000001',
        '00000000-0000-0000-0000-000000000002',
        'Mike Architect',
        'mike@example.com',
        'Excellent breakdown of multi-tenant patterns. We''re currently evaluating which approach to use for our SaaS platform.',
        'approved',
        '192.168.1.102'
    )
ON CONFLICT (id) DO NOTHING;

-- Update article comment counts
UPDATE articles SET comment_count = 2 WHERE id = '00000000-0000-0000-0000-000000000001';
UPDATE articles SET comment_count = 1 WHERE id = '00000000-0000-0000-0000-000000000002';
UPDATE articles SET comment_count = 0 WHERE id = '00000000-0000-0000-0000-000000000003';

-- Insert sample BigWriter job
INSERT INTO bigwriter_jobs (id, tenant_id, user_id, request_data, status, title, content, excerpt, meta_description, suggested_tags, completed_at)
VALUES (
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000001',
    '{
        "topic": "Modern Web Development Trends",
        "keywords": ["web development", "javascript", "frameworks"],
        "tone": "professional",
        "length": "medium",
        "language": "pt-BR"
    }'::jsonb,
    'completed',
    'Tendências Modernas no Desenvolvimento Web',
    'O desenvolvimento web está em constante evolução...',
    'Explore as principais tendências que estão moldando o futuro do desenvolvimento web.',
    'Descubra as tendências mais importantes no desenvolvimento web moderno e como elas podem impactar seus projetos.',
    '["desenvolvimento web", "javascript", "frameworks", "tendências", "tecnologia"]'::jsonb,
    NOW() - INTERVAL '1 hour'
) ON CONFLICT (id) DO NOTHING;

-- Reset search path
SET search_path TO public;
