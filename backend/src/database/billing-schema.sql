-- =====================================================
-- SCHEMA DE BILLING PARA FACEBLOG
-- Sistema completo de assinaturas com Stripe
-- =====================================================

-- 1. TABELA DE PLANOS
CREATE TABLE IF NOT EXISTS public.billing_plans (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name VARCHAR(100) NOT NULL,
  slug VARCHAR(50) UNIQUE NOT NULL,
  description TEXT,
  price_monthly DECIMAL(10,2) NOT NULL DEFAULT 0,
  price_yearly DECIMAL(10,2) NOT NULL DEFAULT 0,
  stripe_price_id_monthly VARCHAR(255),
  stripe_price_id_yearly VARCHAR(255),
  stripe_product_id VARCHAR(255),
  
  -- Limites do plano
  max_articles INTEGER DEFAULT -1, -- -1 = ilimitado
  max_categories INTEGER DEFAULT -1,
  max_tags INTEGER DEFAULT -1,
  max_users INTEGER DEFAULT -1,
  max_api_keys INTEGER DEFAULT -1,
  max_api_requests_per_hour INTEGER DEFAULT 1000,
  max_storage_mb INTEGER DEFAULT 1000,
  
  -- Features do plano
  features JSONB DEFAULT '[]',
  custom_domain BOOLEAN DEFAULT false,
  ssl_certificate BOOLEAN DEFAULT false,
  analytics_advanced BOOLEAN DEFAULT false,
  seo_tools BOOLEAN DEFAULT false,
  image_wizard BOOLEAN DEFAULT false,
  social_integrations BOOLEAN DEFAULT false,
  priority_support BOOLEAN DEFAULT false,
  white_label BOOLEAN DEFAULT false,
  
  -- Metadados
  is_active BOOLEAN DEFAULT true,
  is_popular BOOLEAN DEFAULT false,
  sort_order INTEGER DEFAULT 0,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 2. TABELA DE ASSINATURAS
CREATE TABLE IF NOT EXISTS public.billing_subscriptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  plan_id UUID NOT NULL REFERENCES public.billing_plans(id),
  
  -- Dados do Stripe
  stripe_subscription_id VARCHAR(255) UNIQUE,
  stripe_customer_id VARCHAR(255),
  stripe_payment_method_id VARCHAR(255),
  
  -- Status da assinatura
  status VARCHAR(50) NOT NULL DEFAULT 'active', -- active, canceled, past_due, unpaid, trialing
  billing_cycle VARCHAR(20) NOT NULL DEFAULT 'monthly', -- monthly, yearly
  
  -- Datas importantes
  current_period_start TIMESTAMP WITH TIME ZONE,
  current_period_end TIMESTAMP WITH TIME ZONE,
  trial_start TIMESTAMP WITH TIME ZONE,
  trial_end TIMESTAMP WITH TIME ZONE,
  canceled_at TIMESTAMP WITH TIME ZONE,
  ended_at TIMESTAMP WITH TIME ZONE,
  
  -- Preços
  amount DECIMAL(10,2) NOT NULL,
  currency VARCHAR(3) DEFAULT 'BRL',
  
  -- Metadados
  metadata JSONB DEFAULT '{}',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  
  UNIQUE(tenant_id) -- Um tenant só pode ter uma assinatura ativa
);

-- 3. TABELA DE HISTÓRICO DE FATURAS
CREATE TABLE IF NOT EXISTS public.billing_invoices (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  subscription_id UUID NOT NULL REFERENCES public.billing_subscriptions(id),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id),
  
  -- Dados do Stripe
  stripe_invoice_id VARCHAR(255) UNIQUE,
  stripe_charge_id VARCHAR(255),
  
  -- Dados da fatura
  invoice_number VARCHAR(100),
  amount_due DECIMAL(10,2) NOT NULL,
  amount_paid DECIMAL(10,2) DEFAULT 0,
  amount_remaining DECIMAL(10,2) DEFAULT 0,
  currency VARCHAR(3) DEFAULT 'BRL',
  
  -- Status e datas
  status VARCHAR(50) NOT NULL, -- draft, open, paid, void, uncollectible
  due_date TIMESTAMP WITH TIME ZONE,
  paid_at TIMESTAMP WITH TIME ZONE,
  
  -- Período coberto
  period_start TIMESTAMP WITH TIME ZONE,
  period_end TIMESTAMP WITH TIME ZONE,
  
  -- URLs
  hosted_invoice_url TEXT,
  invoice_pdf_url TEXT,
  
  -- Metadados
  description TEXT,
  metadata JSONB DEFAULT '{}',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 4. TABELA DE USAGE TRACKING
