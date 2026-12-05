-- =====================================================================
-- 04 · VIEWS E MATERIALIZED VIEW
-- Projeto Acadêmico BD II (CCO072) · IESB 2026/2
-- =====================================================================
-- O que vai aqui:
--   * views de uso diário (oferta, vagas, histórico)
--   * materialized view de indicadores + índice único (para REFRESH CONCURRENTLY)
--   * política de atualização justificada nos comentários

SET search_path TO academico, public;

-- (escreva seu SQL abaixo)
