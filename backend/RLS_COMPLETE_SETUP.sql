-- =====================================================
-- RLS (ROW LEVEL SECURITY) COMPLETO PARA FACEBLOG
-- Execute após aplicar CRITICAL_SQL_FIXES.sql
-- =====================================================

-- =====================================================
-- 1. HABILITAR RLS EM TODAS AS TABELAS MULTI-TENANT
-- =====================================================

-- Tabelas críticas (OBRIGATÓRIO)
ALTER TABLE public.articles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tags ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.api_keys ENABLE ROW LEVEL SECURITY;

-- Tabelas importantes (RECOMENDADO)
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.social_integrations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quizzes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quiz_questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quiz_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_points ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rewards ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_rewards ENABLE ROW LEVEL SECURITY;

-- Tabelas de relacionamento
ALTER TABLE public.article_tags ENABLE ROW LEVEL SECURITY;

-- =====================================================
-- 2. CRIAR POLÍTICAS RLS PARA ISOLAMENTO DE TENANT
-- =====================================================

-- Políticas para ARTICLES
DROP POLICY IF EXISTS tenant_isolation_articles ON public.articles;
CREATE POLICY tenant_isolation_articles ON public.articles
  FOR ALL USING (tenant_id = get_current_tenant_id());

-- Políticas para CATEGORIES
DROP POLICY IF EXISTS tenant_isolation_categories ON public.categories;
CREATE POLICY tenant_isolation_categories ON public.categories
  FOR ALL USING (tenant_id = get_current_tenant_id());

-- Políticas para TAGS
DROP POLICY IF EXISTS tenant_isolation_tags ON public.tags;
CREATE POLICY tenant_isolation_tags ON public.tags
  FOR ALL USING (tenant_id = get_current_tenant_id());

-- Políticas para COMMENTS
DROP POLICY IF EXISTS tenant_isolation_comments ON public.comments;
CREATE POLICY tenant_isolation_comments ON public.comments
  FOR ALL USING (tenant_id = get_current_tenant_id());

-- Políticas para API_KEYS
DROP POLICY IF EXISTS tenant_isolation_api_keys ON public.api_keys;
CREATE POLICY tenant_isolation_api_keys ON public.api_keys
  FOR ALL USING (tenant_id = get_current_tenant_id());

-- Políticas para USERS
DROP POLICY IF EXISTS tenant_isolation_users ON public.users;
CREATE POLICY tenant_isolation_users ON public.users
  FOR ALL USING (tenant_id = get_current_tenant_id());

-- Políticas para SOCIAL_INTEGRATIONS
DROP POLICY IF EXISTS tenant_isolation_social_integrations ON public.social_integrations;
CREATE POLICY tenant_isolation_social_integrations ON public.social_integrations
  FOR ALL USING (tenant_id = get_current_tenant_id());

-- Políticas para QUIZZES
DROP POLICY IF EXISTS tenant_isolation_quizzes ON public.quizzes;
CREATE POLICY tenant_isolation_quizzes ON public.quizzes
  FOR ALL USING (tenant_id = get_current_tenant_id());

-- Políticas para QUIZ_QUESTIONS
DROP POLICY IF EXISTS tenant_isolation_quiz_questions ON public.quiz_questions;
CREATE POLICY tenant_isolation_quiz_questions ON public.quiz_questions
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.quizzes q 
      WHERE q.id = quiz_questions.quiz_id 
      AND q.tenant_id = get_current_tenant_id()
    )
  );

-- Políticas para QUIZ_ATTEMPTS
DROP POLICY IF EXISTS tenant_isolation_quiz_attempts ON public.quiz_attempts;
CREATE POLICY tenant_isolation_quiz_attempts ON public.quiz_attempts
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.quizzes q 
      WHERE q.id = quiz_attempts.quiz_id 
      AND q.tenant_id = get_current_tenant_id()
    )
  );

-- Políticas para USER_POINTS
DROP POLICY IF EXISTS tenant_isolation_user_points ON public.user_points;
CREATE POLICY tenant_isolation_user_points ON public.user_points
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.users u 
      WHERE u.id = user_points.user_id 
      AND u.tenant_id = get_current_tenant_id()
    )
  );

-- Políticas para REWARDS
DROP POLICY IF EXISTS tenant_isolation_rewards ON public.rewards;
CREATE POLICY tenant_isolation_rewards ON public.rewards
  FOR ALL USING (tenant_id = get_current_tenant_id());