CREATE TABLE IF NOT EXISTS public.billing_usage (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id),
  subscription_id UUID REFERENCES public.billing_subscriptions(id),
  
  -- Métricas de uso
  articles_count INTEGER DEFAULT 0,
  categories_count INTEGER DEFAULT 0,
  tags_count INTEGER DEFAULT 0,
  users_count INTEGER DEFAULT 0,
  api_keys_count INTEGER DEFAULT 0,
  api_requests_count INTEGER DEFAULT 0,
  storage_used_mb INTEGER DEFAULT 0,
  
  -- Período
  period_start TIMESTAMP WITH TIME ZONE NOT NULL,
  period_end TIMESTAMP WITH TIME ZONE NOT NULL,
  
  -- Metadados
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  
  UNIQUE(tenant_id, period_start, period_end)
);

-- 5. TABELA DE EVENTOS DE BILLING
CREATE TABLE IF NOT EXISTS public.billing_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID REFERENCES public.tenants(id),
  subscription_id UUID REFERENCES public.billing_subscriptions(id),
  
  -- Dados do evento
  event_type VARCHAR(100) NOT NULL, -- subscription.created, invoice.paid, etc.
  stripe_event_id VARCHAR(255) UNIQUE,
  
  -- Dados do evento
  data JSONB NOT NULL,
  processed BOOLEAN DEFAULT false,
  processed_at TIMESTAMP WITH TIME ZONE,
  error_message TEXT,
  
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- =====================================================
-- ÍNDICES PARA PERFORMANCE
-- =====================================================

-- Índices para billing_plans
CREATE INDEX IF NOT EXISTS idx_billing_plans_slug ON public.billing_plans(slug);
CREATE INDEX IF NOT EXISTS idx_billing_plans_active ON public.billing_plans(is_active);

-- Índices para billing_subscriptions
CREATE INDEX IF NOT EXISTS idx_billing_subscriptions_tenant ON public.billing_subscriptions(tenant_id);
CREATE INDEX IF NOT EXISTS idx_billing_subscriptions_stripe ON public.billing_subscriptions(stripe_subscription_id);
CREATE INDEX IF NOT EXISTS idx_billing_subscriptions_status ON public.billing_subscriptions(status);
CREATE INDEX IF NOT EXISTS idx_billing_subscriptions_period ON public.billing_subscriptions(current_period_end);

-- Índices para billing_invoices
CREATE INDEX IF NOT EXISTS idx_billing_invoices_subscription ON public.billing_invoices(subscription_id);
CREATE INDEX IF NOT EXISTS idx_billing_invoices_tenant ON public.billing_invoices(tenant_id);
CREATE INDEX IF NOT EXISTS idx_billing_invoices_stripe ON public.billing_invoices(stripe_invoice_id);
CREATE INDEX IF NOT EXISTS idx_billing_invoices_status ON public.billing_invoices(status);
CREATE INDEX IF NOT EXISTS idx_billing_invoices_due_date ON public.billing_invoices(due_date);

-- Índices para billing_usage
CREATE INDEX IF NOT EXISTS idx_billing_usage_tenant ON public.billing_usage(tenant_id);
CREATE INDEX IF NOT EXISTS idx_billing_usage_period ON public.billing_usage(period_start, period_end);

