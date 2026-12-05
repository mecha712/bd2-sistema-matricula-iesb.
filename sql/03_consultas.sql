-- =====================================================================
-- 03 · CONSULTAS (10, em complexidade crescente, comentadas)
-- Projeto Acadêmico BD II (CCO072) · IESB 2026/2
-- =====================================================================
-- O que vai aqui:
--   * junção externa com agregação (ocupação de todas as turmas, inclusive vazias)
--   * recursiva 1: árvore de pré-requisitos de uma disciplina
--   * recursiva 2: disciplinas que um aluno já pode cursar
--   * janela com ranking e percentil
--   * janela com LAG (evolução semestre a semestre)

SET search_path TO academico, public;

-- (escreva seu SQL abaixo)
