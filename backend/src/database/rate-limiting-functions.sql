-- Funções SQL para Rate Limiting Persistente
-- Execute no Supabase SQL Editor

-- =====================================================
-- 1. TABELA PARA LOG DE USO DA API
-- =====================================================

CREATE TABLE IF NOT EXISTS public.api_usage_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    api_key_id UUID NOT NULL REFERENCES public.api_keys(id) ON DELETE CASCADE,
    endpoint VARCHAR(255) NOT NULL,
    method VARCHAR(10) NOT NULL,
    ip_address INET,
    user_agent TEXT,
    query_params JSONB,
    response_status INTEGER,
    response_time_ms INTEGER,
    timestamp TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Índices para performance
CREATE INDEX IF NOT EXISTS idx_api_usage_logs_key_time ON public.api_usage_logs(api_key_id, timestamp);
CREATE INDEX IF NOT EXISTS idx_api_usage_logs_endpoint ON public.api_usage_logs(endpoint);
CREATE INDEX IF NOT EXISTS idx_api_usage_logs_cleanup ON public.api_usage_logs(created_at);

-- =====================================================
-- 2. FUNÇÃO PARA INCREMENTAR CONTADOR DE USO
-- =====================================================

CREATE OR REPLACE FUNCTION public.increment_api_usage(
    p_api_key_id UUID,
    p_window_start TIMESTAMP WITH TIME ZONE,
    p_endpoint VARCHAR(255),
    p_method VARCHAR(10),
    p_ip_address INET DEFAULT NULL,
    p_user_agent TEXT DEFAULT NULL
)
RETURNS VOID AS $$
BEGIN
    -- Inserir ou atualizar contador de uso na janela de tempo
    INSERT INTO public.api_usage_tracking (
        api_key_id,
        endpoint,
        method,
        ip_address,
        user_agent,
        request_count,
        window_start
    )
    VALUES (
        p_api_key_id,
        p_endpoint,
        p_method,
        p_ip_address,
        p_user_agent,
        1,
        p_window_start
    )
    ON CONFLICT (api_key_id, window_start, endpoint, method)
    DO UPDATE SET 
        request_count = api_usage_tracking.request_count + 1,
        created_at = NOW();
        
    -- Log detalhado (assíncrono)
    INSERT INTO public.api_usage_logs (
        api_key_id,
        endpoint,
        method,
        ip_address,
        user_agent,
        timestamp
    )
    VALUES (
        p_api_key_id,
        p_endpoint,
        p_method,
        p_ip_address,
        p_user_agent,
        NOW()
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =====================================================
-- 3. FUNÇÃO PARA VERIFICAR RATE LIMIT
-- =====================================================

CREATE OR REPLACE FUNCTION public.check_rate_limit(
    p_api_key_id UUID,
    p_window_start TIMESTAMP WITH TIME ZONE
)
RETURNS TABLE(
    current_usage INTEGER,
    rate_limit INTEGER,
    is_allowed BOOLEAN,
    remaining_requests INTEGER,
    reset_time TIMESTAMP WITH TIME ZONE
) AS $$
DECLARE
    v_current_usage INTEGER := 0;
    v_rate_limit INTEGER := 1000;
    v_reset_time TIMESTAMP WITH TIME ZONE;
BEGIN
    -- Buscar rate limit da API key
    SELECT ak.rate_limit_per_hour
    INTO v_rate_limit
    FROM public.api_keys ak
    WHERE ak.id = p_api_key_id
      AND ak.is_active = true;
    
    -- Se não encontrou a API key, negar acesso
    IF NOT FOUND THEN
        RETURN QUERY SELECT 
            0 as current_usage,
            0 as rate_limit,
            false as is_allowed,
            0 as remaining_requests,
            NOW() as reset_time;
        RETURN;
    END IF;
    
    -- Calcular tempo de reset (próxima hora)
    v_reset_time := p_window_start + INTERVAL '1 hour';
    
    -- Buscar uso atual na janela de tempo
    SELECT COALESCE(SUM(request_count), 0)
    INTO v_current_usage
    FROM public.api_usage_tracking
    WHERE api_key_id = p_api_key_id
      AND window_start >= p_window_start
      AND window_start < v_reset_time;
    
    -- Retornar resultado
    RETURN QUERY SELECT 
        v_current_usage as current_usage,
        v_rate_limit as rate_limit,
        (v_current_usage < v_rate_limit) as is_allowed,
        GREATEST(0, v_rate_limit - v_current_usage - 1) as remaining_requests,
        v_reset_time as reset_time;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =====================================================
-- 4. FUNÇÃO PARA CLEANUP DE DADOS ANTIGOS
-- =====================================================

CREATE OR REPLACE FUNCTION public.cleanup_api_usage_data()
RETURNS INTEGER AS $$
DECLARE
    deleted_count INTEGER := 0;
BEGIN
    -- Remover dados de tracking mais antigos que 7 dias
    DELETE FROM public.api_usage_tracking
    WHERE created_at < NOW() - INTERVAL '7 days';
    
    GET DIAGNOSTICS deleted_count = ROW_COUNT;
    
    -- Remover logs mais antigos que 30 dias
    DELETE FROM public.api_usage_logs
    WHERE created_at < NOW() - INTERVAL '30 days';
    
    GET DIAGNOSTICS deleted_count = deleted_count + ROW_COUNT;
    
    RETURN deleted_count;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =====================================================
-- 5. FUNÇÃO PARA ESTATÍSTICAS DE USO
-- =====================================================

CREATE OR REPLACE FUNCTION public.get_api_usage_stats(
    p_tenant_id UUID DEFAULT NULL,
    p_days INTEGER DEFAULT 7
)
RETURNS TABLE(
    tenant_name VARCHAR,
    api_key_name VARCHAR,
    total_requests BIGINT,
    unique_endpoints INTEGER,
    avg_requests_per_hour NUMERIC,
    top_endpoint VARCHAR,
    last_used TIMESTAMP WITH TIME ZONE
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        t.name as tenant_name,
        ak.name as api_key_name,
        COUNT(aul.id) as total_requests,
        COUNT(DISTINCT aul.endpoint) as unique_endpoints,
        ROUND(COUNT(aul.id)::NUMERIC / (p_days * 24), 2) as avg_requests_per_hour,
        (
            SELECT endpoint 
            FROM public.api_usage_logs aul2 
            WHERE aul2.api_key_id = ak.id 
            GROUP BY endpoint 
            ORDER BY COUNT(*) DESC 
            LIMIT 1
        ) as top_endpoint,
        MAX(aul.timestamp) as last_used
    FROM public.api_keys ak
    JOIN public.tenants t ON ak.tenant_id = t.id
    LEFT JOIN public.api_usage_logs aul ON ak.id = aul.api_key_id
        AND aul.created_at >= NOW() - (p_days || ' days')::INTERVAL
    WHERE (p_tenant_id IS NULL OR ak.tenant_id = p_tenant_id)
        AND ak.is_active = true
        AND ak.deleted_at IS NULL
    GROUP BY t.name, ak.name, ak.id
    ORDER BY total_requests DESC;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =====================================================
-- 6. TRIGGER PARA ATUALIZAÇÃO AUTOMÁTICA DE LAST_USED
-- =====================================================

CREATE OR REPLACE FUNCTION public.update_api_key_last_used()
RETURNS TRIGGER AS $$
BEGIN
    -- Atualizar last_used_at na tabela api_keys
    UPDATE public.api_keys
    SET last_used_at = NEW.timestamp
    WHERE id = NEW.api_key_id;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Criar trigger se não existir
DROP TRIGGER IF EXISTS trigger_update_api_key_last_used ON public.api_usage_logs;
CREATE TRIGGER trigger_update_api_key_last_used
    AFTER INSERT ON public.api_usage_logs
    FOR EACH ROW
    EXECUTE FUNCTION public.update_api_key_last_used();

-- =====================================================
-- 7. ÍNDICES COMPOSTOS PARA PERFORMANCE
-- =====================================================

-- Índice composto para api_usage_tracking
CREATE UNIQUE INDEX IF NOT EXISTS idx_api_usage_tracking_unique 
ON public.api_usage_tracking(api_key_id, window_start, endpoint, method);

-- Índice para queries de cleanup
CREATE INDEX IF NOT EXISTS idx_api_usage_tracking_cleanup 
ON public.api_usage_tracking(created_at) 
WHERE created_at < NOW() - INTERVAL '7 days';

-- Índice para queries de estatísticas
CREATE INDEX IF NOT EXISTS idx_api_usage_logs_stats 
ON public.api_usage_logs(api_key_id, endpoint, created_at);

-- =====================================================
-- 8. CONFIGURAR CRON JOB PARA CLEANUP (OPCIONAL)
-- =====================================================

-- Se pg_cron estiver disponível, configurar cleanup automático
-- SELECT cron.schedule('api-usage-cleanup', '0 2 * * *', 'SELECT public.cleanup_api_usage_data();');

-- =====================================================
-- COMENTÁRIOS E DOCUMENTAÇÃO
-- =====================================================

COMMENT ON TABLE public.api_usage_tracking IS 'Tracking de uso de API por janela de tempo para rate limiting';
COMMENT ON TABLE public.api_usage_logs IS 'Log detalhado de todas as requisições da API';

COMMENT ON FUNCTION public.increment_api_usage IS 'Incrementa contador de uso da API para rate limiting';
COMMENT ON FUNCTION public.check_rate_limit IS 'Verifica se uma API key excedeu o rate limit';
COMMENT ON FUNCTION public.cleanup_api_usage_data IS 'Remove dados antigos de uso da API';
COMMENT ON FUNCTION public.get_api_usage_stats IS 'Retorna estatísticas de uso da API por tenant';

-- =====================================================
-- DADOS DE EXEMPLO PARA TESTE
-- =====================================================

-- Inserir alguns dados de teste (opcional)
/*
INSERT INTO public.api_usage_tracking (api_key_id, endpoint, method, request_count, window_start)
SELECT 
    ak.id,
    '/api/v1/articles',
    'GET',
    floor(random() * 100 + 1)::INTEGER,
    date_trunc('hour', NOW() - (floor(random() * 24) || ' hours')::INTERVAL)
FROM public.api_keys ak
WHERE ak.is_active = true
LIMIT 5;
*/