-- Índices para billing_events
CREATE INDEX IF NOT EXISTS idx_billing_events_tenant ON public.billing_events(tenant_id);
CREATE INDEX IF NOT EXISTS idx_billing_events_type ON public.billing_events(event_type);
CREATE INDEX IF NOT EXISTS idx_billing_events_processed ON public.billing_events(processed);
CREATE INDEX IF NOT EXISTS idx_billing_events_stripe ON public.billing_events(stripe_event_id);

-- =====================================================
-- FUNÇÕES AUXILIARES
-- =====================================================

-- Função para calcular uso atual do tenant
CREATE OR REPLACE FUNCTION public.calculate_tenant_usage(p_tenant_id UUID)
RETURNS JSONB AS $$
DECLARE
  usage_data JSONB;
BEGIN
  SELECT jsonb_build_object(
    'articles_count', (SELECT COUNT(*) FROM public.articles WHERE tenant_id = p_tenant_id),
    'categories_count', (SELECT COUNT(*) FROM public.categories WHERE tenant_id = p_tenant_id),
    'tags_count', (SELECT COUNT(*) FROM public.tags WHERE tenant_id = p_tenant_id),
    'users_count', (SELECT COUNT(*) FROM public.users WHERE tenant_id = p_tenant_id),
    'api_keys_count', (SELECT COUNT(*) FROM public.api_keys WHERE tenant_id = p_tenant_id),
    'api_requests_count', (
      SELECT COALESCE(SUM(request_count), 0) 
      FROM public.api_usage_tracking 
      WHERE tenant_id = p_tenant_id 
        AND created_at >= DATE_TRUNC('hour', NOW())
    ),
    'storage_used_mb', 0 -- TODO: Implementar cálculo de storage
  ) INTO usage_data;
  
  RETURN usage_data;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Função para verificar se tenant excedeu limites
CREATE OR REPLACE FUNCTION public.check_tenant_limits(p_tenant_id UUID)
RETURNS JSONB AS $$
DECLARE
  current_usage JSONB;
  subscription_record RECORD;
  plan_record RECORD;
  violations JSONB := '[]';
