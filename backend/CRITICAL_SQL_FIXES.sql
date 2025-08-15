-- =====================================================
-- CORREÇÕES CRÍTICAS SQL PARA FACEBLOG
-- Execute este SQL no Supabase SQL Editor
-- =====================================================

-- 1. ADICIONAR COLUNA NAME COMPUTED NA TABELA USERS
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

-- 2. ADICIONAR COLUNA COLOR NA TABELA CATEGORIES
ALTER TABLE public.categories 
ADD COLUMN IF NOT EXISTS color VARCHAR(7) DEFAULT '#6B7280';

-- 3. CRIAR TABELA API_KEYS
CREATE TABLE IF NOT EXISTS public.api_keys (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  key_hash VARCHAR(255) NOT NULL UNIQUE,
  key_prefix VARCHAR(20) NOT NULL,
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

-- 4. CRIAR ÍNDICES PARA API_KEYS
CREATE INDEX IF NOT EXISTS idx_api_keys_tenant ON public.api_keys(tenant_id);
CREATE INDEX IF NOT EXISTS idx_api_keys_hash ON public.api_keys(key_hash);
CREATE INDEX IF NOT EXISTS idx_api_keys_prefix ON public.api_keys(key_prefix);
CREATE INDEX IF NOT EXISTS idx_api_keys_active ON public.api_keys(is_active);

-- 5. FUNÇÃO PARA VALIDAR API KEY
CREATE OR REPLACE FUNCTION public.validate_api_key(api_key_input TEXT)
RETURNS TABLE(
  is_valid BOOLEAN,
  tenant_id UUID,
  tenant_name VARCHAR,
  permissions JSONB,
  rate_limit_per_hour INTEGER,
  api_key_id UUID
) AS $$
DECLARE
  key_hash VARCHAR(255);
  api_key_record RECORD;
BEGIN
  -- Hash da API key para busca segura
  key_hash := encode(digest(api_key_input, 'sha256'), 'hex');
  
  -- Buscar API key válida
  SELECT ak.*, t.name as tenant_name
  INTO api_key_record
  FROM public.api_keys ak
  JOIN public.tenants t ON ak.tenant_id = t.id
  WHERE ak.key_hash = key_hash
    AND ak.is_active = true
    AND (ak.expires_at IS NULL OR ak.expires_at > NOW())
    AND ak.deleted_at IS NULL;
  
  IF FOUND THEN
    -- Atualizar last_used_at
    UPDATE public.api_keys 
    SET last_used_at = NOW() 
    WHERE id = api_key_record.id;
    
    -- Retornar dados válidos
    RETURN QUERY SELECT 
      true as is_valid,
      api_key_record.tenant_id,
      api_key_record.tenant_name::VARCHAR,
      api_key_record.permissions,
      api_key_record.rate_limit_per_hour,
      api_key_record.id as api_key_id;
  ELSE
    -- API key inválida
    RETURN QUERY SELECT 
      false as is_valid,
      NULL::UUID as tenant_id,
      NULL::VARCHAR as tenant_name,
      NULL::JSONB as permissions,
      NULL::INTEGER as rate_limit_per_hour,
      NULL::UUID as api_key_id;
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 6. FUNÇÃO PARA DEFINIR CONTEXTO DO TENANT
CREATE OR REPLACE FUNCTION public.set_tenant_context(tenant_uuid UUID)
RETURNS VOID AS $$
BEGIN
  PERFORM set_config('app.current_tenant_id', tenant_uuid::TEXT, true);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 7. FUNÇÃO PARA OBTER TENANT ATUAL
CREATE OR REPLACE FUNCTION public.get_current_tenant_id()
RETURNS UUID AS $$
BEGIN
  RETURN COALESCE(
    current_setting('app.current_tenant_id', true)::UUID,
    '00000000-0000-0000-0000-000000000000'::UUID
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 8. HABILITAR ROW LEVEL SECURITY
ALTER TABLE public.articles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tags ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.comments ENABLE ROW LEVEL SECURITY;

-- 9. CRIAR POLÍTICAS RLS PARA ISOLAMENTO DE TENANT
DROP POLICY IF EXISTS tenant_isolation_articles ON public.articles;
CREATE POLICY tenant_isolation_articles ON public.articles
  FOR ALL USING (tenant_id = get_current_tenant_id());

DROP POLICY IF EXISTS tenant_isolation_categories ON public.categories;
CREATE POLICY tenant_isolation_categories ON public.categories
  FOR ALL USING (tenant_id = get_current_tenant_id());

DROP POLICY IF EXISTS tenant_isolation_tags ON public.tags;
CREATE POLICY tenant_isolation_tags ON public.tags
  FOR ALL USING (tenant_id = get_current_tenant_id());

DROP POLICY IF EXISTS tenant_isolation_comments ON public.comments;
CREATE POLICY tenant_isolation_comments ON public.comments
  FOR ALL USING (tenant_id = get_current_tenant_id());

-- 10. INSERIR API KEY DEMO
DO $$
DECLARE
  demo_tenant_id UUID;
  demo_api_key_hash VARCHAR(255);
BEGIN
  -- Buscar ou criar tenant demo
  SELECT id INTO demo_tenant_id
  FROM public.tenants
  WHERE slug = 'demo'
  LIMIT 1;
  
  IF demo_tenant_id IS NULL THEN
    INSERT INTO public.tenants (name, slug, subdomain, plan, is_active)
    VALUES ('Demo Blog', 'demo', 'demo', 'professional', true)
    RETURNING id INTO demo_tenant_id;
  END IF;
  
  -- Hash da API key demo
  demo_api_key_hash := encode(digest('fb_demo_6db80687b8611835730430e87c63136a3bfbdef8f658250e5d078320c23809de', 'sha256'), 'hex');
  
  -- Inserir API key demo se não existir
  INSERT INTO public.api_keys (
    tenant_id,
    key_hash,
    key_prefix,
    name,
    permissions,
    rate_limit_per_hour,
    is_active
  )
  VALUES (
    demo_tenant_id,
    demo_api_key_hash,
    'fb_demo_',
    'Demo API Key',
    '["read", "write", "admin"]'::jsonb,
    10000,
    true
  )
  ON CONFLICT (key_hash) DO NOTHING;
  
  RAISE NOTICE 'Demo tenant and API key configured successfully';
END $$;

-- 11. CRIAR TABELA PARA TRACKING DE RATE LIMITING
CREATE TABLE IF NOT EXISTS public.api_usage_tracking (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  api_key_id UUID NOT NULL REFERENCES public.api_keys(id) ON DELETE CASCADE,
  endpoint VARCHAR(255) NOT NULL,
  method VARCHAR(10) NOT NULL,
  ip_address INET,
  user_agent TEXT,
  request_count INTEGER DEFAULT 1,
  window_start TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 12. ÍNDICES PARA PERFORMANCE
CREATE INDEX IF NOT EXISTS idx_api_usage_key_window ON public.api_usage_tracking(api_key_id, window_start);
CREATE INDEX IF NOT EXISTS idx_api_usage_cleanup ON public.api_usage_tracking(created_at);

-- 13. VERIFICAÇÕES FINAIS
DO $$
BEGIN
  -- Verificar se as correções foram aplicadas
  IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'users' AND column_name = 'name') THEN
    RAISE NOTICE '✅ Coluna name adicionada na tabela users';
  END IF;
  
  IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'categories' AND column_name = 'color') THEN
    RAISE NOTICE '✅ Coluna color adicionada na tabela categories';
  END IF;
  
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'api_keys') THEN
    RAISE NOTICE '✅ Tabela api_keys criada';
  END IF;
  
  IF EXISTS (SELECT 1 FROM information_schema.routines WHERE routine_name = 'validate_api_key') THEN
    RAISE NOTICE '✅ Função validate_api_key criada';
  END IF;
  
  RAISE NOTICE '🎉 Todas as correções críticas foram aplicadas com sucesso!';
END $$;