-- Políticas para USER_REWARDS
DROP POLICY IF EXISTS tenant_isolation_user_rewards ON public.user_rewards;
CREATE POLICY tenant_isolation_user_rewards ON public.user_rewards
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.users u 
      WHERE u.id = user_rewards.user_id 
      AND u.tenant_id = get_current_tenant_id()
    )
  );

-- Políticas para ARTICLE_TAGS (relacionamento)
DROP POLICY IF EXISTS tenant_isolation_article_tags ON public.article_tags;
CREATE POLICY tenant_isolation_article_tags ON public.article_tags
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.articles a 
      WHERE a.id = article_tags.article_id 
      AND a.tenant_id = get_current_tenant_id()
    )
  );

-- =====================================================
-- 3. POLÍTICAS ESPECIAIS PARA ADMINISTRAÇÃO
-- =====================================================

-- Permitir que service role acesse tudo (para migrations e admin)
CREATE POLICY service_role_bypass ON public.articles
  FOR ALL TO service_role USING (true);

CREATE POLICY service_role_bypass ON public.categories
  FOR ALL TO service_role USING (true);

CREATE POLICY service_role_bypass ON public.tags
  FOR ALL TO service_role USING (true);

CREATE POLICY service_role_bypass ON public.comments
  FOR ALL TO service_role USING (true);

CREATE POLICY service_role_bypass ON public.api_keys
  FOR ALL TO service_role USING (true);

CREATE POLICY service_role_bypass ON public.users
  FOR ALL TO service_role USING (true);

-- =====================================================
-- 4. FUNÇÃO PARA DESABILITAR RLS TEMPORARIAMENTE
-- =====================================================

CREATE OR REPLACE FUNCTION public.disable_rls_temporarily()
RETURNS VOID AS $$
BEGIN
  -- Use apenas para debugging/migrations
  -- NUNCA em produção
  RAISE NOTICE 'RLS temporariamente desabilitado para debugging';
  
  -- Exemplo de como desabilitar:
  -- ALTER TABLE public.articles DISABLE ROW LEVEL SECURITY;
  -- ALTER TABLE public.categories DISABLE ROW LEVEL SECURITY;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =====================================================
-- 5. FUNÇÃO PARA VERIFICAR STATUS DO RLS
-- =====================================================

CREATE OR REPLACE FUNCTION public.check_rls_status()
RETURNS TABLE(
  table_name TEXT,
  rls_enabled BOOLEAN,
  policies_count INTEGER
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    t.tablename::TEXT,
    t.rowsecurity as rls_enabled,
    (
      SELECT COUNT(*)::INTEGER
      FROM pg_policies p
      WHERE p.tablename = t.tablename
      AND p.schemaname = 'public'
    ) as policies_count
  FROM pg_tables t
  WHERE t.schemaname = 'public'
    AND t.tablename IN (
      'articles', 'categories', 'tags', 'comments', 'api_keys',
      'users', 'social_integrations', 'quizzes', 'quiz_questions',
      'quiz_attempts', 'user_points', 'rewards', 'user_rewards',
      'article_tags'
    )
  ORDER BY t.tablename;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =====================================================
-- 6. VERIFICAÇÕES FINAIS
-- =====================================================

DO $$
DECLARE
  rls_count INTEGER;
  policy_count INTEGER;
BEGIN
  -- Contar tabelas com RLS habilitado
  SELECT COUNT(*) INTO rls_count
  FROM pg_tables t
  WHERE t.schemaname = 'public'
    AND t.rowsecurity = true
    AND t.tablename IN (
      'articles', 'categories', 'tags', 'comments', 'api_keys',
      'users', 'social_integrations', 'quizzes'
    );
  
  -- Contar políticas criadas
  SELECT COUNT(*) INTO policy_count
  FROM pg_policies p
  WHERE p.schemaname = 'public'
    AND p.policyname LIKE 'tenant_isolation_%';
  
  RAISE NOTICE '✅ RLS habilitado em % tabelas', rls_count;
  RAISE NOTICE '✅ % políticas de isolamento criadas', policy_count;
  
  IF rls_count >= 5 AND policy_count >= 5 THEN
    RAISE NOTICE '🎉 RLS configurado com sucesso!';
    RAISE NOTICE '🔒 Isolamento multi-tenant ativo';
    RAISE NOTICE '📊 Para verificar status: SELECT * FROM check_rls_status();';
  ELSE
    RAISE NOTICE '⚠️  Algumas tabelas podem não ter RLS configurado';
  END IF;
END $$;