BEGIN
  -- Buscar assinatura ativa
  SELECT * INTO subscription_record
  FROM public.billing_subscriptions
  WHERE tenant_id = p_tenant_id AND status = 'active'
  LIMIT 1;
  
  IF NOT FOUND THEN
    RETURN jsonb_build_object('violations', violations, 'has_violations', false);
  END IF;
  
  -- Buscar plano
  SELECT * INTO plan_record
  FROM public.billing_plans
  WHERE id = subscription_record.plan_id;
  
  -- Calcular uso atual
  current_usage := public.calculate_tenant_usage(p_tenant_id);
  
  -- Verificar limites
  IF plan_record.max_articles > -1 AND (current_usage->>'articles_count')::INTEGER > plan_record.max_articles THEN
    violations := violations || jsonb_build_object('type', 'articles', 'limit', plan_record.max_articles, 'current', current_usage->>'articles_count');
  END IF;
  
  IF plan_record.max_categories > -1 AND (current_usage->>'categories_count')::INTEGER > plan_record.max_categories THEN
    violations := violations || jsonb_build_object('type', 'categories', 'limit', plan_record.max_categories, 'current', current_usage->>'categories_count');
  END IF;
  
  IF plan_record.max_tags > -1 AND (current_usage->>'tags_count')::INTEGER > plan_record.max_tags THEN
    violations := violations || jsonb_build_object('type', 'tags', 'limit', plan_record.max_tags, 'current', current_usage->>'tags_count');
  END IF;
  
  IF plan_record.max_users > -1 AND (current_usage->>'users_count')::INTEGER > plan_record.max_users THEN
    violations := violations || jsonb_build_object('type', 'users', 'limit', plan_record.max_users, 'current', current_usage->>'users_count');
  END IF;
  
  IF plan_record.max_api_keys > -1 AND (current_usage->>'api_keys_count')::INTEGER > plan_record.max_api_keys THEN
    violations := violations || jsonb_build_object('type', 'api_keys', 'limit', plan_record.max_api_keys, 'current', current_usage->>'api_keys_count');
  END IF;
  
  IF plan_record.max_api_requests_per_hour > -1 AND (current_usage->>'api_requests_count')::INTEGER > plan_record.max_api_requests_per_hour THEN
    violations := violations || jsonb_build_object('type', 'api_requests', 'limit', plan_record.max_api_requests_per_hour, 'current', current_usage->>'api_requests_count');
  END IF;
  
  RETURN jsonb_build_object(
    'violations', violations,
    'has_violations', jsonb_array_length(violations) > 0,
    'current_usage', current_usage,
    'plan_limits', row_to_json(plan_record)
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =====================================================
-- TRIGGERS PARA ATUALIZAÇÃO AUTOMÁTICA
-- =====================================================

-- Trigger para updated_at em billing_plans
CREATE OR REPLACE FUNCTION public.update_billing_plans_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_billing_plans_updated_at
  BEFORE UPDATE ON public.billing_plans
  FOR EACH ROW
  EXECUTE FUNCTION public.update_billing_plans_updated_at();

-- Trigger para updated_at em billing_subscriptions
CREATE OR REPLACE FUNCTION public.update_billing_subscriptions_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_billing_subscriptions_updated_at
  BEFORE UPDATE ON public.billing_subscriptions
  FOR EACH ROW
  EXECUTE FUNCTION public.update_billing_subscriptions_updated_at();

-- =====================================================
-- DADOS INICIAIS DOS PLANOS
-- =====================================================

INSERT INTO public.billing_plans (name, slug, description, price_monthly, price_yearly, features, max_articles, max_categories, max_tags, max_users, max_api_keys, max_api_requests_per_hour, custom_domain, analytics_advanced, seo_tools, is_popular) VALUES

-- Plano Gratuito
('Starter', 'starter', 'Perfeito para começar seu blog', 0, 0, 
 '["1 blog", "Até 10 artigos/mês", "Templates básicos", "Suporte por email"]',
 10, 5, 20, 1, 1, 100, false, false, false, false),

-- Plano Básico
('Basic', 'basic', 'Para blogs pessoais e pequenos projetos', 29.90, 299.00,
 '["1 blog", "Até 100 artigos/mês", "Templates premium", "Analytics básicos", "Suporte prioritário"]',
 100, 20, 100, 3, 3, 1000, true, false, true, false),

-- Plano Pro (Popular)
('Pro', 'pro', 'Para profissionais e empresas', 79.90, 799.00,
 '["3 blogs", "Artigos ilimitados", "SEO avançado", "Analytics completos", "API completa", "Suporte 24/7"]',
 -1, -1, -1, 10, 10, 10000, true, true, true, true),

-- Plano Enterprise
('Enterprise', 'enterprise', 'Para grandes empresas e agências', 199.90, 1999.00,
 '["Blogs ilimitados", "White label", "API ilimitada", "Suporte dedicado", "Onboarding personalizado"]',
 -1, -1, -1, -1, -1, 100000, true, true, true, false);

-- Marcar o plano Pro como popular
UPDATE public.billing_plans SET is_popular = true WHERE slug = 'pro';

-- =====================================================
-- COMENTÁRIOS E DOCUMENTAÇÃO
-- =====================================================

COMMENT ON TABLE public.billing_plans IS 'Planos de assinatura disponíveis';
COMMENT ON TABLE public.billing_subscriptions IS 'Assinaturas ativas dos tenants';
COMMENT ON TABLE public.billing_invoices IS 'Histórico de faturas e pagamentos';
COMMENT ON TABLE public.billing_usage IS 'Tracking de uso por tenant e período';
COMMENT ON TABLE public.billing_events IS 'Log de eventos do Stripe';

COMMENT ON FUNCTION public.calculate_tenant_usage IS 'Calcula uso atual de recursos do tenant';
COMMENT ON FUNCTION public.check_tenant_limits IS 'Verifica se tenant excedeu limites do plano';
