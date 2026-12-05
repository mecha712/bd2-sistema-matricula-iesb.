-- =====================================================================
-- 06 · TRANSAÇÕES E CONCORRÊNCIA
-- Projeto Acadêmico BD II (CCO072) · IESB 2026/2
-- =====================================================================
-- O que vai aqui:
--   * reprodução da anomalia da última vaga (duas sessões)
--   * correção 1: SELECT ... FOR UPDATE
--   * correção 2: SERIALIZABLE (com retentativa)
--   * comparação e escolha justificada

SET search_path TO academico, public;

-- (escreva seu SQL abaixo)
